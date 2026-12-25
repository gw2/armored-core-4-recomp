# Test of ac4_skip_intro (start at the title screen: no logos, no opening movie), run as a player starts the game.
#
#   powershell -File tools\skip_intro_test.ps1 [-Part on|off]
#
# Two copies start at the same time, windowed, side by side, muted, each with its own log in work\skip_intro\ and its own virtual pad (the player's own
# folder is neither read nor changed: each copy plays from a folder of its own, Nav-TestData, and everything the test needs is given on
# the command line):
#   ON   --ac4_skip_intro=true: nobody touches anything until the PRESS START screen. It must come up without the opening movie being
#        opened and without a logo staying on the screen (every logo scene is logged as skipped), and then START on the virtual pad
#        must reach the title menu, as on any other start.
#   OFF  the default: the opening movie must still be opened (the option is off unless the settings file turns it on).
# Screenshots go to work\skip_intro\ (ON every 0.4 s until PRESS START, PRESS START and the title menu of ON, the movie of OFF). Results go to work\skip_intro_test.txt;
# the exit code is the number of failures.
# -Part on / off: that copy alone (tools\run_tests.ps1's rows skipintro and skipintro-off, as For Answer's); without it, both.
#   ... -Count   prints how many results it gives (on 5, off 3, both 8), and runs nothing (tools\run_tests.ps1 counts every total before a run)
param([int]$Seconds = 90, [ValidateSet('', 'on', 'off')][string]$Part = '', [switch]$Count)
$Declared = @{ '' = 8; on = 5; off = 3 }[$Part]
if ($Count) { $Declared; exit 0 }

$root = Split-Path $PSScriptRoot -Parent
if ($Part) { $env:NAV_COPY = $Part }   # (one copy, named as its folder, ac4_test_on / _off: the helpers press and look at that one)
. "$PSScriptRoot\nav.ps1"
$dir = "$root\work\skip_intro"
New-Item -ItemType Directory -Force $dir | Out-Null
$out = "$root\work\skip_intro_test$(if ($Part) { "_$Part" }).txt"
$script:Build = Test-Build $script:Build; $exe = "$script:Build\ac4.exe"   # (tests run it from a fixed folder: tools\test_build.ps1)

