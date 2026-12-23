# The picture and the window, on an ultrawide setting (1720x720), as the game says in its log and as Windows has the window:
#   1  fullscreen = true in the settings: the window covers the main screen exactly and has no frame (borderless), and the opening movie is shown
#      in 16:9 (1280x720 of the 1720x720 picture: bars at the sides). F11 gives a window and fullscreen back, F10 quits the game.
#      (Fullscreen for some 15 seconds here, for a minute in part 2, and for some 15 seconds in part 3.)
#   2  from a window, as a player sets it: in SYSTEM: VIDEO OPTIONS, with the pad, DISPLAY MODE to BORDERLESS and ASPECT RATIO to AUTO (the display's own shape), OK:
#      the window covers the screen, the settings file has it. The menus come from cache:\ (they have the port's own button, QUIT TO DESKTOP), menus and the
#      briefing are 16:9, a mission fills the whole width, and F10 quits from there too
#   3  started again with nothing but that settings file: borderless again, and the opening movie in 16:9 with bars at the sides
# The keys are the copy's own keyboard's (--ac4_test_input).
#
#   powershell -File tools\run_tests.ps1 -Display        (this file is run by it)
#   ... -Count   prints how many results it gives, and runs nothing
param([switch]$Count)
$Declared = 21
if ($Count) { $Declared; exit 0 }
$root = Split-Path $PSScriptRoot -Parent
if (-not $env:NAV_COPY) { $env:NAV_COPY = 'display' }
$env:NAV_LOG = "$env:USERPROFILE\ac4_display_test.log"
. "$root\tools\ac4_pad.ps1"
if (-not ('DispWin' -as [type])) { Add-Type 'using System; using System.Runtime.InteropServices; public class DispWin { [StructLayout(LayoutKind.Sequential)] public struct R { public int L, T, Rt, B; } [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r); [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out R r); [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i); }' }
Add-Type -AssemblyName System.Windows.Forms
$script:n = 0; $script:fails = 0
function Result([string]$name, [bool]$ok, [string]$why = '') { $script:n++; if ($ok) { "PASS  $name" } else { $script:fails++; "FAIL  $name$(if ($why) { " : $why" })" } }
# The window as Windows has it: @{ Rect = 'x,y wxh'; Client = 'wxh'; Frame = has a title bar or a sizing frame }
function Win-State { $h = Nav-WindowOf (Nav-Game).Id; $r = New-Object DispWin+R; $c = New-Object DispWin+R; [void][DispWin]::GetWindowRect($h, [ref]$r); [void][DispWin]::GetClientRect($h, [ref]$c)
    @{ Rect = "$($r.L),$($r.T) $($r.Rt - $r.L)x$($r.B - $r.T)"; Client = "$($c.Rt)x$($c.B)"; Frame = [bool]([DispWin]::GetWindowLong($h, -16) -band 0x00C40000) } }
function Wait-Win([scriptblock]$Is, [int]$Seconds = 8) { $end = (Get-Date).AddSeconds($Seconds); do { $w = Win-State; if (& $Is $w) { break }; Start-Sleep -Milliseconds 200 } while ((Get-Date) -lt $end); $w }
function Say-Win($w) { "the window: $($w.Rect), inside $($w.Client), frame $($w.Frame)" }
# How wide the picture was shown at the line of the log that matches $Rx (its last): the last "picture: shown" line before it.
function Shown-At([string]$Rx) { $l = @(Get-Content $env:NAV_LOG); $at = -1; for ($i = 0; $i -lt $l.Count; $i++) { if ($l[$i] -match $Rx) { $at = $i } }
    if ($at -lt 0) { return "no line '$Rx'" }
    for ($i = $at; $i -ge 0; $i--) { if ($l[$i] -match 'picture: shown (\d+x\d+)') { return $Matches[1] } }; return 'never said' }
