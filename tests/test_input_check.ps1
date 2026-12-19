# A check of a copy's own mouse and keyboard (--ac4_test_input, ac4\src\ac4_test_input.cpp; tools\nav.ps1 Nav-Input): one copy, with
# its own pad and test input, at the title. It must ignore the real mouse and keyboard (Windows messages posted straight to its window,
# the way the real devices reach it; the person's pointer is not moved and no real key is pressed) and take its test input: a click
# passes PRESS START, a key moves the title menu's highlight. Prints each check; the exit code is the number of failures.
#
#   powershell -File tests\test_input_check.ps1
#   ... -Count   prints how many checks it makes (9), and runs nothing (tools\run_tests.ps1 counts every total before a run)
param([switch]$Count)
$Declared = 9
if ($Count) { $Declared; exit 0 }
$root = Split-Path $PSScriptRoot -Parent
$env:NAV_COPY = 'inputcheck'
. "$root\tools\nav.ps1"
. "$root\tools\ac4_pad.ps1"
$fails = 0; $checks = 0
function Check([string]$name, [bool]$ok, [string]$why = '') { $script:checks++; if ($ok) { "ok    $name" } else { $script:fails++; "FAIL  $name$(if ($why) { " : $why" })" } }
Add-Type -AssemblyName System.Windows.Forms
$dir = "$root\work\test_input_check"; New-Item -ItemType Directory -Force $dir | Out-Null
$log = "$dir\copy.log"; Remove-Item $log -ErrorAction SilentlyContinue
$env:NAV_LOG = $log; $script:Ac4Log = $log
function Lines { @(Get-Content $log -ErrorAction SilentlyContinue) }
function Since([int]$n, [string]$pat) { @(Lines | Select-Object -Skip $n | Where-Object { $_ -match $pat }) }
try {
    $slots = @(Nav-PadsStart 1)
    # First the control: a copy WITHOUT test input does take those posted messages (so "nothing happens" below means something)
    $env:NAV_NO_TEST_INPUT = '1'
    Nav-Launch @("--ac4_test_pad=$($slots[0])", '--ac4_skip_intro=true', '--ac4_log_mouse_menu=true', "--log_file=`"$($log -replace '\\', '/')`"")
    Remove-Item Env:NAV_NO_TEST_INPUT
    $end = (Get-Date).AddSeconds(60); while (-not (Since 0 'title: scene state 0\b').Count -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 250 }
    Start-Sleep -Seconds 2
    $n = @(Lines).Count
    $hc = (Nav-Game).MainWindowHandle
    foreach ($m in 0x200, 0x201, 0x202) { [Drv]::PostMessage($hc, $m, [IntPtr]$(if ($m -eq 0x201) { 1 } else { 0 }), [IntPtr](300 * 65536 + 600)) | Out-Null; Start-Sleep -Milliseconds 150 }
    $end = (Get-Date).AddSeconds(6); while (-not (Since $n 'title: scene state [1-9]').Count -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 200 }
    Check 'control: without test input, a click posted to the window passes PRESS START' ((Since $n 'title: scene state [1-9]').Count -gt 0)
    Nav-Stop; Start-Sleep -Seconds 1; Remove-Item $log -ErrorAction SilentlyContinue
    $script:InputOf = @{}
    # (mnk_mode: the keyboard emulation of the pad, so a key moves the title menu)
    Nav-Launch @("--ac4_test_pad=$($slots[0])", '--ac4_skip_intro=true', '--ac4_log_state=true', '--ac4_log_mouse_menu=true', '--mnk_mode=true', "--log_file=`"$($log -replace '\\', '/')`"")
    $g = Nav-Game
    Check 'the copy was started with its own test input' ([bool](Nav-InputDir)) "dir: $(Nav-InputDir)"
    $end = (Get-Date).AddSeconds(60); while (-not (Since 0 'title: scene state 0\b').Count -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 250 }
    Check 'the copy reaches PRESS START' ((Since 0 'title: scene state 0\b').Count -gt 0)
    Check 'the copy says the real mouse and keyboard are ignored' ((Since 0 'test input: on, from').Count -gt 0)
    Start-Sleep -Seconds 2
    $h = $g.MainWindowHandle
    # The real devices' way in: messages posted to the window (WM_MOUSEMOVE 0x200, WM_LBUTTONDOWN/UP 0x201/0x202 at 600,300; WM_KEYDOWN/UP 0x100/0x101 Return)
    $n = @(Lines).Count
    $lp = [IntPtr](300 * 65536 + 600)
    foreach ($m in 0x200, 0x201, 0x202) { [Drv]::PostMessage($h, $m, [IntPtr]$(if ($m -eq 0x201) { 1 } else { 0 }), $lp) | Out-Null; Start-Sleep -Milliseconds 100 }
    [Drv]::PostMessage($h, 0x100, [IntPtr]0x0D, [IntPtr]1) | Out-Null; Start-Sleep -Milliseconds 80; [Drv]::PostMessage($h, 0x101, [IntPtr]0x0D, [IntPtr]0xC0000001) | Out-Null
    Start-Sleep -Seconds 2
    Check 'a real mouse move, click and key do nothing (still at PRESS START)' ((Since $n 'mouse menu: window move|click on the title screen|title: scene state [1-9]').Count -eq 0) ((Since $n 'mouse menu|title: scene') -join ' / ')
    # The test input: a click passes PRESS START
    $n = @(Lines).Count
    $c = Nav-ClientPoint 640 400
    Nav-Input @("move $($c[0]) $($c[1])", 'click left') | Out-Null
    $at = [Windows.Forms.Cursor]::Position; $rc = Nav-Rect   # (the real pointer, right after the test's own went there)
    $end = (Get-Date).AddSeconds(8); while (-not (Since $n 'title=1F[4-9A-F]').Count -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 200 }
    Check 'the test input''s move reaches the game' ((Since $n 'mouse menu: window move').Count -gt 0)
    Check 'the test input''s click passes PRESS START to the title menu' ((Since $n 'title=1F[4-9A-F]').Count -gt 0)
    Nav-Shot 'test_input_check\title' | Out-Null
    Start-Sleep -Seconds 2
    $was = Ac4-Title
    Nav-Strokes 's' | Out-Null   # (S: the left stick down, the keyboard emulation's default)
    $end = (Get-Date).AddSeconds(4); while ((Ac4-Title) -eq $was -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 150 }
    Check 'the test input''s key (S, the left stick) moves the title menu''s highlight' ((Ac4-Title) -and (Ac4-Title) -ne $was) "was $was, now $(Ac4-Title)"
    # (the person may be using their mouse meanwhile: the real pointer must not be where the test's went, not that it stood still)
    $there = @(($rc.L + $c[0]), ($rc.T + $c[1]))
    Check 'the person''s pointer was not moved to where the test''s went' ([math]::Abs($at.X - $there[0]) -gt 2 -or [math]::Abs($at.Y - $there[1]) -gt 2) "the pointer is at $at, the test's went to $there"
} catch { Check 'the check ran' $false "$_" }
finally { Nav-Stop; Nav-PadsStop }
""
"$checks checks, $fails failed"
if ($checks -ne $Declared) { "this run made $checks checks, but the script declares $Declared"; exit ($fails + 1000) }
exit $fails
