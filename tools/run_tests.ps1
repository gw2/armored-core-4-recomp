# Armored Core 4: the one script that runs the tests. Pick the tests with switches (several at once are
# fine); with none, all of them run. It puts them in the test queue both games share (X360 decomp\tools\test_master.ps1), which plays
# up to four game copies at once, so two matches of two copies too; shows how far it is in a small status window (never made the active window),
# and ends with one table: each test's result and time. Results also go to work\run_tests\results.txt, and each
# test's own output to work\run_tests\<test>.txt. The exit code is the number of tests that failed.
#
#   powershell -File tools\run_tests.ps1 [switches]
#     -SelfTest   this script's own tests, no game (tests\run_tests_selftest.ps1)
#     -Documents  the documents against the port and the game, no game started: every setting, key and menu name in PLAYING.md is really there
#                 (tests\playing_test.py), and the version number is the same everywhere (tests\version_test.py)
#     -OwnPad     a copy hears its own virtual pad and no other (tools\own_pad_test.ps1)
#     -Menus      the menu suite with the pad (tools\menu_suite.ps1); its groups are shared by as many copies as there are free spots
#     -Online     two copies through ONLINE and the matchmaking server (tools\mp2.ps1 -Online -Server <name> -Ready), by the connect form, as every player gets it;
#                 once by CUSTOM MATCH and once by QUICK MATCH
#     -TestInput  a copy's own mouse and keyboard (--ac4_test_input): it ignores the real ones and takes its own (tests\test_input_check.ps1)
#     -Security   the sealed ONLINE match against others, in the real game through the server (tests\ac4_security_test.ps1):
#                 strangers flooding the host in its lobby, B's datagrams changed (damage) or sent again (replay) on the way
#     -Lan        two copies through SYSTEM LINK on the test LAN adapter (tools\mp2.ps1 -Lan -Ready -Fight; tools\test_lan.ps1 adds the adapter)
#     -SameSave   two identical pilots, over SYSTEM LINK and over ONLINE (tools\same_save_test.ps1)
#     -SkipIntro  the game starts at the title with ac4_skip_intro, and with the movie without it (tools\skip_intro_test.ps1)
#     -Startup    the first starts as a player's: the folder in Saved Games, a settings file to repair, the downloads, a dead network
#                 (tests\ac4_startup_test.ps1)
#     -Display    fullscreen (for some 15 s), F11 and F10, 16:9 movies and menus on an ultrawide setting, the menus' cache (tests\ac4_display_test.ps1)
#     -Fps        the frame rate log and FRAME RATE at 60 and 90, in the mission menu and in a mission (tests\ac4_fps_test.ps1)
#     -MatchList  CUSTOM MATCH's list with the pad, the mouse and its wheel, and the keyboard: rows, REFRESH, BACK, JOIN (tests\ac4_match_list_test.ps1)
#     -Controller a controller only the downloaded mapping list knows, in the menus (tests\ac4_controller_test.ps1; a gamepad in Windows)
#     -Board      the game's own LEADERBOARDS, which every player has: the wheel, the pointer, and a pilot's page by A, Enter or a click
#                 (tests\ac4_own_board_test.ps1 -Native)
#     -OwnBoard   the port's own leaderboard list (ac4_native_board = false): the rows with pad, wheel, mouse and keyboard, and a pilot's page
#                 (tests\ac4_own_board_test.ps1)
#     -DefaultServer  the server for everybody is on every ONLINE form and in LEADERBOARDS until the player names or picks another, which is
#                 kept (tests\ac4_default_server_test.ps1)
#     -TeamMatch  three copies, and four, in a TEAM MATCH 4, by SYSTEM LINK on the test LAN and ONLINE through the server; four in a TEAM MATCH 8 ONLINE
#                 (tests\ac4_team_match_test.ps1): all four window spots
#     -Ranked     RANKED MATCH through the server, 1 VS 1 and 4 PILOTS, to its leaderboard and the pilots' statistics; and 1 VS 1 between two
#                 players on one address, which is not rated (tests\ac4_ranked_test.ps1); four matches against the same opponent, which give fewer points (tests\ac4_ranked_points_test.ps1)
#     -Slots      players on controllers 2 to 4: SPLIT-SCREEN with 3 and 4 and with 2 and 1, each with their own save and settings, an ONLINE match of 4
#                 against 2, SYSTEM LINK matches of 4 against 2 and 3 against 1, and a name typed on the on-screen keyboard with 2
#                 (tests\ac4_slots_test.ps1)
#     -Regulation the host of an ONLINE match sets another regulation and both fight on it; and a pilot who has only the disc's regulation 1.00 is
#                 taken out of the lobby and told why, ONLINE and by SYSTEM LINK (tests\ac4_slots_test.ps1, -Kind regulation, regulation-old and -lan)
#     -Trade      ONLINE's TRADE through the server: two copies trade schematics, from the menu and from a match's lobby (tests\ac4_trade_test.ps1)
#     -Draw       a match that ends in a draw, reported by both copies and counted by the server (tests\ac4_draw_test.ps1)
#     -Rematch    two ONLINE matches one after the other in the same lobby, each counted by the server (tests\ac4_rematch_test.ps1)
#     -CleanBuild the port built from a clean folder by the README's steps, as a release, and played past the title menu (tests\ac4_clean_build_test.ps1).
#                 Only when asked for, not with -All: it builds everything, on all processors, which would slow the game tests beside it
#     -TestFolders  the game run once from each of the tests' four fixed folders, to a room ONLINE, so that Windows' firewall has asked about
#                 every one of them (tests\test_folders_test.ps1); only when asked for, not with -All
#     -Fuzz       damaged online data, from the inside: two copies of the test's own build (tools\fuzz_build.ps1, never the one for
#                 playing) through ONLINE and the matchmaking server, B damaging what it receives, 3 matches (tests\ac4_fuzz_test.ps1)
#     -Cheats     cheating in a match is seen: two copies of the test's own build through ONLINE and the matchmaking server, one of them
#                 cheating, a match for each cheat in one room (tests\ac4_cheat_test.ps1; -Cheat ap,speed: only these); and the judging alone, without the game (tools\test_watch.bat)
#     -Tunnel     ONLINE's protocol (tools\test_tunnel.bat)
#     -Https      the HTTPS client (tools\test_https.bat)
#     -Server     the matchmaking server's own tests (python -I server\test_server.py, test_relay.py, test_https_keeper.py)
#     -ServerGuide  server\README.md done as it says, an empty server of its own on this PC: without Docker (python -I server\test_guide.py), with
#                 Docker, and the game connecting to it (tests\ac4_server_guide_test.ps1). Never the running server
#     -BadData    damaged and impossible data sent to the running matchmaking server, <ServerName> (python -I server\test_bad_data.py). Only
#                 when asked for, not with -All: its pilots stay on that server's leaderboard until they are taken out of its database
#     -Hostile    what a hostile client can try on the running matchmaking server, <ServerName>: old TLS and plain HTTP, other pilots'
#                 matches, malformed requests, floods, mass sign-ups (python -I tests\https\hostile.py). It uses up this PC's sign-ups there
#                 for an hour, so it starts when nothing else is left in the queue, of either game, and nothing starts beside it
#     -All        every one of these but -BadData, -CleanBuild and -TestFolders
#     -Copies <1-4>  at most so many copies for the menu suite (4: as many as there are free spots)
#     -MenuOnly <regex>  of the menu suite, only the groups / cases whose name matches (the suite's -Only)
#     -MenuLast <regex>  the groups whose list line ("[name]") matches are taken last; with -Copies 1, after all the others in the same game copy
#     -MenuRead   the menu suite's reading pass instead of its cases (tests\menu_read.ps1): it checks nothing, it reads each
#                 screen's rows, pages and values from the game, for the map and the extremes' cases
#     -Full       the whole menu suite. Without it -Menus plays the short suite, unless this branch changes menu files vs main,
#                 no Full run has passed in 7 days, or the mouse / keyboard groups are asked for (tools\menu_scope.ps1 says
#                 exactly when); the output, the status window and results.txt say Short or Full and why
#     -Short      the short menu suite, whatever the automatic pick above says (not with -Full)
#     -Only <regex>   of the tests picked, only those whose name matches
#     -Mouse, -Keyboard   the menu suite's mouse tests / keyboard groups too (-WithMouse, -WithKeyboard; off unless asked for). They
#                 use each copy's own mouse and keyboard: the real ones are never moved or pressed.
#     -GameArgs '<options>'  options for every copy of the two-, three- and four-copy matches, as '--name=value --name=value'; a set for each copy with | between them (to compare graphics settings)
#     -ServerName <name>  the matchmaking server for the online tests (default acmp.duckdns.org, over HTTPS)
#     -ShowTotals each test's total, counted as a run counts it before it starts (tools\test_counts.ps1), and stop
#     -List       what would run, and how, and stop          -NoWindow   no status window (the console only)
#     -Demo       no test, no game: the status window with made-up progress for -DemoSeconds (20), to look at
#
# Every game copy these tests start listens to a private controller of its own (tools\pads.ps1, --ac4_test_pad; Windows has none), plays from copies of the
# saves, writes its own log and is muted. The online tests go through the matchmaking server only.
param([switch]$SelfTest, [switch]$Documents, [switch]$Rematch, [switch]$ServerGuide, [switch]$OwnPad, [switch]$TestInput, [switch]$Menus, [switch]$SkipIntro, [switch]$Startup, [switch]$DefaultServer, [switch]$Display, [switch]$Fps, [switch]$MatchList, [switch]$Controller, [switch]$Board, [switch]$OwnBoard, [switch]$TeamMatch, [switch]$Slots, [switch]$Regulation, [switch]$Ranked, [switch]$Trade, [switch]$Draw, [switch]$CleanBuild, [switch]$TestFolders, [switch]$Fuzz, [switch]$Cheats, [switch]$Online, [switch]$Lan, [switch]$SameSave, [switch]$Security, [switch]$Tunnel,
      [switch]$Https, [switch]$Server, [switch]$BadData, [switch]$Hostile, [switch]$All, [string]$Only = '', [string]$Cheat = '', [string]$MenuOnly = '', [string]$MenuLast = '', [switch]$MenuRead, [switch]$Full, [switch]$Short, [switch]$Mouse, [switch]$Keyboard,
      [ValidateRange(1, 4)][int]$Copies = 4, [string]$ServerName = 'acmp.duckdns.org', [string]$GameArgs = '', [switch]$List, [switch]$ShowTotals, [switch]$NoWindow, [switch]$Demo, [int]$DemoSeconds = 20)
