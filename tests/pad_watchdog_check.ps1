# A check of the pads' watchdog (tools\pads.ps1 -Owner): pads whose owner is gone quit by themselves and free their
# controller slot. One virtual pad is connected for a few seconds, in work\pad_watchdog_check; no game, no window.
#
#   powershell -File tests\pad_watchdog_check.ps1        prints each check; the exit code is the number of failures
$root = Split-Path $PSScriptRoot -Parent
$fails = 0; $checks = 0
function Check([string]$name, [bool]$ok, [string]$why = '') {
    $script:checks++
    if ($ok) { "ok    $name" } else { $script:fails++; "FAIL  $name$(if ($why) { " : $why" })" }
}
$dir = "$root\work\pad_watchdog_check"
Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue; New-Item -ItemType Directory -Force $dir | Out-Null
$owner = Start-Process powershell -PassThru -WindowStyle Hidden -ArgumentList '-NoProfile', '-Command', 'Start-Sleep 60'
$pads = Start-Process powershell -PassThru -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$root\tools\pads.ps1`"", '-Count', '1', '-Dir', "`"$dir`"", '-Owner', "$($owner.Id)"
$end = (Get-Date).AddSeconds(20); while (-not (Test-Path "$dir\slots.txt") -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 100 }
$slot = Get-Content "$dir\slots.txt" -ErrorAction SilentlyContinue | Select-Object -First 1
Check 'the pad connects, a private one (10 and up)' ($slot -match '^[1-9]\d$') "slot: $slot"
Start-Sleep -Seconds 2
Check 'the pads stay while their owner runs' (-not $pads.HasExited)
Stop-Process -Id $owner.Id -Force
$t = [Diagnostics.Stopwatch]::StartNew()
while (-not $pads.HasExited -and $t.Elapsed.TotalSeconds -lt 10) { Start-Sleep -Milliseconds 200 }
Check 'once the owner is gone the pads quit by themselves (within 3 s)' ($pads.HasExited -and $t.Elapsed.TotalSeconds -le 3) "exited: $($pads.HasExited) after $([math]::Round($t.Elapsed.TotalSeconds, 1)) s"
Check 'and leave nothing in their folder' (-not (Test-Path "$dir\slots.txt"))
if (-not $pads.HasExited) { Stop-Process -Id $pads.Id -Force -ErrorAction SilentlyContinue }
Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue
""
"$checks checks, $fails failed"
exit $fails
