# Armored Core 4: a test copy listens to its own virtual pad and to no other (the same test as For Answer's tools\fa_own_pad_test.ps1).
# Two pads of tools\pads.ps1 are connected; one copy is started tied to pad 1 (--ac4_test_pad), windowed, muted, from a folder of its own
# (Nav-Launch), with ac4_skip_intro so it is at PRESS START at once. Then:
#   - at PRESS START pad 2 presses START, A, B, the D-pad, LB and RB: the copy must not move (no new "title: scene state" or "state:" line);
#   - pad 1's START must bring up the title menu;
#   - on the title menu pad 2 presses the same buttons: the highlight must stay where it is (no new "state:" line);
#   - pad 1's down must move the highlight.
#
#   powershell -File tools\own_pad_test.ps1 [-KeepRunning]
# Prints each check and "n checks, n failed" (work\own_pad_test.txt); the exit code is the number of failures.
#   ... -Count   prints how many checks it makes (6), and runs nothing (tools\run_tests.ps1 counts every total before a run)
param([switch]$KeepRunning, [int]$BootSeconds = 90, [switch]$Count)
$Declared = 6
if ($Count) { $Declared; exit 0 }
$root = Split-Path $PSScriptRoot -Parent
$dir = "$root\work\own_pad"
New-Item -ItemType Directory -Force $dir | Out-Null
$log = "$dir\ownpad.log"
$env:NAV_LOG = $log   # (read by ac4_pad.ps1 when it is loaded)
. "$PSScriptRoot\ac4_pad.ps1"
$out = "$root\work\own_pad_test.txt"
$res = @(); $fails = 0
function Check([string]$name, [bool]$ok, [string]$why = '') { if ($ok) { $l = "ok    $name" } else { $script:fails++; $l = "FAIL  $name : $why" }; $script:res += $l; $l }
function Log-Lines { if (Test-Path $log) { @(Get-Content $log -ErrorAction SilentlyContinue) } else { @() } }
function Wait-Line([string]$pattern, [int]$seconds) {
    $end = (Get-Date).AddSeconds($seconds)
    while ((Get-Date) -lt $end) { if (@(Log-Lines | Where-Object { $_ -match $pattern }).Count) { return $true }; Start-Sleep -Milliseconds 250 }
    return $false
}
$others = 'enter', 'space', 'backspace', 'down', 'up', 'right', 'left', 'q', 'e'   # (START, A, B, the D-pad, LB, RB)
function Press-Pad2 {
    $env:NAV_PAD = '2'
    foreach ($k in $others) { Nav-Keys $k | Out-Null; Start-Sleep -Milliseconds 300 }
    $env:NAV_PAD = '1'
    Start-Sleep -Seconds 2
}
try {
    Remove-Item $log -ErrorAction SilentlyContinue
    $slots = Nav-PadsStart 2 -Real   # (the one test with controllers in Windows: it shows that the game reads one)
    Check "two pads connected (slots $($slots -join ', '))" ($slots.Count -eq 2 -and $slots[0] -ge 0 -and $slots[1] -ge 0)
    $env:NAV_PAD = '1'
    Nav-Launch @("--ac4_test_pad=$($slots[0])", '--ac4_skip_intro=true', '--ac4_log_state=true', "--log_file=`"$($log -replace '\\', '/')`"")   # (quoted: the path has a space)
    $env:NAV_PID = "$((Nav-Game).Id)"
    $atStart = Wait-Line 'title: scene state 0\b' $BootSeconds
    Check 'the copy reaches PRESS START' $atStart "not within $BootSeconds s"
    if ($atStart) {
        Start-Sleep -Seconds 2   # (the screen's fade-in: a press before it is ready would prove nothing)
        $n = @(Log-Lines).Count
        Press-Pad2
        $moved = @(Log-Lines | Select-Object -Skip $n | Where-Object { $_ -match 'title: scene state|\[ac4\] state: top=' })
        Check "PRESS START: pad 2's presses do nothing in the copy tied to pad 1" ($moved.Count -eq 0) "$($moved.Count) new lines: $(($moved | Select-Object -First 2) -join ' / ')"
        Nav-Shot 'own_pad\press_start' | Out-Null
        # pad 1's START (again after 3 s if the screen was not ready yet), until the title menu's highlight is in the state line
        # (only a state line written after this START counts: the boot's own lines name 1F4 before PRESS START is up)
        $menu = $false; $n = @(Log-Lines).Count
        $newTitle = { @(Log-Lines | Select-Object -Skip $n | Where-Object { $_ -match '\[ac4\] state: .* title=1F[4-9A-F]\b' }).Count -gt 0 }
        foreach ($try in 1..4) { Nav-Keys 'enter' | Out-Null; $end = (Get-Date).AddSeconds(4); while (-not (& $newTitle) -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 200 }; if (& $newTitle) { $menu = $true; break } }
        Check "pad 1's START brings up the title menu" $menu 'no title menu highlight in the log'
        if ($menu) {
            Start-Sleep -Seconds 2
            Nav-Shot 'own_pad\title_menu' | Out-Null
            $was = Ac4-Title; $n = @(Log-Lines).Count
            Press-Pad2
            $moved = @(Log-Lines | Select-Object -Skip $n | Where-Object { $_ -match '\[ac4\] state: top=|title: scene state' })
            Check "title menu: pad 2's presses do nothing (highlight stays on $was)" ($moved.Count -eq 0 -and (Ac4-Title) -eq $was) "highlight $(Ac4-Title); $($moved.Count) new state lines"
            Nav-Keys 'down' | Out-Null
            $end = (Get-Date).AddSeconds(3); while ((Ac4-Title) -eq $was -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 100 }
            Nav-Shot 'own_pad\title_moved' | Out-Null
            Check "title menu: pad 1's down moves the highlight" ((Ac4-Title) -and (Ac4-Title) -ne $was) "highlight $(Ac4-Title), was $was"
        }
    }
} catch { Check 'the test ran' $false "$_" }
$res + "$($res.Count) checks, $fails failed" | Set-Content $out
"$($res.Count) checks, $fails failed"
if (-not $KeepRunning) { if ($env:NAV_PID) { Stop-Process -Id ([int]$env:NAV_PID) -Force -ErrorAction SilentlyContinue }; Nav-PadsStop }
if ($res.Count -ne $Declared) { "this run made $($res.Count) checks, but the script declares $Declared"; exit ($fails + 1000) }
exit $fails
