# A controller that is neither an Xbox pad nor one SDL knows by itself, in a copy that reads controllers as a player's does (input_backend sdl, no
# --ac4_test_pad): a HID gamepad in Windows with the numbers of a maker in the mapping list the game downloads (ViGEmBus, tools\testpad.ps1, New-OddPad).
#   1  without the list: the game has no such controller, and its START does nothing
#   2  with the list a player's first start downloads: the game names the controller, and START, the D-pad, the stick, the bottom button (A) and the
#      right one (B) do in the menus what an Xbox pad's do
# The copy has to be the active window while it runs (the SDL driver lets go of its controllers otherwise), about a minute.
#
#   powershell -File tools\run_tests.ps1 -Controller        (this file is run by it)
#   ... -Count   prints how many results it gives, and runs nothing
param([switch]$Count)
$Declared = 11
if ($Count) { $Declared; exit 0 }
$root = Split-Path $PSScriptRoot -Parent
if (-not $env:NAV_COPY) { $env:NAV_COPY = 'controller' }
$env:NAV_LOG = "$env:USERPROFILE\ac4_controller_test.log"
. "$root\tools\ac4_pad.ps1"
. "$root\tools\testpad.ps1"
$script:n = 0; $script:fails = 0
function Result([string]$name, [bool]$ok, [string]$why = '') { $script:n++; if ($ok) { "PASS  $name" } else { $script:fails++; "FAIL  $name$(if ($why) { " : $why" })" } }
function Lines { @(Get-Content $env:NAV_LOG -ErrorAction SilentlyContinue) }
function Wait-New([int]$had, [string]$rx, [int]$seconds) { $end = (Get-Date).AddSeconds($seconds); do { if (@(Lines | Select-Object -Skip $had) -match $rx) { return $true }; Start-Sleep -Milliseconds 100 } while ((Get-Date) -lt $end); return $false }
# (one press of the pad, and what the game says after it)
function Step([string]$name, [scriptblock]$press, [string]$rx, [int]$seconds = 6) { $had = (Lines).Count; & $press; $ok = Wait-New $had $rx $seconds; Result $name $ok "wanted '$rx'; the game says: $(@(Lines | Select-Object -Skip $had | Where-Object { $_ -match 'state: top|title: scene' } | Select-Object -Last 2) -join ' / ')" }
$vendor = 0x11C0; $product = 0x5503; $id = '03000000c01100000355'   # (Acrux: buttons as New-OddPad's)
$pad = $null
try {
    $data = Nav-TestData; $list = "$data\gamecontrollerdb.txt"
    $entry = @(Get-Content $list -ErrorAction SilentlyContinue | Where-Object { $_ -like "$id*platform:Windows*" })
    Result 'the downloaded list has the controller' ($entry.Count -eq 1 -and $entry[0] -match 'a:b1,b:b2,' -and $entry[0] -match 'start:b9,') "$list : $($entry.Count) entries"
    $name = "$($entry | Select-Object -First 1)".Split(',')[1]
    $pad = New-OddPad $vendor $product
    Start-Sleep -Seconds 2
    $there = @(Get-CimInstance Win32_PnPEntity -Filter "DeviceID LIKE 'HID%VID_11C0&PID_5503%'")
    Result 'Windows has it, as a game controller of its own kind and not as an Xbox pad' ($there.Count -ge 1) "$($there.Count) devices"
    $args0 = "--user_data_root=$data", "--log_file=$($env:NAV_LOG -replace '\\', '/')", '--log_level=debug', '--fullscreen=false', '--window_width=1152', '--window_height=648', '--input_backend=sdl', '--ac4_test_pad=-1', '--ac4_log_state=true', '--ac4_log_mouse_menu=true'

    # --- 1: without the list ---
    Remove-Item $list; Remove-Item $env:NAV_LOG -ErrorAction SilentlyContinue
    Nav-Launch ($args0 + '--ac4_auto_controller_db=false')
    $up = Wait-New 0 'title: scene state 0\b' 150; Start-Sleep -Seconds 3
    [void](Nav-Input @('focus'))
    $had = (Lines).Count; 1..4 | ForEach-Object { $pad.Press('start'); Start-Sleep -Milliseconds 700 }
    Result 'without the list the game has no such controller, and START does nothing at PRESS START' ($up -and -not (@(Lines) -match "controllers: $([regex]::Escape($name))") -and -not (@(Lines | Select-Object -Skip $had) -match 'state: .* title=1F[4-9A-F]\b')) "at PRESS START: $up; $(@(Lines) -match '\[ac4\] controllers:' -join ' / ')"
    Nav-Stop

    # --- 2: with it ---
    Copy-Item "$script:TestSeed\gamecontrollerdb.txt" $list; Remove-Item $env:NAV_LOG -ErrorAction SilentlyContinue
    Nav-Launch $args0
    $known = Wait-New 0 "controllers: $([regex]::Escape($name)) \(" 60
    Result "with the list the game has it by its name ($name)" $known "$(@(Lines) -match '\[ac4\] controllers:' -join ' / ')"
    # (START past the logos and the opening movie, as a player's)
    $end = (Get-Date).AddSeconds(60); $null = Wait-New 0 'movie open: caller=8233D0D4' 60; [void](Nav-Input @('focus'))
    while (-not (@(Lines) -match 'title: scene state 0\b') -and (Get-Date) -lt $end) { $pad.Press('start'); Start-Sleep -Milliseconds 1200 }
    Result 'START skips the opening movie' ([bool](@(Lines) -match 'title: scene state 0\b'))
    Start-Sleep -Seconds 2
    $had = (Lines).Count; for ($k = 0; $k -lt 4 -and -not (@(Lines | Select-Object -Skip $had) -match 'state: .* title=1F[4-9A-F]\b'); $k++) { $pad.Press('start'); $null = Wait-New $had 'state: .* title=1F[4-9A-F]\b' 4 }
    Result 'START brings up the title menu' ([bool](@(Lines | Select-Object -Skip $had) -match 'state: .* title=1F[4-9A-F]\b'))
    Start-Sleep -Seconds 2
    $was = Ac4-Title
    Step 'the D-pad''s down moves the highlight' { $pad.Press('South') } "state: .* title=(?!$was\b)1F[4-9A-F]\b"
    Step 'and its up moves it back' { Start-Sleep -Milliseconds 500; $pad.Press('North') } "state: .* title=$was\b"
    Step 'the left stick down moves it too' { Start-Sleep -Milliseconds 500; $pad.StickY(255) } "state: .* title=(?!$was\b)1F[4-9A-F]\b"
    Start-Sleep -Milliseconds 800
    # (on SPLIT-SCREEN or whichever entry it is: the bottom button chooses it, the right one goes back to the title menu)
    $on = Ac4-Title
    $had = (Lines).Count; $pad.Press('bottom'); $in = Wait-New $had 'buttons: |title: scene state [1-9]' 15; Start-Sleep -Seconds 3
    $had2 = (Lines).Count; $pad.Press('right'); $out = Wait-New $had2 "state: .* title=$on\b|title: scene state" 15
    Result 'the bottom button is A (it opens the entry), the right one B (it goes back)' ($in -and $out) "entry $on opened: $in, back: $out"
    Result 'nothing crashed' ([bool](Nav-Game) -and -not (Select-String -LiteralPath $env:NAV_LOG -Pattern '\[ac4\] crash:' -Quiet))
    Copy-Item $env:NAV_LOG "$root\work\controller.log"
} finally { Nav-Stop; if ($pad) { $pad.Disconnect() }; Nav-PadsStop }
if ($script:n -ne $Declared) { "this run gave $($script:n) results, but the script declares $Declared"; exit 1000 }
exit $script:fails