$root = Split-Path $PSScriptRoot -Parent
$env:NAV_GAME_ARGS = $GameArgs   # (the queue hands NAV_ settings on to each test: tools\mp2.ps1, tests\ac4_team_match_test.ps1)
$dir = if ($env:RUN_TESTS_DIR) { $env:RUN_TESTS_DIR } else { "$root\work\run_tests" }   # (RUN_TESTS_DIR: the self-tests' runs, beside a real one)
New-Item -ItemType Directory -Force $dir | Out-Null

# -Demo: no test and no game: the status window, with made-up progress, for a person to look at (and the self-tests).
if ($Demo) {
    $dir = if ($env:RUN_TESTS_DIR) { $env:RUN_TESTS_DIR } else { "$root\work\run_tests_demo" }
    New-Item -ItemType Directory -Force $dir | Out-Null
    $st = "$dir\status.txt"; $mt = "$dir\menus.txt"
    @('param([switch]$List)', '"[pretend group 1]"', '1..30 | % { "    case $_" }', '"[pretend group 2]"', '1..30 | % { "    case $_" }') | Set-Content "$dir\suite.ps1"
    @{ Time = "$(Get-Date -Format o)"; Minutes = 1.2; Unknown = @(); Tests = @{ menus = 1.0 } } | ConvertTo-Json | Set-Content "$dir\left.txt"
    Set-Content $mt ''
    $show = { param($n, $state)
        $fmt = '{0,-16} {1,-8} {2,7}  {3}'
        $rows = @(($fmt -f 'selftest', 'PASS', '0.3 min', ''), ($fmt -f 'ownpad', 'FAIL', '0.6 min', '6 cases failed: CONTROL OPTIONS rows'),
                  ($fmt -f 'lan', 'SKIP', '', 'skipped: no LAN adapter'), ($fmt -f 'https', 'FAIL', '0.2 min', 'exit code 1 (0 of 24 checks failed) and a long note that goes on past the edge of the window'),
                  ($fmt -f 'menus', $state, '', ''), ($fmt -f 'tunnel', 'waiting', '', ''))
        @('Demo', "running menus ($([math]::Round($n / 60.0, 1)) min): demo", "passed 1   failed 2   of 6   elapsed 0:$('{0:00}' -f [math]::Min(59, $n + 18))", '') + $rows | Set-Content $st }
    & $show 0 'running'
    $title = if ($root -match 'fa_online') { 'For Answer tests' } else { 'Armored Core 4 tests' }
    $game = if ($root -match 'fa_online') { 'acfa' } else { 'ac4' }
    Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSScriptRoot\run_tests_status.ps1`"", '-StatusFile', "`"$st`"", '-Title', "`"$title`"", '-Suite', "`"$dir\suite.ps1`"", '-Game', $game | Out-Null
    for ($n = 1; $n -le $DemoSeconds; $n++) {
        Start-Sleep -Seconds 1
        Add-Content $mt $(if ($n % 15 -eq 7) { "    FAIL  case $n : pretend failure" } else { "    ok  case $n" })
        if ($n -eq 1) { Add-Content $mt '[pretend group 1]' }
        & $show $n 'running'
    }
    "demo over: the window stays up until it is closed"
    return
}
# --- the tests: name, switch, how it is run, and how its output says it passed ---
# Pass: a script block given the exit code and the output; it returns '' when the test passed, else why not.
$byExit = { param($code, $text) if ($code -eq 0) { '' } else { "exit code $code$(if ($text -match '(\d+) checks, (\d+) failed') { " ($($Matches[2]) of $($Matches[1]) checks failed)" })" } }
$bothInLobby = { param($code, $text)
    $why = @()
    if ($text -notmatch 'A: in the lobby') { $why += 'A did not reach the lobby' }
    if ($text -notmatch 'B: in the lobby') { $why += 'B did not reach the lobby' }
    if ($text -notmatch 'both ready') { $why += 'the match was not started' }
    if ($text -match '(?m)^NAMES BAD: (.*)$') { $why += $Matches[1].Trim() } elseif (@([regex]::Matches($text, '(?m)^NAMES OK')).Count -ne 2) { $why += 'the lobbies were not seen to name both pilots' }
    # (and played: both copies in it, to its result, with one winner)
    if ($text -match '(?m)^MATCH BAD: (.*)$') { $why += $Matches[1].Trim() } elseif ($text -notmatch '(?m)^MATCH OK') { $why += 'the match has no result' }
    $why -join '; ' }
$passLines = { param($code, $text) $f = @($text -split "`n" | Where-Object { $_ -match '^FAIL' }); if ($f.Count) { $f -join '; ' } elseif ($text -match '(?m)^PASS') { '' } else { 'no PASS line' } }
$menuArgs = @(); if ($Mouse) { $menuArgs += '-WithMouse' }; if ($Keyboard) { $menuArgs += '-WithKeyboard' }
$none = { param($what) { "no $what test in Armored Core 4 yet" }.GetNewClosure() }
$noLan = { if (-not (Get-NetIPAddress -IPAddress 10.250.0.2 -ErrorAction SilentlyContinue)) { 'the test LAN adapter is not there (tools\test_lan.ps1 adds it)' } }
$noLan4 = { if (@(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -match '^10\.250\.0\.[1-4]$' }).Count -lt 4) { 'the test LAN adapter has not the four addresses 10.250.0.1 to .4 (both games'' tools\test_lan.ps1 add them)' } }
$tests = @(
    # (Total: how many results the test gives, counted from the test itself before the run starts; Rule: how its results are read
    # as it runs. tools\test_counts.ps1)
    @{ Name = 'selftest'; Row = 'Core'; On = $SelfTest; File = 'tests\run_tests_selftest.ps1'; Args = @(); Pass = $byExit; Rule = 'lines'; Total = { Count-Of 'tests\run_tests_selftest.ps1' } }
    @{ Name = 'playing'; Row = 'Core'; On = $Documents; File = 'tests\playing_test.py'; Args = @(); Pass = $byExit; Rule = 'unittest'; Total = { Count-Of 'tests\playing_test.py' } }
    @{ Name = 'version'; Row = 'Core'; On = $Documents; File = 'tests\version_test.py'; Args = @(); Pass = $byExit; Rule = 'unittest'; Total = { Count-Of 'tests\version_test.py' } }
    @{ Name = 'ownpad'; Row = 'Core'; On = $OwnPad; File = 'tools\own_pad_test.ps1'; Args = @(); Pass = $byExit; Game = $true; Key = 'real-pads'; Rule = 'lines'; Total = { Count-Of 'tools\own_pad_test.ps1' } }
    @{ Name = 'testinput'; Row = 'Core'; On = $TestInput; File = 'tests\test_input_check.ps1'; Args = @(); Pass = $byExit; Game = $true; Rule = 'lines'; Total = { Count-Of 'tests\test_input_check.ps1' } }
    @{ Name = 'menus'; Row = 'Menus'; On = $Menus; File = 'tools\menu_suite.ps1'; Args = $menuArgs; Pass = $byExit; Game = $true; Rule = 'suite'
       Total = { $script:suiteList = @(& powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\menu_suite.ps1" -List @($script:suitePick) @(if ($Keyboard) { '-WithKeyboard' })); @($script:suiteList | Where-Object { $_ -match '^\s{4}\S' }).Count } }
    @{ Name = 'skipintro'; Row = 'Menus'; On = $SkipIntro; File = 'tools\skip_intro_test.ps1'; Args = @('-Part', 'on'); Pass = $byExit; Game = $true; Rule = 'lines'; Total = { Count-Of 'tools\skip_intro_test.ps1' @('-Part', 'on') } }
    @{ Name = 'skipintro-off'; Row = 'Menus'; On = $SkipIntro; File = 'tools\skip_intro_test.ps1'; Args = @('-Part', 'off'); Pass = $byExit; Game = $true; Rule = 'lines'; Total = { Count-Of 'tools\skip_intro_test.ps1' @('-Part', 'off') } }
    @{ Name = 'startup'; Row = 'Core'; On = $Startup; File = 'tests\ac4_startup_test.ps1'; Args = @(); Pass = $byExit; Game = $true; Rule = 'lines'; Total = { Count-Of 'tests\ac4_startup_test.ps1' } }
    @{ Name = 'display'; Row = 'Core'; On = $Display; File = 'tests\ac4_display_test.ps1'; Args = @(); Pass = $byExit; Game = $true; Rule = 'lines'; Total = { Count-Of 'tests\ac4_display_test.ps1' } }
    @{ Name = 'fps'; Row = 'Core'; On = $Fps; File = 'tests\ac4_fps_test.ps1'; Args = @(); Pass = $byExit; Game = $true; Rule = 'lines'; Total = { Count-Of 'tests\ac4_fps_test.ps1' } }
    @{ Name = 'online'; Row = 'Multiplayer'; On = $Online; File = 'tools\mp2.ps1'; Args = @('-Online', '-Server', $ServerName, '-Ready', '-Fight', '-Result'); Pass = $bothInLobby; Game = $true; Copies = 2; Rule = 'state'; Total = { 1 } }
    # (Last: alone: its three matches are all the server lists for one address, so another match's room beside it would be refused, or its own)
    @{ Name = 'match-list'; Row = 'Multiplayer'; On = $MatchList; Last = $true; File = 'tests\ac4_match_list_test.ps1'; Args = @('-Server', $ServerName); Pass = $byExit; Game = $true; Copies = 2; Rule = 'lines'; Total = { Count-Of 'tests\ac4_match_list_test.ps1' } }
    @{ Name = 'controller'; Row = 'Other'; On = $Controller; File = 'tests\ac4_controller_test.ps1'; Args = @(); Pass = $byExit; Game = $true; Rule = 'lines'; Total = { Count-Of 'tests\ac4_controller_test.ps1' } }
    @{ Name = 'board'; Row = 'Multiplayer'; On = $Board; File = 'tests\ac4_own_board_test.ps1'; Args = @('-Native', '-Server', $ServerName); Pass = $byExit; Game = $true; Rule = 'lines'; Total = { Count-Of 'tests\ac4_own_board_test.ps1' @('-Native') } }
    @{ Name = 'own-board'; Row = 'Multiplayer'; On = $OwnBoard; File = 'tests\ac4_own_board_test.ps1'; Args = @('-Server', $ServerName); Pass = $byExit; Game = $true; Rule = 'lines'; Total = { Count-Of 'tests\ac4_own_board_test.ps1' } }
    @{ Name = 'default-server'; Row = 'Multiplayer'; On = $DefaultServer; File = 'tests\ac4_default_server_test.ps1'; Args = @(); Pass = $byExit; Game = $true; Rule = 'lines'; Total = { Count-Of 'tests\ac4_default_server_test.ps1' } }
    @{ Name = 'team-3'; Row = 'Multiplayer'; On = $TeamMatch; File = 'tests\ac4_team_match_test.ps1'; Args = @('-Players', '3'); Pass = $byExit; Game = $true; Copies = 4; Rule = 'lines'; Total = { Count-Of 'tests\ac4_team_match_test.ps1' @('-Players', '3') }; Skip = $noLan4 }
    @{ Name = 'team-4'; Row = 'Multiplayer'; On = $TeamMatch; File = 'tests\ac4_team_match_test.ps1'; Args = @('-Players', '4'); Pass = $byExit; Game = $true; Copies = 4; Rule = 'lines'; Total = { Count-Of 'tests\ac4_team_match_test.ps1' @('-Players', '4') }; Skip = $noLan4 }
    @{ Name = 'online-3'; Row = 'Multiplayer'; On = $TeamMatch; File = 'tests\ac4_team_match_test.ps1'; Args = @('-Players', '3', '-Online', '-Server', $ServerName); Pass = $byExit; Game = $true; Copies = 4; Rule = 'lines'; Total = { Count-Of 'tests\ac4_team_match_test.ps1' @('-Players', '3', '-Online') } }
    @{ Name = 'online-4'; Row = 'Multiplayer'; On = $TeamMatch; File = 'tests\ac4_team_match_test.ps1'; Args = @('-Players', '4', '-Online', '-Server', $ServerName); Pass = $byExit; Game = $true; Copies = 4; Rule = 'lines'; Total = { Count-Of 'tests\ac4_team_match_test.ps1' @('-Players', '4', '-Online') } }
    @{ Name = 'online-4of8'; Row = 'Multiplayer'; On = $TeamMatch; File = 'tests\ac4_team_match_test.ps1'; Args = @('-Players', '4', '-Online', '-Rules', '8', '-Server', $ServerName); Pass = $byExit; Game = $true; Copies = 4; Rule = 'lines'; Total = { Count-Of 'tests\ac4_team_match_test.ps1' @('-Players', '4', '-Online') } }
    @{ Name = 'slots-3and4'; Row = 'Multiplayer'; On = $Slots; File = 'tests\ac4_slots_test.ps1'; Args = @('-Kind', 'split', '-First', '3', '-Second', '4'); Pass = $byExit; Game = $true; Rule = 'lines'; Total = { Count-Of 'tests\ac4_slots_test.ps1' @('-Kind', 'split') } }
    @{ Name = 'slots-2and1'; Row = 'Multiplayer'; On = $Slots; File = 'tests\ac4_slots_test.ps1'; Args = @('-Kind', 'split', '-First', '2', '-Second', '1'); Pass = $byExit; Game = $true; Rule = 'lines'; Total = { Count-Of 'tests\ac4_slots_test.ps1' @('-Kind', 'split') } }
    @{ Name = 'slots-online'; Row = 'Multiplayer'; On = $Slots; File = 'tests\ac4_slots_test.ps1'; Args = @('-Kind', 'online', '-Server', $ServerName); Pass = $byExit; Game = $true; Copies = 2; Rule = 'lines'; Total = { Count-Of 'tests\ac4_slots_test.ps1' @('-Kind', 'online') } }
    @{ Name = 'slots-name'; Row = 'Multiplayer'; On = $Slots; File = 'tests\ac4_slots_test.ps1'; Args = @('-Kind', 'name'); Pass = $byExit; Game = $true; Rule = 'lines'; Total = { Count-Of 'tests\ac4_slots_test.ps1' @('-Kind', 'name') } }
    @{ Name = 'regulation'; Row = 'Multiplayer'; On = $Regulation; File = 'tests\ac4_slots_test.ps1'; Args = @('-Kind', 'regulation', '-Server', $ServerName); Pass = $byExit; Game = $true; Copies = 2; Rule = 'lines'; Total = { Count-Of 'tests\ac4_slots_test.ps1' @('-Kind', 'regulation') } }
    @{ Name = 'regulation-old'; Row = 'Multiplayer'; On = $Regulation; File = 'tests\ac4_slots_test.ps1'; Args = @('-Kind', 'regulation-old', '-Server', $ServerName); Pass = $byExit; Game = $true; Copies = 2; Rule = 'lines'; Total = { Count-Of 'tests\ac4_slots_test.ps1' @('-Kind', 'regulation-old') } }
    @{ Name = 'regulation-lan'; Key = 'ac4-lan'; Row = 'Multiplayer'; On = $Regulation; File = 'tests\ac4_slots_test.ps1'; Args = @('-Kind', 'regulation-lan'); Pass = $byExit; Game = $true; Copies = 2; Rule = 'lines'; Total = { Count-Of 'tests\ac4_slots_test.ps1' @('-Kind', 'regulation-lan') }; Skip = $noLan }
    @{ Name = 'slots-lan'; Key = 'ac4-lan'; Row = 'Multiplayer'; On = $Slots; File = 'tests\ac4_slots_test.ps1'; Args = @('-Kind', 'lan', '-First', '4', '-Second', '2'); Pass = $byExit; Game = $true; Copies = 2; Rule = 'lines'; Total = { Count-Of 'tests\ac4_slots_test.ps1' @('-Kind', 'lan') }; Skip = $noLan }
    @{ Name = 'slots-lan-3'; Key = 'ac4-lan'; Row = 'Multiplayer'; On = $Slots; File = 'tests\ac4_slots_test.ps1'; Args = @('-Kind', 'lan', '-First', '3', '-Second', '1'); Pass = $byExit; Game = $true; Copies = 2; Rule = 'lines'; Total = { Count-Of 'tests\ac4_slots_test.ps1' @('-Kind', 'lan') }; Skip = $noLan }
    @{ Name = 'quick'; Row = 'Multiplayer'; On = $Online; File = 'tools\mp2.ps1'; Args = @('-Online', '-Quick', '-Server', $ServerName, '-Ready', '-Fight', '-Result'); Pass = $bothInLobby; Game = $true; Copies = 2; Rule = 'state'; Total = { 1 } }
    @{ Name = 'trade'; Row = 'Multiplayer'; On = $Trade; File = 'tests\ac4_trade_test.ps1'; Args = @('-Server', $ServerName); Pass = $byExit; Game = $true; Copies = 2; Rule = 'lines'; Total = { Count-Of 'tests\ac4_trade_test.ps1' } }
    @{ Name = 'rematch'; Row = 'Multiplayer'; On = $Rematch; File = 'tests\ac4_rematch_test.ps1'; Args = @('-Server', $ServerName); Pass = $byExit; Game = $true; Copies = 2; Rule = 'lines'; Total = { Count-Of 'tests\ac4_rematch_test.ps1' } }
    @{ Name = 'draw'; Key = 'ac4-heero'; Row = 'Multiplayer'; On = $Draw; File = 'tests\ac4_draw_test.ps1'; Args = @('-Server', $ServerName); Pass = $byExit; Game = $true; Copies = 2; Rule = 'lines'; Total = { Count-Of 'tests\ac4_draw_test.ps1' } }
    @{ Name = 'cleanbuild'; Row = 'Core'; On = $CleanBuild; Asked = $true; File = 'tests\ac4_clean_build_test.ps1'; Args = @(); Pass = $byExit; Game = $true; Rule = 'lines'; Total = { Count-Of 'tests\ac4_clean_build_test.ps1' } }
    @{ Name = 'ranked'; Key = 'ac4-ranked'; Row = 'Multiplayer'; On = $Ranked; File = 'tests\ac4_ranked_test.ps1'; Args = @('-Kind', 'duel', '-Server', $ServerName); Pass = $byExit; Game = $true; Copies = 2; Rule = 'lines'; Total = { Count-Of 'tests\ac4_ranked_test.ps1' @('-Kind', 'duel') } }
    @{ Name = 'ranked-address'; Key = 'ac4-ranked'; Row = 'Multiplayer'; On = $Ranked; File = 'tests\ac4_ranked_test.ps1'; Args = @('-Kind', 'address', '-Server', $ServerName); Pass = $byExit; Game = $true; Copies = 2; Rule = 'lines'; Total = { Count-Of 'tests\ac4_ranked_test.ps1' @('-Kind', 'address') } }
    @{ Name = 'ranked-points'; Key = 'ac4-ranked'; Row = 'Multiplayer'; On = $Ranked; File = 'tests\ac4_ranked_points_test.ps1'; Args = @('-Server', $ServerName); Pass = $byExit; Game = $true; Copies = 2; Rule = 'lines'; Total = { Count-Of 'tests\ac4_ranked_points_test.ps1' } }
    @{ Name = 'ranked-4'; Row = 'Multiplayer'; On = $Ranked; File = 'tests\ac4_ranked_test.ps1'; Args = @('-Kind', 'four', '-Server', $ServerName); Pass = $byExit; Game = $true; Copies = 4; Rule = 'lines'; Total = { Count-Of 'tests\ac4_ranked_test.ps1' @('-Kind', 'four') } }
    @{ Name = 'lan'; Key = 'ac4-lan'; Row = 'Multiplayer'; On = $Lan; File = 'tools\mp2.ps1'; Args = @('-Lan', '-Ready', '-Fight', '-Result', '-Again'); Pass = $bothInLobby; Game = $true; Copies = 2; Rule = 'state'; Total = { 1 }
       Skip = { if (-not (Get-NetIPAddress -IPAddress 10.250.0.2 -ErrorAction SilentlyContinue)) { 'the test LAN adapter is not there (tools\test_lan.ps1 adds it)' } } }
    @{ Name = 'security-strangers'; Row = 'Multiplayer'; On = $Security; File = 'tests\ac4_security_test.ps1'; Args = @('-Kind', 'strangers', '-Server', $ServerName); Pass = $byExit; Game = $true; Copies = 2; Rule = 'lines'; Total = { Count-Of 'tests\ac4_security_test.ps1' @('-Kind', 'strangers') } }
    @{ Name = 'security-damage'; Row = 'Multiplayer'; On = $Security; File = 'tests\ac4_security_test.ps1'; Args = @('-Kind', 'damage', '-Server', $ServerName); Pass = $byExit; Game = $true; Copies = 2; Rule = 'lines'; Total = { Count-Of 'tests\ac4_security_test.ps1' @('-Kind', 'damage') } }
    @{ Name = 'security-replay'; Row = 'Multiplayer'; On = $Security; File = 'tests\ac4_security_test.ps1'; Args = @('-Kind', 'replay', '-Server', $ServerName); Pass = $byExit; Game = $true; Copies = 2; Rule = 'lines'; Total = { Count-Of 'tests\ac4_security_test.ps1' @('-Kind', 'replay') } }
    @{ Name = 'security-relay'; Row = 'Multiplayer'; On = $Security; File = 'tests\ac4_security_test.ps1'; Args = @('-Kind', 'relay', '-Server', $ServerName); Pass = $byExit; Game = $true; Copies = 2; Rule = 'lines'; Total = { Count-Of 'tests\ac4_security_test.ps1' @('-Kind', 'relay') } }
    @{ Name = 'samesave-lan'; Key = 'ac4-lan'; Row = 'Multiplayer'; On = $SameSave; File = 'tools\same_save_test.ps1'; Args = @('-Lan'); Pass = $passLines; Game = $true; Copies = 2; Rule = 'state'; Total = { 1 }
       Skip = { if (-not (Get-NetIPAddress -IPAddress 10.250.0.2 -ErrorAction SilentlyContinue)) { 'the test LAN adapter is not there' } } }
    @{ Name = 'samesave-online'; Key = 'ac4-heero'; Row = 'Multiplayer'; On = $SameSave; File = 'tools\same_save_test.ps1'; Args = @('-Server', $ServerName); Pass = $passLines; Game = $true; Copies = 2; Rule = 'state'; Total = { 1 } }
    # (two copies of the test's own build, tools\fuzz_build.ps1, made or brought up to date first; B damages what it receives)
    @{ Name = 'test-folders'; Row = 'Multiplayer'; On = $TestFolders; Asked = $true; File = 'tests\test_folders_test.ps1'; Args = @('-Server', $ServerName); Pass = $byExit; Game = $true; Copies = 2; Rule = 'lines'; Total = { Count-Of 'tests\test_folders_test.ps1' } }
    @{ Name = 'fuzz'; Row = 'Network code'; On = $Fuzz; File = 'tests\ac4_fuzz_test.ps1'; Args = @('-Server', $ServerName); Pass = $byExit; Game = $true; Copies = 2; Rule = 'lines'; Total = { Count-Of 'tests\ac4_fuzz_test.ps1' } }
    @{ Name = 'cheats'; Row = 'Network code'; On = $Cheats; File = 'tests\ac4_cheat_test.ps1'; Args = @($(if ($Cheat) { '-Cheats', $Cheat }) + @('-Server', $ServerName)); Pass = $byExit; Game = $true; Copies = 2; Rule = 'lines'; Total = { Count-Of 'tests\ac4_cheat_test.ps1' $(if ($Cheat) { '-Cheats', $Cheat } else { @() }) } }
    @{ Name = 'watch'; Row = 'Network code'; On = $Cheats; File = 'tools\test_watch.bat'; Args = @(); Pass = $byExit; Rule = 'lines'; Total = { Count-Of 'tools\test_watch.bat' } }
    @{ Name = 'tunnel'; Row = 'Network code'; On = $Tunnel; File = 'tools\test_tunnel.bat'; Args = @(); Pass = $byExit; Rule = 'lines'; Total = { Count-Of 'tools\test_tunnel.bat' } }
    @{ Name = 'https'; Row = 'Network code'; On = $Https; File = 'tools\test_https.bat'; Args = @(); Pass = $byExit; Rule = 'unittest'; Total = { Count-Of 'tools\test_https.bat' } }
    @{ Name = 'server'; Row = 'Server'; On = $Server; File = 'server\test_server.py'; Args = @(); Key = 'server'; Pass = $byExit; Rule = 'unittest'; Total = { Count-Of 'server\test_server.py' } }
    @{ Name = 'server-relay'; Row = 'Server'; On = $Server; File = 'server\test_relay.py'; Args = @(); Key = 'server'; Pass = $byExit; Rule = 'unittest'; Total = { Count-Of 'server\test_relay.py' } }
    @{ Name = 'server-https'; Row = 'Server'; On = $Server; File = 'server\test_https_keeper.py'; Args = @(); Key = 'server'; Pass = $byExit; Rule = 'unittest'; Total = { Count-Of 'server\test_https_keeper.py' } }
    # (Key: the two with Docker use this PC's port 443)
    @{ Name = 'server-guide'; Row = 'Server'; On = $ServerGuide; File = 'server\test_guide.py'; Args = @(); Key = 'server'; Pass = $byExit; Rule = 'unittest'; Total = { Count-Of 'server\test_guide.py' } }
    @{ Name = 'server-docker'; Row = 'Server'; On = $ServerGuide; File = 'tests\ac4_server_guide_test.ps1'; Args = @('-Part', 'setup'); Key = 'server-docker'; Pass = $byExit; Rule = 'lines'; Total = { Count-Of 'tests\ac4_server_guide_test.ps1' @('-Part', 'setup') } }
    @{ Name = 'server-game'; Row = 'Server'; On = $ServerGuide; File = 'tests\ac4_server_guide_test.ps1'; Args = @('-Part', 'game'); Key = 'server-docker'; Pass = $byExit; Game = $true; Rule = 'lines'; Total = { Count-Of 'tests\ac4_server_guide_test.ps1' @('-Part', 'game') } }
    @{ Name = 'server-baddata'; Row = 'Server'; On = $BadData; Asked = $true; File = 'server\test_bad_data.py'; Args = @($ServerName); Key = 'server'; Pass = $byExit; Rule = 'unittest'; Total = { Count-Of 'server\test_bad_data.py' } }
    # (Last: after everything else in the queue, and alone: it uses up what the server gives this PC's address)
    @{ Name = 'server-hostile'; Row = 'Server'; On = $Hostile; Last = $true; File = 'tests\https\hostile.py'; Args = @($ServerName); Key = 'server'; Pass = $byExit; Rule = 'lines'; Total = { Count-Of 'tests\https\hostile.py' @('--count') } }
)
$picked = [bool]@($tests | Where-Object { $_.On }).Count   # (from the list itself: a test added to it later cannot be forgotten here, and then run them all)
$run = @($tests | Where-Object { ($_.On -or (-not $_.Asked -and ($All -or -not $picked))) -and (-not $Only -or $_.Name -match $Only) })
# --- the menu suite: Short or Full (tools\menu_scope.ps1) ---
# The menu code and the menu test files: a branch that changes any of them (vs main) plays the Full suite.
$menuPaths = @('ac4/src/*menu*', 'tests/menu_cases.ps1', 'tools/menu_*.ps1', 'tools/nav.ps1', 'tools/seq.ps1', 'tools/garage_goto.ps1')
$script:menuScope = $null; $script:fullRuns = "$dir\full_runs.txt"
$menusRun = @($run | Where-Object { $_.Name -eq 'menus' }) | Select-Object -First 1
if ($menusRun) {
    . "$PSScriptRoot\menu_scope.ps1"
    # (RUN_TESTS_CHANGED, RUN_TESTS_NOW: the self-tests' changed files, "a|b" or "-" for none, and time, "yyyy-MM-dd HH:mm:ss")
    $ch = if ($env:RUN_TESTS_CHANGED) { @{ Files = @(($env:RUN_TESTS_CHANGED -split '\|') | Where-Object { $_ -and $_ -ne '-' }); Error = '' } } else { Get-BranchChanges $root }
    $now = if ($env:RUN_TESTS_NOW) { [datetime]::ParseExact($env:RUN_TESTS_NOW, 'yyyy-MM-dd HH:mm:ss', [Globalization.CultureInfo]::InvariantCulture) } else { Get-Date }
    $script:menuScope = Get-MenuScope -FullAsked:$Full -OtherInputs (@(if ($Mouse) { 'mouse' }; if ($Keyboard) { 'keyboard' }) -join ' and ') -Changed $ch.Files -ChangeError $ch.Error -Patterns $menuPaths -Runs @(Read-FullRuns $script:fullRuns) -Now $now
    if ($Short) {   # (-Short: the short suite, asked for: it overrides the automatic pick)
        if ($Full) { throw 'give -Short or -Full, not both' }
        $script:menuScope = @{ Scope = 'Short'; Why = 'asked for with -Short' }
    }
    # (-MenuOnly / -MenuRead: the cases asked for, neither Short nor Full, and never recorded as a Full run)
    $script:suitePick = @()
    if ($MenuRead) { $script:suitePick += '-CasesFile', "$root\tests\menu_read.ps1" }
    if ($MenuOnly) { $script:suitePick += '-Only', $MenuOnly }
    if ($script:suitePick.Count) {
        $script:menuScope = @{ Scope = 'Picked'; Why = (@(if ($MenuRead) { 'the reading pass (-MenuRead)' }; if ($MenuOnly) { "the cases matching '$MenuOnly' (-MenuOnly)" }) -join ', ') }
        $menusRun.Args = @($menusRun.Args) + @($script:suitePick | ForEach-Object { if ($_ -match '[\s|]') { "`"$_`"" } else { $_ } })
    } elseif ($script:menuScope.Scope -eq 'Short') { $script:suitePick = @('-Short'); $menusRun.Args = @($menusRun.Args) + '-Short' }
}
function Command-Of($t) { if ($t.File -like '*.py') { "python -I $($t.File) $($t.Args -join ' ')".Trim() } elseif ($t.File -like '*.bat') { "cmd /c $($t.File) $($t.Args -join ' ')" } elseif ($t.File) { "powershell -File $($t.File) $($t.Args -join ' ')" } else { '(none)' } }
if ($List) { foreach ($t in $run) { '{0,-16} {1}' -f $t.Name, (Command-Of $t) }; if ($script:menuScope) { "menu suite: $($script:menuScope.Scope) ($($script:menuScope.Why))" }; return }
if (-not $run.Count) { 'no test picked'; exit 0 }
# (a self-test's run, RUN_TESTS_DIR, never opens a game: its game tests are stand-ins, RUN_TESTS_FAKE_GAME, in a queue of its own, or it is
# refused. 2026-12-19 a self-test's run opened four real copies, with no status window)
$pretend = [bool]$env:RUN_TESTS_FAKE_GAME
# (RUN_TESTS_SKIP, a self-test's run only: the tests whose names match it are listed as skipped and nothing of theirs runs; the self-tests
# check with it how a run shows a skipped test)
if ($env:RUN_TESTS_DIR -and $env:RUN_TESTS_SKIP) { foreach ($t in $run) { if ($t.Name -match "^(?:$env:RUN_TESTS_SKIP)$") { $t.Skip = { 'skipped for the self-test (RUN_TESTS_SKIP)' }; $t.Game = $false } } }
if ($env:RUN_TESTS_DIR -and -not $pretend -and -not $ShowTotals -and @($run | Where-Object { $_.Game }).Count) { 'refused: a self-test''s run (RUN_TESTS_DIR) with a game test in it, and no stand-in for the game (RUN_TESTS_FAKE_GAME)'; exit 1 }
if ($pretend -and -not $env:TEST_QUEUE_DIR) { $env:TEST_QUEUE_DIR = "$dir\queue" }

# --- every test's total, counted before the run starts (tools\test_counts.ps1) ---
# Each test says how many results it gives, without running: a PowerShell test with -Count, a .bat with "count", a Python test
# through tools\count_tests.py (its unittest cases) or, where it has none, with --count, the menu suite by its list. Written to totals.txt once, before the status window
# opens; nothing changes it during the run. A test that cannot be counted stops the run before anything is started.
. "$PSScriptRoot\test_counts.ps1"
. "$PSScriptRoot\keep_logs.ps1"
$queue = "$(Split-Path (Split-Path $root -Parent) -Parent)\tools\test_queue.ps1"
if (-not (Test-Path $queue)) { throw "the shared test queue is not there: $queue (the tests run through X360 decomp\tools\test_master.ps1, above both games repositories)" }
. $queue
function Count-Of([string]$file, [string[]]$more = @()) {
    $f = "$root\$file"
    $o = if ($file -like '*.ps1') { & powershell -NoProfile -ExecutionPolicy Bypass -File $f @more -Count }
         elseif ($file -like '*.bat') { & cmd /c "`"$f`" count" }
         elseif ($more.Count) { & python -I $f @more }
         else { & python -I "$root\tools\count_tests.py" $f }
    $n = @($o | Where-Object { "$_" -match '^\s*\d+\s*$' } | Select-Object -Last 1)
    if (-not $n.Count) { throw "the total of $file could not be counted (it said: $($o -join ' '))" }
    return [int]$n[0]
}
$script:totals = @{}
foreach ($t in $run) { $script:totals[$t.Name] = @{ Total = [int](& $t.Total); Rule = $t.Rule; Row = $t.Row } }   # (Row: the status window's row it is shown in: Core, Menus, Network code, Server, Multiplayer)
if ($ShowTotals) { foreach ($t in $run) { '{0,-16} {1}' -f $t.Name, $script:totals[$t.Name].Total }; return }
Write-Totals $dir $script:totals
"totals: $(($run | ForEach-Object { "$($_.Name) $($script:totals[$_.Name].Total)" }) -join ', ')"

# --- the status: a file the status window reads (tools\run_tests_status.ps1) ---
$status = "$dir\status.txt"
$clock = [Diagnostics.Stopwatch]::StartNew()
$rows = [ordered]@{}; foreach ($t in $run) { $rows[$t.Name] = @{ State = 'waiting'; Time = ''; Why = '' } }
if ($script:menuScope) { $rows['menus'].Why = "$($script:menuScope.Scope): $($script:menuScope.Why)"; "menu suite: $($script:menuScope.Scope) ($($script:menuScope.Why))" }
function Write-Status([string]$now, [string[]]$copies = @()) {   # ($copies: what each game copy is doing, "<spot><TAB><test><TAB><text>", copies.txt)
    try { Set-Content "$dir\copies.txt" $copies -Encoding UTF8 -ErrorAction Stop } catch { }
    $p = @($rows.Values | Where-Object State -eq 'PASS').Count; $f = @($rows.Values | Where-Object State -eq 'FAIL').Count
    $lines = @("Armored Core 4 tests", "$now", "passed $p   failed $f   of $($rows.Count)   elapsed $([math]::Floor($clock.Elapsed.TotalMinutes)):$('{0:00}' -f $clock.Elapsed.Seconds)", '')
    foreach ($k in $rows.Keys) { $lines += '{0,-16} {1,-8} {2,7}  {3}' -f $k, $rows[$k].State, $rows[$k].Time, $rows[$k].Why }
    for ($i = 0; $i -lt 10; $i++) { try { Set-Content "$status.new" $lines -Encoding UTF8 -ErrorAction Stop; Move-Item "$status.new" $status -Force -ErrorAction Stop; break } catch { Start-Sleep -Milliseconds 50 } }
}
Write-Status 'starting'
# (LEADERBOARDS is tested on a ranking longer than its screen: ten pilots are put on it, once)
if (-not $env:RUN_TESTS_DIR -and @($run | Where-Object { $_.Name -in 'menus', 'board', 'own-board' }).Count) {
    $said = @(& python -I "$root\tests\https\board_pilots.py" $ServerName 2>&1); "pilots for LEADERBOARDS: $($said[-1])"
    if ($LASTEXITCODE) { throw "the pilots for the tests of LEADERBOARDS could not be put on ${ServerName}: $($said -join ' ')" }
}
# (one window per status file: a window an earlier run left open, still counting down or following a stopped run, is closed first)
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match 'run_tests_status\.ps1' -and $_.CommandLine.Contains("-StatusFile `"$status`"") } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
if (-not $NoWindow) { Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSScriptRoot\run_tests_status.ps1`"", '-StatusFile', "`"$status`"", '-Title', "`"Armored Core 4 tests`"", '-Suite', "`"$PSScriptRoot\menu_suite.ps1`"", '-SuiteArgs', "`"$(if ($script:menuScope) { $script:suitePick -join "`t" })`"", '-Row', '0', '-Game', 'ac4', '-RunPid', "$PID" | Out-Null }
# (a window the person clicks comes to the front also when a test window covers it: tools\raise_clicked.ps1)
if (@($run | Where-Object { $_.Game }).Count -and -not $pretend) { Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSScriptRoot\raise_clicked.ps1`"", '-RunPid', "$PID" | Out-Null }

$script:retries = 0; $script:slow = 0
# --- the run: every test goes into the shared queue (X360 decomp\tools\test_queue.ps1), which For Answer's and Armored Core 4's runs share ---
# The test master (X360 decomp\tools\test_master.ps1, started when none is up) gives each test its window spots, as many at once as fit on
# four, starts it, keeps track of its game copies and their controllers, and closes all it leaves behind. Matches, with two copies side by
# side, go first, up to two at a time for each game; the one-copy tests and the menu suite's groups fill the other spots; the tests with no game
# run beside them. The results are read here, as each test ends.
# (Copies = 2: a match. Key: two tests with the same one never run at the same time: they use the same two addresses of the test LAN (ac4-lan), the
# server's queue for ranked matches (ac4-ranked), the two Heero pilots (ac4-heero), the server's own tests,
# or real controllers, of which Windows has four)
if ($menusRun) { Remove-Item "$root\work\suite_failures.txt", "$dir\menus.txt" -ErrorAction SilentlyContinue }
$queued = [ordered]@{}; $outs = @{}; $script:kept = @(); $script:since = @{}
foreach ($t in @($run | Sort-Object { if ($_.Copies -ge 2) { 0 } else { 1 } }, { [array]::IndexOf($run, $_) })) {
    $name = $t.Name
    if ($t.Skip) { $why = & $t.Skip; if ($why) { $rows[$name].State = 'SKIP'; $rows[$name].Why = $why; Write-Status "skipped $name"; "SKIP  $name : $why"; continue } }
    $log = "$dir\$name.txt"; Remove-Item $log, "$log.err" -ErrorAction SilentlyContinue; $outs[$name] = $log
    $file = "$root\$($t.File)"; $cwd = $root
    if ($t.File -like '*.py') { $exe = 'python'; $line = Join-Args (@('-I', $file) + $t.Args); $cwd = $root }
    elseif ($t.File -like '*.bat') { $exe = 'cmd'; $line = Join-Args (@('/c', $file) + $t.Args) }
    else { $exe = 'powershell'; $line = Join-Args (@('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $file) + $t.Args) }
    if ($pretend -and $t.Game) {
        $exe = 'powershell'; $line = Join-Args @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "$(Split-Path (Split-Path $queue -Parent) -Parent)\tests\pretend_test.ps1", '-Name', $name, '-Results', $script:totals[$name].Total)
        if ($name -eq 'menus') { Set-Content "$dir\suite_list.txt" $script:suiteList; $line += ' ' + (Join-Args @('-List', "$dir\suite_list.txt")) }
    }
    $need = if (-not $t.Game) { 0 } elseif ($t.Copies -gt 2) { 4 } elseif ($t.Copies -eq 2) { 2 } else { 1 }
    # (two matches of this game run together, the second on the other row, with folders, saves, logs, addresses and pilots of its own: tools\pair.ps1. The same
    # test never twice, as from two branches. "~ac4-match": not beside a match that needs "ac4-match" for itself: the test of the four fixed folders, which
    # uses all of them, and any match of a branch from before 2026-12-27)
    $key = if ($name -eq 'test-folders') { 'ac4-match' } elseif ($need -ge 2) { @('~ac4-match', "ac4-test-$name"; if ($t.Key) { $t.Key }) -join ',' } elseif ($t.Key) { $t.Key } elseif ($need -eq 0) { "ac4-code" } else { '' }
    $order = @(); if ($name -eq 'menus') { $order = @(Get-GroupOrder @($script:suiteList | Where-Object { $_ -match '^\[(.+?)\]' } | ForEach-Object { [void]($_ -match '^\[(.+?)\]'); $Matches[1] }) (Get-GroupTimesFile ac4 $script:menuScope.Scope)) }
    if ($order.Count -and $MenuLast) { $gn = @($script:suiteList | Where-Object { $_ -match '^\[' }); $order = @($order | Where-Object { $gn[$_] -notmatch $MenuLast }) + @($order | Where-Object { $gn[$_] -match $MenuLast }) }
    # (each test its own pads and, but for the menu suite's copies, w1 to w4 by their spot, a copy name of its own: no test finds or closes another's game)
    $tag = $name -replace '\W', ''
    $mine = if ($order.Count) { @{ NAV_PADS_DIR = "$root\work\pads_w{n}"; NAV_COPY = 'w{n}'; NAV_LOG = "$env:USERPROFILE\ac4_suite_run_w{n}.log" } } else { @{ NAV_PADS_DIR = "$root\work\pads_$tag"; NAV_COPY = $tag } }
    # (and its own folder for its copies' logs, which is kept when it fails: tools\keep_logs.ps1. What is in it now is of a run that was stopped)
    $mine.RUN_TESTS_LOGS = "$dir\logs\$name"; Remove-Item -LiteralPath $mine.RUN_TESTS_LOGS -Recurse -Force -ErrorAction SilentlyContinue
    $queued[$name] = Submit-Job -Game ac4 -Name $name -Need $need -Exe $exe -CommandLine $line -Cwd $cwd -Out $log -Env $mine -Key $key -Groups $order -Cap $Copies -Last:([bool]$t.Last) -GroupNames @(if ($order.Count) { $script:suiteList | Where-Object { $_ -match '^\[(.+?)\]' } | ForEach-Object { [void]($_ -match '^\[(.+?)\]'); $Matches[1] } }) -TimesOf $(if ($order.Count) { $script:menuScope.Scope } else { '' })
}
$onStart = { param($name) $script:since[$name] = Get-Date; $rows[$name].State = 'running'; Write-Host "...   $name  ($(Command-Of ($run | Where-Object { $_.Name -eq $name })))" }
$onTick = { param($now, $lines)
    if (-not $now.Count) { Write-Status 'waiting for a free spot' $lines; return }
    $main = if ($now -contains 'menus') { 'menus' } else { $now[0] }
    Write-Status "running $($now -join ',') ($([math]::Round(((Get-Date) - $script:since[$main]).TotalMinutes, 1)) min): $(if ($main -ne 'menus') { @(Read-Shared $outs[$main]) | Select-Object -Last 1 })" $lines }
$onDone = { param($name, $code, $minutes, $stopped)
    $t = $run | Where-Object { $_.Name -eq $name }; $log = "$dir\$name.txt"
    $text = (@(Get-Content $log -ErrorAction SilentlyContinue) + @(Get-Content "$log.err" -ErrorAction SilentlyContinue)) -join "`n"
    $why = (@($stopped; & $t.Pass $code $text) | Where-Object { $_ }) -join '; '
    # (its results must come to exactly the total counted before the run: one more or fewer is a failure of its own, so a total that is
    # wrong, or a test that stopped part way, never passes unseen)
    $c = Get-Counts $dir $name $script:totals[$name].Rule $(if ($why) { 'FAIL' } else { 'PASS' })
    if ($c.Done -ne $script:totals[$name].Total) { $why = ("$why; $($c.Done) results, $($script:totals[$name].Total) counted before the run").TrimStart('; ') }
    $rows[$name].State = if ($why) { 'FAIL' } else { 'PASS' }
    # (what the test got past without failing: presses sent again, groups played again, late answers and stalls, each a line of its own in the test's output)
    $rt = [regex]::Matches($text, '(?m)^\s*RETRY\s').Count; $sl = [regex]::Matches($text, '(?m)^\s*SLOW\s').Count
    $script:retries += $rt; $script:slow += $sl; $rows[$name].Notes = "$rt retries, $sl slow"
    if ($rt + $sl) { $why = "$rt retries, $sl slow answers. $why".Trim() }
    $gl = [regex]::Matches($text, 'game launches in this run: (\d+)'); if ($gl.Count) { $why = ("game launches: $(($gl | ForEach-Object { [int]$_.Groups[1].Value } | Measure-Object -Sum).Sum). " + $why).Trim() }   # (the menu suite's copies, added up)
    $rows[$name].Why = $why
    $rows[$name].Time = "$([math]::Round($minutes, 1)) min"
    if ($name -eq 'menus' -and $script:menuScope) {   # (which suite, and why; a Full run is recorded with its result for the 7-day rule)
        $rows[$name].Why = ("$($script:menuScope.Scope) suite ($($script:menuScope.Why)). " + $rows[$name].Why).Trim()
        if ($script:menuScope.Scope -eq 'Full') { Add-FullRun $script:fullRuns $rows[$name].State "$(& git -C $root rev-parse --short HEAD 2>$null)" $script:menuScope.Why }
        Save-GroupTimes $log (Get-GroupTimesFile ac4 $script:menuScope.Scope)
    }
    try { $k = Close-Logs $dir $name "$dir\logs\$name" $log $rows[$name].State $rows[$name].Why; if ($k) { $script:kept += $k } } catch { $script:kept += "NOT KEPT, ${name}: $_" }
    Write-Status "finished $name"
    # (each test's time, for the time left in the next runs of every branch; the menu suite's is its groups', above)
    if ($name -ne 'menus' -and $null -ne $code) { try { Save-TestTime ac4 $name $minutes ($rows[$name].State -eq 'PASS') } catch { } }
    Write-Host ('{0,-5} {1} ({2}){3}' -f $rows[$name].State, $name, $rows[$name].Time, $(if ($why) { " : $why" }))
}
if ($queued.Count) { Start-Master; Wait-Jobs $queued "$dir\menus.txt" $onStart $onDone $onTick $outs }
$table = @('', 'test             result     time  why', '---------------- -------- -------  ---')
foreach ($k in $rows.Keys) { $table += '{0,-16} {1,-8} {2,7}  {3}' -f $k, $rows[$k].State, $rows[$k].Time, $rows[$k].Why }
$failed = @($rows.Values | Where-Object State -eq 'FAIL').Count
if ($script:menuScope) { $table += '', "menu suite: $($script:menuScope.Scope) ($($script:menuScope.Why))" }
$noted = @(foreach ($t in $run) { $f = "$dir\$($t.Name).txt"; if ($rows[$t.Name].Notes -and $rows[$t.Name].Notes -ne '0 retries, 0 slow') { "$($t.Name):"; Get-Content $f -ErrorAction SilentlyContinue | Where-Object { $_ -match '^\s*(RETRY|SLOW)\s' } } })
$table += '', "retries: $script:retries, slow answers: $script:slow$(if ($noted.Count) { ' (each one in notes.txt)' })"
Set-Content "$dir\notes.txt" $noted
if ($script:kept.Count) { $table += '', 'logs of the failed tests, kept:'; $table += @($script:kept | ForEach-Object { "  $_" }) }
$table += '', "$(@($rows.Values | Where-Object State -eq 'PASS').Count) passed, $failed failed, $(@($rows.Values | Where-Object State -eq 'SKIP').Count) skipped, $([math]::Round($clock.Elapsed.TotalMinutes, 1)) min$(if ($run | Where-Object { $_.Name -match 'online' }) { "; online tests against $ServerName" })"
$table
$table | Set-Content "$dir\results.txt"
Write-Status 'done'
exit $failed

