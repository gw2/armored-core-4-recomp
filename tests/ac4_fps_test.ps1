# The frame rate log (--ac4_log_fps, ac4\src\ac4_frameprof.cpp), and with it FRAME RATE itself: what For Answer's tools\fa_fps.ps1 measures.
# For FRAME RATE 60 and for 90 (video_mode_refresh_rate, given on the command line: no settings file is changed) one copy goes to the mission
# menu with its pad, is measured there, starts a mission and is measured there too, the AC standing still. Once a second the game logs
#   fps: <frames a second> (menu|mission) step <seconds>, the limiter's last sleep <microseconds> us
# and that is all this reads. Expected:
#   the mission menu   60 a second whatever the rate (menus and videos are held to 60), the time step a sixtieth of a second
#   the mission        the rate chosen, the time step one over it, and no frame held back
#   at 90              frames held back in the menu (the limiter's sleep is above 0)
# Within 3 percent (the time step: 5). The step logged is one frame's, and single frames come up to some 15 percent early or late: so it is averaged
# over 20 readings in the menu and 30 in a mission (8 were too few: 5.05 percent off on 2026-12-23, at a steady 90 a second). A rate the PC does not reach in that mission fails here: the PC's limit, not the game's.
#
#   powershell -File tools\run_tests.ps1 -Fps        (this file is run by it)
#   ... -Count   prints how many results it gives, and runs nothing
param([switch]$Count)
$Declared = 14
if ($Count) { $Declared; exit 0 }
$root = Split-Path $PSScriptRoot -Parent
if (-not $env:NAV_COPY) { $env:NAV_COPY = 'fps' }
$env:NAV_LOG = "$env:USERPROFILE\ac4_fps_test.log"
. "$root\tools\ac4_pad.ps1"
$script:n = 0; $script:fails = 0
function Result([string]$name, [bool]$ok, [string]$why = '') { $script:n++; if ($ok) { "PASS  $name$(if ($why) { "  ($why)" })" } else { $script:fails++; "FAIL  $name$(if ($why) { " : $why" })" } }
# $Take readings of the place asked for ('menu' or 'mission') from now on, the first two left out; fewer if they do not come in time.
function Measure-Fps([string]$Where, [int]$Take) {
    $had = @(Get-Content $env:NAV_LOG).Count; $rx = "fps: ([0-9.]+) \($Where\) step ([0-9.]+), the limiter's last sleep (\d+) us"
    $end = (Get-Date).AddSeconds($Take + 12)
    do { Start-Sleep -Milliseconds 300; $m = @(Get-Content $env:NAV_LOG | Select-Object -Skip $had | Select-String $rx) } while ($m.Count -lt $Take + 2 -and (Get-Date) -lt $end)
    $m = @($m | Select-Object -Skip 2)
    if (-not $m.Count) { return @{ N = 0; Fps = 0; Step = 0; Sleep = -1; Text = 'the game logged no frame rate' } }
    $g = { param($i) @($m | ForEach-Object { [double]$_.Matches[0].Groups[$i].Value }) }
    $r = @{ N = $m.Count; Fps = [math]::Round((& $g 1 | Measure-Object -Average).Average, 1); Step = (& $g 2 | Measure-Object -Average).Average; Sleep = (& $g 3 | Measure-Object -Maximum).Maximum }
    $r.Text = "$($r.Fps) a second, time step $([math]::Round($r.Step * 1000, 2)) ms, longest sleep $($r.Sleep) us, over $($r.N) readings"
    $r
}
function Near([double]$v, [double]$want, [double]$part) { [math]::Abs($v - $want) -le $part * $want }
try {
    foreach ($rate in 60, 90) {
        Nav-PadConnect
        $slot = Get-Content "$script:PadsDir\slots.txt" | Select-Object -First 1
        & powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\menu_test.ps1" -Tag fps -KeepRunning -GameArgs "--video_mode_refresh_rate=$rate,--ac4_log_fps=true,--ac4_log_state=true,--log_file=$($env:NAV_LOG -replace '\\', '/'),--ac4_test_pad=$slot" | Out-Null
        $up = Ac4-WaitLog 'buttons: .*(^|\s)BC2@' 20
        Result "FRAME RATE ${rate}: the mission menu is up" $up
        Start-Sleep -Seconds 5   # (the mission menu takes no input for a few seconds after it appears)
        $r = Measure-Fps 'menu' 20
        Result "FRAME RATE ${rate}: the mission menu runs at 60" ($r.N -and (Near $r.Fps 60 0.03)) $r.Text
        Result "FRAME RATE ${rate}: its time step is a sixtieth of a second" ($r.N -and (Near $r.Step (1 / 60) 0.05)) $r.Text
        if ($rate -gt 60) { Result "FRAME RATE ${rate}: the menu's frames are held back, and the log says how long" ($r.Sleep -gt 0) $r.Text }
        # (into the mission as tests\ac4_display_test.ps1 goes: the list of missions, the first, its briefing, START)
        for ($i = 0; $i -lt 8 -and "$(Get-Content $env:NAV_LOG | Select-String 'state: top=.* pane=(\S+)' | Select-Object -Last 1 | ForEach-Object { $_.Matches[0].Groups[1].Value })" -ne 'list'; $i++) { Nav-Keys 'left'; Start-Sleep -Milliseconds 700 }
        Start-Sleep -Seconds 1; Nav-Keys 'space'; $null = Ac4-WaitFocus @('2') 6; Start-Sleep -Milliseconds 500
        Nav-Keys 'left'; Start-Sleep -Seconds 1; Nav-Keys 'space'
        $on = Ac4-WaitLog 'picture: gameplay' 90
        Result "FRAME RATE ${rate}: a mission starts" $on "highlight on $(Ac4-Focus)"
        $r = Measure-Fps 'mission' 30
        Result "FRAME RATE ${rate}: the mission runs at $rate" ($r.N -and (Near $r.Fps $rate 0.03)) $r.Text
        Result "FRAME RATE ${rate}: its time step is 1/$rate of a second, and no frame is held back" ($r.N -and (Near $r.Step (1 / $rate) 0.05) -and $r.Sleep -eq 0) $r.Text
        Copy-Item $env:NAV_LOG "$root\work\fps_$rate.log"
        Nav-Stop
    }
    Result 'nothing crashed' (-not (Select-String -LiteralPath "$root\work\fps_60.log", "$root\work\fps_90.log" -Pattern '\[ac4\] crash:|\[critical\]' -Quiet))
} finally { Nav-Stop; Nav-PadsStop }
if ($script:n -ne $Declared) { "this run gave $($script:n) results, but the script declares $Declared"; exit 1000 }
exit $script:fails
