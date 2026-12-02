[Console]::InputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$raw = [Console]::In.ReadToEnd()
$pct = $null
$model = ""
$effort = ""
try {
    $j = $raw | ConvertFrom-Json
    if ($null -ne $j.context_window.used_percentage) { $pct = [double]$j.context_window.used_percentage }
    if ($j.model.display_name) { $model = [string]$j.model.display_name }
    if ($j.effort.level) { $effort = [string]$j.effort.level }
} catch {
    $pct = $null
}
$width = 20
$esc = [char]27
$full = [string][char]0x2588
$empty = [string][char]0x2591
if ($null -eq $pct) {
    $bar = $empty * $width
    $out = "${esc}[90m$bar --%${esc}[0m"
} else {
    $pct = [math]::Max(0, [math]::Min(100, [math]::Round($pct, 0, [MidpointRounding]::AwayFromZero)))
    $filled = [int][math]::Round($pct * $width / 100, 0, [MidpointRounding]::AwayFromZero)
    $bar = $full * $filled + $empty * ($width - $filled)
    if ($pct -ge 85) { $c = "31" } elseif ($pct -ge 60) { $c = "33" } else { $c = "32" }
    $out = "${esc}[${c}m$bar ${pct}%${esc}[0m"
}
$label = (@($model, $effort) | Where-Object { $_ }) -join " "
if ($label) { $out = "$out  ${esc}[2m$label${esc}[0m" }
[Console]::Out.Write($out)