function Wait-Shown([string]$What, [int]$Seconds) { $end = (Get-Date).AddSeconds($Seconds); do { $s = Get-Content $env:NAV_LOG | Select-String 'picture: shown (\d+x\d+)' | Select-Object -Last 1; $s = if ($s) { $s.Matches.Groups[1].Value } else { '' }; if ($s -eq $What) { break }; Start-Sleep -Milliseconds 200 } while ((Get-Date) -lt $end); $s }
# (written without waiting for the copy to say it is done: it is gone by then)
function Press-F10 { $d = Nav-InputDir; Set-Content "$d\input.cmd.new" 'focus', 'key F10'; Move-Item "$d\input.cmd.new" "$d\input.cmd" -Force }
function Wait-Quit([Diagnostics.Process]$p) { if ($p.WaitForExit(15000)) { $p.ExitCode } else { 'still running after 15 s' } }
$b = [Windows.Forms.Screen]::PrimaryScreen.Bounds; $full = "$($b.X),$($b.Y) $($b.Width)x$($b.Height)"
$isFull = { param($w) $w.Rect -eq $full -and -not $w.Frame }; $isWindow = { param($w) $w.Client -eq '1152x648' -and $w.Frame }
$wide = '--video_mode_width=1720', '--video_mode_height=720', "--log_file=$($env:NAV_LOG -replace '\\', '/')", '--ac4_log_state=true', '--ac4_log_mouse_menu=true'
try {
    # --- 1: fullscreen ---
    Remove-Item $env:NAV_LOG -ErrorAction SilentlyContinue
    Nav-Launch (@('--fullscreen=true') + $wide)
    $p = Nav-Game; $null = $p.Handle
    $w = Wait-Win $isFull 20
    Result 'fullscreen: the window covers the main screen exactly, without a frame' (& $isFull $w) "$(Say-Win $w); the screen: $full"
    $movie = 'movie open: caller=8233D0D4'
    $null = Ac4-WaitLog $movie 40; Start-Sleep -Milliseconds 500
    Result 'the opening movie is shown in 16:9, with bars at the sides of the 1720x720 picture' ((Shown-At $movie) -eq '1280x720') (Shown-At $movie)
    Nav-Keys 'kb:f11'; $w = Wait-Win $isWindow
    Result 'F11 gives a window of the size set, with a frame' (& $isWindow $w) (Say-Win $w)
    Nav-Keys 'kb:f11'; $w = Wait-Win $isFull
    Result 'F11 again gives fullscreen back' (& $isFull $w) (Say-Win $w)
    Press-F10; $code = Wait-Quit $p
    Result 'F10 quits the game, in order (exit code 0)' ("$code" -eq '0') "exit code: $code"
    Result 'nothing crashed' (-not (Select-String -LiteralPath $env:NAV_LOG -Pattern '\[ac4\] crash:|\[critical\]' -Quiet))
    Copy-Item $env:NAV_LOG "$root\work\display1.log"

    # --- 2: from a window, by VIDEO OPTIONS ---
    $wide = $wide | Where-Object { $_ -notlike '--video_mode*' }   # (16:9, as a new player has it, until the menu says otherwise)
    $slot = Get-Content "$script:PadsDir\slots.txt" | Select-Object -First 1
    & powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\menu_test.ps1" -Tag display -KeepRunning -GameArgs "$($wide -join ','),--ac4_test_pad=$slot" | Out-Null
    $up = Ac4-WaitLog 'buttons: .*(^|\s)BC2@' 20
    $p = Nav-Game; $null = $p.Handle
    Result 'the mission menu is up' $up
    Start-Sleep -Seconds 5   # (the mission menu takes no input for a few seconds after it appears)
    & powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\seq.ps1" -Steps 'go 1118,605 3500' | Out-Null
    $l = Get-Content $env:NAV_LOG | Select-String 'buttons: .*(^|\s)2400@' | Select-Object -Last 1
    Result 'the game reads its menus from cache:\: SYSTEM has the port''s QUIT TO DESKTOP' ([bool]$l) "$(Get-Content $env:NAV_LOG | Select-String 'buttons:' | Select-Object -Last 1)"
    # (the game looks in cache:\ before each read of the disc: "no such file", c000000f, is the device's own answer; without the device it is another)
    # (only a look for a file that is not there is logged, and how many there are varies with the loading pictures: none at all on 2026-12-22. Then the
    # menu read from cache:\ just above is the answer)
    $looks = @(Get-Content $env:NAV_LOG | Select-String "path='cache:"); $miss = @($looks | Where-Object { $_ -notmatch '-> 0xc000000f' })
    Result 'the game''s cache device cache:\ is there and answers' (($looks.Count -gt 0 -or $l) -and -not $miss.Count) "$($looks.Count) looks, $($miss.Count) without an answer, the first: $($miss | Select-Object -First 1)"
    $file = "$script:TestDir\ac4.toml"
    $null = Ac4-FocusTo '2401' 'down'; Nav-Keys 'space'; $null = Ac4-WaitFocus @('2410') 8; Start-Sleep -Milliseconds 700
    # (a row's value, by the pad's right, until the game says it is this one)
    function Set-Row([string]$row, [string]$rx) { for ($k = 0; $k -lt 6; $k++) { $had = @(Get-Content $env:NAV_LOG).Count; Nav-Keys 'right'; $end = (Get-Date).AddSeconds(30); do { Start-Sleep -Milliseconds 150; $v = @(Get-Content $env:NAV_LOG | Select-Object -Skip $had) -match "state: value $row " } while (-not $v -and (Get-Date) -lt $end); if ($v -match $rx) { return $true } }; return $false }
    $t = [Diagnostics.Stopwatch]::StartNew()
    $set = Set-Row '2410' 'value 2410 BORDERLESS'; $w = Wait-Win $isFull 10; $took = [math]::Round($t.Elapsed.TotalSeconds, 1)
    "  DISPLAY MODE to BORDERLESS took $took s"
    Result 'VIDEO OPTIONS: DISPLAY MODE BORDERLESS covers the main screen exactly, without a frame' ($set -and (& $isFull $w)) "$(Say-Win $w); the screen: $full"
    $null = Ac4-FocusTo '2412' 'down'; $set = Set-Row '2412' 'value 2412 AUTO'
    $null = Ac4-FocusTo '232F' 'up'; Nav-Keys 'space'; $left = Ac4-WaitFocus @('2401') 30
    Result 'VIDEO OPTIONS: ASPECT RATIO AUTO is chosen, and OK leaves for the SYSTEM menu' ($set -and $left) "highlight on $(Ac4-Focus)"
    $toml = "$(Get-Content $file -Raw -ErrorAction SilentlyContinue)"; $shape = if ($toml -match '(?m)^video_mode_width\s*=\s*(\d+)') { [int]$Matches[1] } else { 0 }
    Result 'both are kept in the settings file, the shape as the display''s' ($toml -match '(?m)^fullscreen\s*=\s*true' -and [math]::Abs($shape / 720 - $b.Width / $b.Height) -lt 0.02) "video_mode_width $shape; $(@($toml -split "`n" -match '^(fullscreen|video_mode)') -join ', ')"
    $s = Wait-Shown '1280x720' 10
    Result 'the menus are shown in 16:9 on the wide picture, with bars at the sides' ($s -eq '1280x720' -and [bool](Select-String -LiteralPath $env:NAV_LOG -Pattern 'picture: shown' -Quiet)) "shown: $s"
    # (B, again if the menu was still coming up and took none)
    for ($i = 0; $i -lt 4 -and (Ac4-Focus) -in '2400', '2401', '2328'; $i++) { Start-Sleep -Milliseconds 1200; Nav-Keys 'backspace'; $null = Ac4-WaitFocus @('BC2', 'BC3', 'BC4') 4 }
    Start-Sleep -Milliseconds 1500
    for ($i = 0; $i -lt 8 -and (Get-Content $env:NAV_LOG | Select-String 'state: top=.* pane=(\S+)' | Select-Object -Last 1).Matches.Groups[1].Value -ne 'list'; $i++) { Nav-Keys 'left'; Start-Sleep -Milliseconds 700 }
    Start-Sleep -Seconds 1; Nav-Keys 'space'; $null = Ac4-WaitFocus @('2') 6; Start-Sleep -Milliseconds 500
    Nav-Keys 'left'; Start-Sleep -Seconds 1; Nav-Keys 'space'
    $on = Ac4-WaitLog 'picture: gameplay' 90
    Result 'a mission starts' $on "highlight on $(Ac4-Focus)"
    $brief = 'movie open: caller=\w+ .*brf_\w+\.wmv.*pillarbox on'
    Result 'its briefing movie is shown in 16:9, with bars at the sides' ((Shown-At $brief) -eq '1280x720') (Shown-At $brief)
    $s = Wait-Shown "${shape}x720" 20
    Result 'the mission fills the whole width, the shape of the display' ($shape -gt 1280 -and $s -eq "${shape}x720") "$s, wanted ${shape}x720"
    $l = @(Get-Content $env:NAV_LOG); $bad = @(); $shown = ''
    foreach ($x in $l) { if ($x -match 'picture: shown (\d+x\d+) \((\w+)\)') { if (($Matches[2] -eq 'gameplay') -ne ($Matches[1] -ne '1280x720')) { $bad += $x } } }
    Result 'nothing but the mission was ever shown wide' (-not $bad.Count -and $l.Count) ($bad -join '; ')
    Press-F10; $code = Wait-Quit $p
    Result 'F10 quits from a mission too (exit code 0)' ("$code" -eq '0') "exit code: $code"
    Result 'nothing crashed there' (-not (Select-String -LiteralPath $env:NAV_LOG -Pattern '\[ac4\] crash:|\[critical\]' -Quiet))
    Copy-Item $env:NAV_LOG "$root\work\display2.log"

    # --- 3: started again, on the settings the menu kept ---
    Remove-Item $env:NAV_LOG -ErrorAction SilentlyContinue
    $env:NAV_NO_PLACE = '1'
    try { Nav-Launch @("--user_data_root=$script:TestDir", "--log_file=$($env:NAV_LOG -replace '\\', '/')", '--log_level=debug', '--ac4_log_state=true') } finally { $env:NAV_NO_PLACE = $null }
    $w = Wait-Win $isFull 20
    Result 'started again, it is borderless on the whole main screen by itself' (& $isFull $w) "$(Say-Win $w); the screen: $full"
    $null = Ac4-WaitLog $movie 40; Start-Sleep -Milliseconds 500
    Result 'and the opening movie is shown in 16:9, with bars at the sides' ((Shown-At $movie) -eq '1280x720') (Shown-At $movie)
    Copy-Item $env:NAV_LOG "$root\work\display3.log"
} finally { Nav-Stop; Nav-PadsStop }
if ($script:n -ne $Declared) { "this run gave $($script:n) results, but the script declares $Declared"; exit 1000 }
exit $script:fails