function Read-Log([string]$path) {
    if (-not (Test-Path $path)) { return @() }
    try {
        $fs = New-Object IO.FileStream($path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
        $sr = New-Object IO.StreamReader($fs, [Text.Encoding]::UTF8)
        $t = $sr.ReadToEnd(); $sr.Dispose(); $fs.Dispose()
        return @($t -split "`n")
    } catch { return @() }
}
function Has([string]$path, [string]$pattern) { return [bool](@(Read-Log $path) | Where-Object { $_ -match $pattern } | Select-Object -First 1) }
function Shot([int]$id, [string]$name) { $env:NAV_PID = "$id"; Nav-Shot "skip_intro\$name" | Out-Null; Remove-Item Env:NAV_PID }

# Each copy has a virtual pad of its own and listens to no other controller (--ac4_test_pad): pad 1 is ON's, pad 2 OFF's.
$slots = Nav-PadsStart $(if ($Part) { 1 } else { 2 })
$env:NAV_PAD = '1'
try {   # (the pads are stopped however this ends: the finally below)
$copies = [ordered]@{}
if ($Part -ne 'off') { $copies.on = @('--ac4_skip_intro=true', "--ac4_test_pad=$($slots[0])") }
if ($Part -ne 'on') { $copies.off = @("--ac4_test_pad=$($slots[$(if ($Part) { 0 } else { 1 })])") }
$procs = @{}
foreach ($k in $copies.Keys) {
    $log = "$dir\$k.log"
    Remove-Item $log -ErrorAction SilentlyContinue
    Remove-Item "$dir\$k*.png" -ErrorAction SilentlyContinue
    $argv = @("--log_file=`"$($log -replace '\\', '/')`"", '--log_level=debug', '--fullscreen=false', '--window_width=1152', '--window_height=648', '--video_mode_width=1280', '--video_mode_height=720', '--gpu_plugin=xenos', '--input_backend=xinput', '--mnk_mode=false', "--user_data_root=$(Nav-TestData -Copy $k)") + $copies[$k]   # (each copy its own folder, never the player's: tools\nav.ps1)
    Start-Turn   # (never two in the same moment: tools\test_build.ps1)
    $procs[$k] = Start-Process -FilePath $exe -WorkingDirectory $script:Build -ArgumentList $argv -PassThru
    Keep-Log $log $k $procs[$k].Id   # (a failed test's logs are kept: tools\keep_logs.ps1)
}
$t0 = Get-Date
Nav-Mute @($procs.Values | ForEach-Object { $_.Id })
if ($procs.Count -eq 2) { Nav-MultiLayout @($procs['on'].Id, $procs['off'].Id) } else { Nav-PlaceOnce @($procs.Values)[0].Id }   # (the test layout, tools\nav.ps1: two side by side; one copy alone in B's place)

$results = New-Object System.Collections.Generic.List[string]
function Result([string]$name, [bool]$ok, [string]$detail) { $results.Add(("{0}  {1}  {2}" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $name, $detail)) }

$on = "$dir\on.log"; $off = "$dir\off.log"
$pressStart = $null; $lastBoot = [datetime]::MinValue; $bootShots = 0; $movieOff = $null; $menu = $null; $startSent = $false
$end = $t0.AddSeconds($Seconds)
while ((Get-Date) -lt $end -and -not (($menu -or $Part -eq 'off') -and ($movieOff -or $Part -eq 'on'))) {
    if ($Part -ne 'off' -and -not $pressStart -and ((Get-Date) - $lastBoot).TotalMilliseconds -ge 400 -and (Get-Process -Id $procs['on'].Id -ErrorAction SilentlyContinue).MainWindowHandle -ne [IntPtr]::Zero) {   # (what ON shows before PRESS START: one picture each 0.4 s, for a person to look at)
        $lastBoot = Get-Date; Shot $procs['on'].Id ('on_boot_{0:D2}' -f $bootShots); $bootShots++
    }
    if ($Part -ne 'off' -and -not $pressStart -and (Has $on 'title: scene state 0\b')) {
        $pressStart = ((Get-Date) - $t0).TotalSeconds
        Start-Sleep -Milliseconds 800   # (the screen's fade-in, for the picture only)
        Shot $procs['on'].Id 'on_press_start'
    }
    if ($pressStart -and -not $startSent) { Nav-Keys 'enter' | Out-Null; $startSent = $true; $lastPress = Get-Date }
    if ($startSent -and -not $menu -and (Has $on 'title: (scene state 8|skipping the Xbox Live regulation check)')) {
        $menu = ((Get-Date) - $t0).TotalSeconds
        Start-Sleep -Milliseconds 1200
        Shot $procs['on'].Id 'on_title_menu'
    }
    if ($Part -ne 'on' -and -not $movieOff -and (Has $off 'movie open: caller=8233D0D4')) {
        $movieOff = ((Get-Date) - $t0).TotalSeconds
        Start-Sleep -Milliseconds 1500
        Shot $procs['off'].Id 'off_movie'
    }
    if ($startSent -and -not $menu -and ((Get-Date) - $lastPress).TotalSeconds -gt 3) { Nav-Keys 'enter' | Out-Null; $lastPress = Get-Date }   # (a press the screen was not ready for yet)
    Start-Sleep -Milliseconds 100
}

if ($Part -ne 'off') {
$onLines = @(Read-Log $on)
$beforeTitle = @($onLines | ForEach-Object { $_ } | Select-Object -First ([array]::FindIndex([string[]]$onLines, [Predicate[string]] { param($l) $l -match 'title: scene state 0\b' }) + 1))
Result 'ON: reaches PRESS START by itself' ([bool]$pressStart) $(if ($pressStart) { "after {0:N1} s" -f $pressStart } else { "not within $Seconds s" })
Result 'ON: opening movie skipped' (Has $on 'intro: opening movie skipped') ''
Result 'ON: no full-screen movie opened before the title' (-not ($beforeTitle | Where-Object { $_ -match 'movie open: .*pillarbox on' })) ''
$logos = @($beforeTitle | Where-Object { $_ -match 'intro: logo scene \w+ skipped' }).Count
Result 'ON: the logos skipped' ($logos -gt 0) "$logos logo scenes skipped"
Result 'ON: START on the pad reaches the title menu' ([bool]$menu) $(if ($menu) { "after {0:N1} s" -f $menu } else { 'no title menu' })
}
if ($Part -ne 'on') {
Result 'OFF (default): the opening movie still plays' ([bool]$movieOff) $(if ($movieOff) { "opened after {0:N1} s" -f $movieOff } else { "not within $Seconds s" })
Result 'OFF (default): nothing skipped by the option' (-not (Has $off 'intro: (opening movie|logo scene \w+) skipped')) ''
$offLines = @(Read-Log $off)
$movieAt = [array]::FindIndex([string[]]$offLines, [Predicate[string]] { param($l) $l -match 'movie open: caller=8233D0D4' })
$titleAt = [array]::FindIndex([string[]]$offLines, [Predicate[string]] { param($l) $l -match 'title: scene state 0\b' })
Result 'OFF (default): the opening movie comes before the title' ($movieAt -ge 0 -and ($titleAt -lt 0 -or $movieAt -lt $titleAt)) $(if ($movieAt -lt 0) { 'no opening movie' } else { 'the title came first' })
}

} finally {
    foreach ($p in @($procs.Values)) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue }
    Nav-PadsStop
}
$text = @("skip_intro_test $(Get-Date -Format 'yyyy-MM-dd HH:mm')") + $results
$text | Set-Content $out
$text
if ($results.Count -ne $Declared) { "this run gave $($results.Count) results, but the script declares $Declared"; exit 1000 }
exit @($results | Where-Object { $_ -like 'FAIL*' }).Count
