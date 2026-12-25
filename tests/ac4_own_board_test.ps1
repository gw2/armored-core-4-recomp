# The port's own leaderboard list (ac4_native_board = false; the game's own ranking is the default), with the server's ranking: its rows with the pad,
# the wheel, the mouse and the keyboard, and the pilot's page a row opens, compared with what the server itself says of that pilot.
# One copy, through the real menus, on a folder of its own; nothing is changed on the server.
# -Native: the game's own ranking, the LEADERBOARDS every player has: the wheel scrolls it, the pointer chooses a row, and A, Enter or a click on a row opens the
# pilot's page over it; closed, the ranking is still there.
#
#   powershell -File tools\run_tests.ps1 -OwnBoard, or -Board for the game's own        (this file is run by it)
#   ... -Count   prints how many results it gives, and runs nothing
param([string]$Server = 'acmp.duckdns.org', [switch]$Native, [switch]$Count)
$Declared = if ($Native) { 23 } else { 20 }
if ($Count) { $Declared; exit 0 }
$root = Split-Path $PSScriptRoot -Parent
if (-not $env:NAV_COPY) { $env:NAV_COPY = 'ownboard' }
$env:NAV_LOG = "$env:USERPROFILE\ac4_$(if ($Native) { 'game' } else { 'own' })_board_test.log"
. "$root\tools\ac4_pad.ps1"
$script:n = 0; $script:fails = 0; $script:mark = 0
function Result([string]$name, [bool]$ok, [string]$why = '') { $script:n++; if ($ok) { "PASS  $name" } else { $script:fails++; "FAIL  $name$(if ($why) { " : $why" })" } }
function New-Lines { @(Get-Content $env:NAV_LOG | Select-Object -Skip $script:mark) }
function Mark { $script:mark = @(Get-Content $env:NAV_LOG).Count }
function Wait-New([string]$Rx, [int]$Seconds = 6) { $end = (Get-Date).AddSeconds($Seconds); do { if (@(New-Lines) -match $Rx) { return $true }; Start-Sleep -Milliseconds 150 } while ((Get-Date) -lt $end); return $false }
function Said { "$(@(New-Lines) -match '\[ac4\] (overlay|online): ' | Select-Object -Last 2)" }
function Step([string]$Name, [scriptblock]$Do, [string]$Rx, [int]$Seconds = 6) { Mark; & $Do | Out-Null; $ok = Wait-New $Rx $Seconds; Result $Name $ok "wanted '$Rx', the game says: $(Said)" }
function Row([int]$r) { "overlay: leaderboard, row $r, button -1, of " }
# LEADERBOARDS asks which of the two rankings: 1 VS 1, the first.
function Open-Board { Nav-Keys 'space'; $null = Wait-New 'overlay: LEADERBOARDS, row 0' 10; Start-Sleep -Milliseconds 700; Nav-Keys 'space' }
function Point([double]$x, [double]$y) { $p = Nav-ClientPoint $x $y; "move $($p[0]) $($p[1])" }
# What the game must say of a pilot, by the server's own answer.
function Page-Of([string]$name) { $s = Invoke-RestMethod -Uri "https://$Server/v1/pilots/$([uri]::EscapeDataString($name))?limit=4&game=ac4" -TimeoutSec 15
    @{ Line = "online: pilot $([regex]::Escape($name)): rating $($s.rating), $($s.wins) won, $($s.losses) lost, $($s.draws) drawn; $(@($s.recent).Count) recent matches \($(@($s.recent | ForEach-Object { $_.outcome }) -join ' ')\)"; Draws = $s.draws } }
# The statistics on that page, by the server's own answer; and the first pilot of the rows shown who has any (one that has fought with this port).
function Stats-Of([string]$name) { $s = Invoke-RestMethod -Uri "https://$Server/v1/pilots/$([uri]::EscapeDataString($name))/statistics?game=ac4" -TimeoutSec 15
    $list = { param($of) (@($of) | ForEach-Object { " '$($_.name)' x$($_.count)" }) -join '' }
    @{ Shots = $s.shots; Line = "overlay: pilot statistics, .*, '$([regex]::Escape($name))', shots $($s.shots), average AP $($s.average_ap), parts$([regex]::Escape((& $list $s.parts))), schematics$([regex]::Escape((& $list $s.schematics)))\s*$" } }
