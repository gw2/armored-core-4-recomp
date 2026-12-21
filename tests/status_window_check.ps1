# A check of the status window's two closing rules, with no game and no real run (about a minute):
#   1. a run closes a status window that an earlier run left open for the same status file, before it opens its own;
#   2. the window of a run that was stopped (its process ended without "done") closes itself 60 s after that.
# It works in work\status_window_check, never in work\run_tests, and leaves no window behind.
#
#   powershell -File tests\status_window_check.ps1        prints each check; the exit code is the number of failures
$root = Split-Path $PSScriptRoot -Parent
$fails = 0; $checks = 0
function Check([string]$name, [bool]$ok, [string]$why = '') {
    $script:checks++
    if ($ok) { "ok    $name" } else { $script:fails++; "FAIL  $name$(if ($why) { " : $why" })" }
}
$dir = "$root\work\status_window_check"
Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue; New-Item -ItemType Directory -Force $dir | Out-Null
$status = "$dir\status.txt"
function Windows-Of([string]$file) { @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -match 'run_tests_status\.ps1' -and $_.CommandLine.Contains("-StatusFile `"$file`"") }) }

# 1. An earlier run's window for this status file (a stand-in with the same command line, hidden) is closed by the next run.
# (one string: the command line is exactly this, the status file in quotes as run_tests.ps1 writes it; -Command takes the rest, a comment)
$old = Start-Process powershell -PassThru -WindowStyle Hidden -ArgumentList "-NoProfile -Command Start-Sleep 120 # run_tests_status.ps1 -StatusFile `"$status`""
Start-Sleep -Seconds 2
Check 'the earlier window is there before the run' (@(Windows-Of $status).Count -eq 1 -and -not $old.HasExited) "$(@(Windows-Of $status).Count) found, exited: $($old.HasExited)"
$env:RUN_TESTS_DIR = $dir
$env:RUN_TESTS_SKIP = 'fuzz'   # (the fuzz test opens games: listed as skipped, nothing of it runs)
& powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\run_tests.ps1" -Fuzz -NoWindow | Out-Null
Remove-Item Env:RUN_TESTS_SKIP
Remove-Item Env:RUN_TESTS_DIR
Start-Sleep -Seconds 1
Check 'a run closes the window an earlier run left for the same file' (-not (Get-Process -Id $old.Id -ErrorAction SilentlyContinue)) "pid $($old.Id) still runs"
Check 'and no other window for that file is left (-NoWindow opens none)' (@(Windows-Of $status).Count -eq 0) "$(@(Windows-Of $status).Count) left"

# 2. A run that is stopped: the window of a run whose process ends without "done" closes itself 60 s later.
@('Check', 'running x', 'passed 0   failed 0   of 1   elapsed 0:01', '', 'fuzz             running') | Set-Content $status
$run = Start-Process powershell -PassThru -WindowStyle Hidden -ArgumentList '-NoProfile', '-Command', 'Start-Sleep 300'
$win = Start-Process powershell -PassThru -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$root\tools\run_tests_status.ps1`"", '-StatusFile', "`"$status`"", '-Title', 'Check', '-RunPid', "$($run.Id)"
Start-Sleep -Seconds 5
Check 'the window stays up while the run runs' (-not $win.HasExited)
Stop-Process -Id $run.Id -Force
$t = [Diagnostics.Stopwatch]::StartNew()
while (-not $win.HasExited -and $t.Elapsed.TotalSeconds -lt 90) { Start-Sleep -Milliseconds 500 }
$s = [math]::Round($t.Elapsed.TotalSeconds)
Check 'the stopped run''s window closes itself about 60 s after the stop' ($win.HasExited -and $s -ge 55 -and $s -le 70) "closed: $($win.HasExited) after $s s"
if (-not $win.HasExited) { Stop-Process -Id $win.Id -Force -ErrorAction SilentlyContinue }
Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue
""
"$checks checks, $fails failed"
exit $fails
