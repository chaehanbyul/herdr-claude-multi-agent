import json, subprocess, sys, time, shutil
from datetime import datetime, timedelta, timezone

NPX = shutil.which("npx") or "npx"
VER = "ccusage@20.1.2"
O, G, Y, R, D, B, X = "\x1b[38;2;217;119;87m", "\x1b[32m", "\x1b[33m", "\x1b[31m", "\x1b[2m", "\x1b[1m", "\x1b[0m"


def ccusage(*args):
    out = subprocess.run([NPX, "-y", VER, *args, "--json"], capture_output=True, text=True, encoding="utf-8").stdout
    return json.loads(out)


def agent_names():
    try:
        out = subprocess.run(["herdr", "agent", "list"], capture_output=True, text=True, encoding="utf-8").stdout
        return {
            (a.get("agent_session") or {}).get("value"): a.get("name") or "manager"
            for a in json.loads(out)["result"]["agents"]
        }
    except Exception:
        return {}


def bar(value, vmax, width, color):
    n = 0 if vmax <= 0 else round(width * value / vmax)
    return color + "█" * n + X + D + "░" * (width - n) + X


def fmt_tok(n):
    return f"{n/1e6:.1f}M" if n >= 1e6 else f"{n/1e3:.0f}K" if n >= 1e3 else str(n)


def render():
    width = max(20, min(60, shutil.get_terminal_size().columns - 34))
    since = (datetime.now() - timedelta(days=6)).strftime("%Y%m%d")
    daily = {d["period"]: d for d in ccusage("daily", "--since", since)["daily"]}
    blocks = [b for b in ccusage("blocks", "--active")["blocks"] if b.get("isActive")]

    lines = [f"{B}{O}Claude Usage{X}  {D}{datetime.now():%Y-%m-%d %H:%M:%S}{X}", ""]

    if blocks:
        b = blocks[0]
        start = datetime.fromisoformat(b["startTime"].replace("Z", "+00:00"))
        end = datetime.fromisoformat(b["endTime"].replace("Z", "+00:00"))
        now = datetime.now(timezone.utc)
        elapsed = (now - start).total_seconds() / (end - start).total_seconds()
        proj = b.get("projection") or {}
        lines += [
            f"{B}Current 5h block{X}  {D}remaining {proj.get('remainingMinutes', '?')} min{X}",
            f"time   {bar(elapsed, 1, width, O)} {elapsed*100:4.0f}%",
            f"cost   ${b['costUSD']:.2f}   {D}projected ${proj.get('totalCost', 0):.2f}{X}",
            f"tokens {fmt_tok(b['totalTokens'])}   {D}burn ${b['burnRate']['costPerHour']:.2f}/h{X}",
            "",
        ]

    names = agent_names()
    per = {}
    for s in ccusage("session", "--since", datetime.now().strftime("%Y%m%d"))["session"]:
        n = names.get(s["period"], "other")
        c = per.setdefault(n, [0.0, 0])
        c[0] += s["totalCost"]
        c[1] += s["totalTokens"]
    lines.append(f"{B}Today by agent{X}")
    amax = max([v[0] for v in per.values()] + [0.01])
    for n, (c, t) in sorted(per.items(), key=lambda kv: -kv[1][0]):
        lines.append(f"{n:<9} {bar(c, amax, width, O)} ${c:6.2f} {D}{fmt_tok(t):>6}{X}")
    lines.append("")

    lines.append(f"{B}Daily cost (last 7 days){X}")
    days = [(datetime.now() - timedelta(days=i)).strftime("%Y-%m-%d") for i in range(6, -1, -1)]
    costs = [daily.get(d, {}).get("totalCost", 0) for d in days]
    vmax = max(costs + [0.01])
    for d, c in zip(days, costs):
        tok = daily.get(d, {}).get("totalTokens", 0)
        color = R if c >= vmax * 0.8 and c > 0 else Y if c >= vmax * 0.4 else G
        lines.append(f"{d[5:]} {bar(c, vmax, width, color)} ${c:6.2f} {D}{fmt_tok(tok):>6}{X}")
    lines += ["", f"{D}7d total ${sum(costs):.2f}   refresh 30s{X}"]
    return "\n".join(lines)


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    once = "--once" in sys.argv
    while True:
        try:
            text = render()
        except Exception as e:
            text = f"error: {e}"
        sys.stdout.write("\x1b[2J\x1b[H" + text + "\n")
        sys.stdout.flush()
        if once:
            break
        time.sleep(30)