function First-WithStats([int]$Shown) { for ($k = 0; $k -lt [math]::Min($Shown, $board.Count); $k++) { if ((Stats-Of $board[$k].name).Shots) { return $k } }; throw "none of the first $Shown pilots has fired a shot: play the ranked test first" }
$rowY = { param($i) 244 + 48 * $i }
try {
    $board = @(Invoke-RestMethod -Uri "https://$Server/v1/leaderboard?limit=50&game=ac4&board=duel" -TimeoutSec 15 | ForEach-Object { $_ })
    Remove-Item $env:NAV_LOG -ErrorAction SilentlyContinue
    $env:NAV_ONLINE_KEY = "$env:USERPROFILE\ac4_team_online\1\online_key.txt"   # (the pilot this copy signs in as is kept, not signed up anew each time)
    Nav-Launch @("--ac4_native_board=$(if ($Native) { 'true' } else { 'false' })", "--ac4_online_dir=$($env:USERPROFILE -replace '\\', '/')/ac4_test_$env:NAV_COPY", "--log_file=$($env:NAV_LOG -replace '\\', '/')", '--ac4_log_state=true', '--ac4_log_mouse_menu=true', '--mnk_mode=true')   # (INPUT DEVICE with the keyboard, as a player who uses one has it)
    $why = Ac4-PassTitle; if ($why) { throw $why }
    # MULTIPLAYER, "Load game progress data?" NO, ONLINE, LEADERBOARDS
    if (Ac4-TitleTo '1F6') { Nav-Keys 'space' }; Start-Sleep -Seconds 3
    & powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\seq.ps1" -Steps 'go 731,382 3000; go 210,163 3000' | Out-Null
    # (a new player: CUSTOM MATCH's form has the server for everybody. LEADERBOARDS before any form is tests\ac4_default_server_test.ps1's)
    $null = Ac4-FocusTo '1B6D' 'up'; Nav-Keys 'space'; $null = Ac4-WaitFocus @('1B7A', '1B76', '1B77') 15; Start-Sleep -Milliseconds 800
    $null = Ac4-FocusTo '1B76'
    Step 'CUSTOM MATCH''s form of a new player has the server for everybody' { Nav-Keys 'space' } 'overlay: connect form, row \d col \d, server ''acmp\.duckdns\.org''' 10
    Step 'the server on that form: it answers' { Ac4-Form 'connect' $Server } 'matchmaking: (\d+|No) matches listed' 90
    # (B: from the list to the form, from the form to PLAYER MATCH, from there to the ONLINE menu)
    Start-Sleep -Seconds 1; Nav-Keys 'backspace'; Start-Sleep -Milliseconds 1500; if ((Ac4-Overlay) -notmatch '^closed') { Nav-Keys 'backspace'; Start-Sleep -Milliseconds 1500 }
    Nav-Keys 'backspace'; $null = Ac4-WaitFocus @('1B6C', '1B6D', '1B6E', '1B6F') 10; Start-Sleep -Milliseconds 800
    $null = Ac4-FocusTo '1B6F'
    if ($Native) {
        function Board([int]$r) { "state: board row $r of $($board.Count)\b" }
        function From([int]$f) { "state: board row \d+ of $($board.Count).*, 8 shown from row $f\s*$" }
        $rowAt = { param($i) 264 + 50 * $i }   # (the middle of the i-th row shown)
        Step 'LEADERBOARDS opens the game''s own ranking with every pilot of the server' { Open-Board } "online: the ranking: $($board.Count) rows" 20
        Result 'on its first row, eight rows shown' (Wait-New "state: board row 0 of $($board.Count).*, 8 shown from row 0" 10) (Said)
        Start-Sleep -Seconds 2   # (the board opens with an animation)
        Step 'mouse: pointing at the third row chooses it' { Nav-Input @('focus', (Point 640 (& $rowAt 2))) } (Board 2)
        Step 'wheel: down scrolls the ranking a row' { Nav-Input @('wheel -1') } (From 1)
        Step 'wheel: down again scrolls to the last pilot, and no further' { 1..$board.Count | ForEach-Object { Nav-Input @('wheel -1', 'wait 150') } } (From ($board.Count - 8))
        Step 'mouse: pointing at the last row shown chooses the last pilot' { Nav-Input @((Point 640 (& $rowAt 7))) } (Board ($board.Count - 1))
        Step 'wheel: up scrolls back to the first' { 1..$board.Count | ForEach-Object { Nav-Input @('wheel 1', 'wait 150') } } (From 0)
        # --- the pilot's page: by a click, the pad's A, and Enter; closed three ways ---
        $i = 1; for ($k = 1; $k -lt [math]::Min(8, $board.Count); $k++) { if ($board[$k].draws) { $i = $k; break } }   # (a pilot with draws)
        $p = Page-Of $board[$i].name
        Step "mouse: a click on row $($i + 1) opens the page of $($board[$i].name), with the server's numbers" { Nav-Input @((Point 640 (& $rowAt $i)), 'wait 400', 'click left') } $p.Line 15
        Result 'its texts are in the game''s own font' (Wait-New 'overlay font: pilot page: [1-9]\d* texts in the game''s font, 0 in another' 8) (Said)
        Step 'pad: B closes the page' { Start-Sleep -Milliseconds 500; Nav-Keys 'backspace' } 'overlay: closed'
        Start-Sleep -Milliseconds 800
        Step 'and the ranking is still there: up goes to the pilot above' { Nav-Keys 'up' } (Board ($i - 1))
        $p = Page-Of $board[$i - 1].name
        Step "pad: A opens the page of $($board[$i - 1].name)" { Nav-Keys 'space' } $p.Line 15
        Step 'mouse: a click on BACK closes it' { $null = Wait-New 'overlay: pilot page'; Start-Sleep -Milliseconds 500; Nav-Input @((Point 344 593), 'wait 300', 'click left') } 'overlay: closed'
        Start-Sleep -Milliseconds 800
        # (the pad's up put the chosen row in the middle of the view, as the game does: back to the top with the wheel, or the first row shown is another)
        Nav-Input @((Point 640 (& $rowAt 3)), 'wait 300') | Out-Null; 1..$board.Count | ForEach-Object { Nav-Input @('wheel 1', 'wait 150') | Out-Null }; Start-Sleep -Milliseconds 500
        Mark; Nav-Input @((Point 640 (& $rowAt 0))) | Out-Null; $null = Wait-New (Board 0)
        $p = Page-Of $board[0].name
        Step "keyboard: Enter opens the page of $($board[0].name)" { Nav-Keys 'kb:enter' } $p.Line 15
        Step 'keyboard: Esc closes it' { $null = Wait-New 'overlay: pilot page'; Start-Sleep -Milliseconds 500; Nav-Keys 'kb:esc' } 'overlay: closed'
        Start-Sleep -Milliseconds 800
        $i = First-WithStats 8; $p = Page-Of $board[$i].name; $null = Wait-New 'overlay: closed'
        Nav-Input @((Point 640 (& $rowAt $i)), 'wait 400', 'click left') | Out-Null; $null = Wait-New $p.Line 15; $null = Wait-New 'overlay: pilot page'; Start-Sleep -Milliseconds 500
        Step "pad: X shows the statistics of $($board[$i].name): the shots, the parts and the schematics the server has" { Nav-Keys 'l' } (Stats-Of $board[$i].name).Line
        Step 'pad: X again shows the matches' { Nav-Keys 'l' } 'overlay: pilot page'
        Nav-Keys 'backspace'; $null = Wait-New 'overlay: closed'; Start-Sleep -Milliseconds 800
        Nav-Input @((Point 640 (& $rowAt 0))) | Out-Null; $null = Wait-New (Board 0)
        Step 'pad: X (SHOW GAMER CARD) leaves the ranking as it is: down goes on in it' { Nav-Keys 'l'; Start-Sleep -Seconds 2; Nav-Keys 'down' } (Board 1)
        Step 'pad: down goes on in the ranking' { Nav-Keys 'down' } (Board 2)
        Step 'pad: B leaves it for the MULTIPLAYER menu' { Nav-Keys 'backspace' } 'buttons: .*(^|\s)1B58@' 10
        Result 'nothing crashed' ([bool](Nav-Game) -and -not (Select-String -LiteralPath $env:NAV_LOG -Pattern '\[ac4\] crash:' -Quiet))
        Copy-Item $env:NAV_LOG "$root\work\game_board.log"
    } else {
    Step 'LEADERBOARDS opens the list with every pilot of the server' { Open-Board } "online: leaderboards: $($board.Count) rows" 20
    Result 'on its first row' (Wait-New (Row 0)) (Said)
    Result 'its texts are in the game''s own font' (Wait-New 'overlay font: leaderboard: [1-9]\d* texts in the game''s font, 0 in another') (Said)
    Step 'pad: down goes to the second pilot' { Nav-Keys 'down' } (Row 1)
    Step 'wheel: down goes one row down' { Nav-Input @('focus', (Point 640 180), 'wheel -1') } (Row 2)
    Step 'wheel: eight more scroll past the seven rows shown' { 1..8 | ForEach-Object { Nav-Input @('wheel -1', 'wait 120') } } (Row 10)
    Step 'wheel: up goes one row up' { Nav-Input @('wheel 1') } (Row 9)
    Step 'keyboard: the up arrow goes one row up' { Nav-Keys 'kb:up' } (Row 8)
    Step 'wheel: up to the first pilot' { 1..9 | ForEach-Object { Nav-Input @('wheel 1', 'wait 120') } } (Row 0)

    $p = Page-Of $board[0].name
    Step "pad: A opens the first pilot's page, with the server's numbers" { Nav-Keys 'space' } $p.Line 15
    Result 'its texts are in the game''s own font' (Wait-New 'overlay font: pilot page: [1-9]\d* texts in the game''s font, 0 in another') (Said)
    Step 'pad: B goes back to the list, on the same row' { Nav-Keys 'backspace' } (Row 0) 15
    # (a pilot with a draw)
    $i = 1; for ($k = 1; $k -lt [math]::Min(7, $board.Count); $k++) { if ($board[$k].draws) { $i = $k; break } }
    $p = Page-Of $board[$i].name
    Step "mouse: a click on row $($i + 1) opens the page of $($board[$i].name), with the server's numbers" { Nav-Input @((Point 640 (& $rowY $i)), 'wait 300', 'click left') } $p.Line 15
    Step 'keyboard: Esc goes back to the list, on that row' { $null = Wait-New 'overlay: pilot page'; Start-Sleep -Milliseconds 400; Nav-Keys 'kb:esc' } (Row $i) 15
    $i = First-WithStats 7; $p = Page-Of $board[$i].name; Start-Sleep -Milliseconds 500; Mark
    Nav-Input @((Point 640 (& $rowY $i)), 'wait 300', 'click left') | Out-Null; $null = Wait-New $p.Line 15; $null = Wait-New 'overlay: pilot page'; Start-Sleep -Milliseconds 500
    Step "pad: X shows the statistics of $($board[$i].name): the shots, the parts and the schematics the server has" { Nav-Keys 'l' } (Stats-Of $board[$i].name).Line
    Step 'pad: X again shows the matches' { Nav-Keys 'l' } 'overlay: pilot page'
    Nav-Keys 'backspace'; $null = Wait-New (Row $i) 15; Start-Sleep -Milliseconds 500
    Step 'pad: B leaves the list for the ONLINE menu' { Nav-Keys 'backspace' } 'overlay: closed'
    Result 'nothing crashed' ([bool](Nav-Game) -and -not (Select-String -LiteralPath $env:NAV_LOG -Pattern '\[ac4\] crash:' -Quiet))
    Copy-Item $env:NAV_LOG "$root\work\own_board.log"
    }
} finally { Nav-Stop; Nav-PadsStop }
if ($script:n -ne $Declared) { "this run gave $($script:n) results, but the script declares $Declared"; exit 1000 }
exit $script:fails
