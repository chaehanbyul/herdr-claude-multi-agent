import json
import sys

sys.stdout.reconfigure(encoding="utf-8")

try:
    data = json.load(sys.stdin)
except ValueError:
    data = {}

pct = ((data.get("context_window") or {}).get("used_percentage")) or 0
pct = max(0.0, min(100.0, float(pct)))
filled = round(pct / 10)
color = "32" if pct < 50 else "33" if pct <= 80 else "31"
bar = "█" * filled + "░" * (10 - filled)
sys.stdout.write(f"ctx \x1b[{color}m{bar}\x1b[0m {pct:.0f}%")
