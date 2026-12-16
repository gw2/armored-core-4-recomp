# Tests of tools\run_tests.ps1 (Armored Core 4's one script for the tests), with no game: which tests each switch picks and how
# each is run, that the online test goes to the matchmaking server, that a run writes its table and status, and that the status
# window opens without taking the focus and off the main screen. Starts no game, connects no pad, presses nothing.
#
#   powershell -File tests\run_tests_selftest.ps1        prints each check; the exit code is the number of failures
$root = Split-Path $PSScriptRoot -Parent
$fails = 0; $checks = 0
function Check([string]$name, [bool]$ok, [string]$why = '') {
    $script:checks++
    if ($ok) { "ok    $name" } else { $script:fails++; "FAIL  $name$(if ($why) { " : $why" })" }
}
$rt = "$root\tools\run_tests.ps1"
function Run-List([string[]]$a) { @(& powershell -NoProfile -ExecutionPolicy Bypass -File $rt @a -List) }

# --- every script parses ---
foreach ($f in @(Get-ChildItem "$root\tools\*.ps1", "$root\tests\*.ps1")) {
    $errs = $null; [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$errs)
    if ($errs) { Check "$($f.Name) parses" $false ($errs[0].Message) }
}
Check 'every script of tools\ and tests\ parses' $true

# --- the switches (the same names as For Answer's) ---
$all = @(Run-List @())
Check 'with no switch every test is listed (13)' ($all.Count -eq 13) ($all -join ' | ')
Check '-All is the same as no switch' (@(Run-List @('-All')).Count -eq 13)
foreach ($pair in @(@('-SelfTest', 'selftest'), @('-OwnPad', 'ownpad'), @('-Menus', 'menus'), @('-SkipIntro', 'skipintro'), @('-Online', 'online'),
                    @('-Lan', 'lan'), @('-SameSave', 'samesave'), @('-Fuzz', 'fuzz'), @('-Tunnel', 'tunnel'), @('-Https', 'https'))) {
    $l = @(Run-List @($pair[0]))
    Check "$($pair[0]) picks $($pair[1]) only" ($l.Count -eq 1 -and $l[0] -match "^$($pair[1])\s") ($l -join ' | ')
}
$l = @(Run-List @('-Server'))
Check '-Server picks the three server tests' ($l.Count -eq 3 -and -not @($l | Where-Object { $_ -notmatch '^server' }).Count) ($l -join ' | ')
$l = @(Run-List @('-Menus'))
Check 'the menu suite runs without the mouse by default' ($l[0] -match 'menu_suite\.ps1\s*$') ($l -join ' | ')
$l = @(Run-List @('-Menus', '-Mouse'))
Check '-Mouse gives the menu suite its mouse tests (-WithMouse)' ($l[0] -match 'menu_suite\.ps1 -WithMouse') ($l -join ' | ')
$l = @(Run-List @('-Menus', '-Keyboard'))
Check '-Keyboard is taken (the suite has no keyboard tests)' ($l.Count -eq 1)
$l = @(Run-List @('-Online'))
Check 'the online test goes through acmp.duckdns.org, not by address' ($l[0] -match '-Online -NoForm -Server acmp\.duckdns\.org') ($l -join ' | ')
$l = @(Run-List @('-All', '-Only', '^(tunnel|https)$'))
Check '-Only picks by name' ($l.Count -eq 2) ($l -join ' | ')

# --- a run (of tests that are skipped: nothing is started) ---
& powershell -NoProfile -ExecutionPolicy Bypass -File $rt -OwnPad -Lan -SameSave -Fuzz -NoWindow | Out-Null
$code = $LASTEXITCODE
$res = @(Get-Content "$root\work\run_tests\results.txt" -ErrorAction SilentlyContinue)
Check 'a run writes its table; skipped tests are SKIP and say why' ($code -eq 0 -and @($res | Where-Object { $_ -match '^(ownpad|lan|samesave|fuzz)\s+SKIP\s+.*\S' }).Count -eq 4) "exit $code; $($res -join ' | ')"
Check 'a run leaves its status for the window ("done")' ((Get-Content "$root\work\run_tests\status.txt" -ErrorAction SilentlyContinue)[1] -eq 'done')

# --- the status window ---
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class RtFg { [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); }
'@
$fg = [RtFg]::GetForegroundWindow()
$sw = Start-Process powershell -PassThru -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$root\tools\run_tests_status.ps1`"", '-StatusFile', "`"$root\work\run_tests\status.txt`""
$h = [IntPtr]::Zero; for ($i = 0; $i -lt 40 -and $h -eq [IntPtr]::Zero; $i++) { Start-Sleep -Milliseconds 250; $h = (Get-Process -Id $sw.Id).MainWindowHandle }
Start-Sleep -Milliseconds 500
Check 'the status window opens' ($h -ne [IntPtr]::Zero)
Check 'the status window does not take the focus' ([RtFg]::GetForegroundWindow() -ne $h -and [RtFg]::GetForegroundWindow() -eq $fg)
Add-Type -AssemblyName System.Windows.Forms
Check 'the status window is not on the main screen (where the game windows are), when there is another' ((@([Windows.Forms.Screen]::AllScreens).Count -lt 2) -or -not [Windows.Forms.Screen]::FromHandle($h).Primary)
Stop-Process -Id $sw.Id -Force -ErrorAction SilentlyContinue

""
"$checks checks, $fails failed"
exit $fails
