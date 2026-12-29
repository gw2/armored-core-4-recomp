# Help wanted: testing

The port has been built and tested on one PC, mostly by test tools that drive
the game with a virtual pad. The things below have not been tried by a person,
or not on a second PC. If you can try any of them, please tell us how it went,
whether it worked or not.

How to play and set things up: [PLAYING.md](PLAYING.md). What is done and what
is left: [ROADMAP.md](ROADMAP.md).

## How to report

Open an issue: <https://github.com/gw2/armored-core-4-recomp/issues/new>.
Please include:

- what you tried and what happened (a screenshot helps)
- the version (the `VERSION` file) or the commit you built from
- your Windows version, graphics card and controller
- the log of that run, from `%USERPROFILE%\Saved Games\Armored Core 4\logs`

A report that something works is just as useful as a bug report.

For ONLINE, say who hosted, which server, and whether a router, a VPN or only a switch was in between.
`ac4_log_net = true` in `ac4.toml` makes the log say the most.

The log of an ONLINE match has the other player's IP address in it: look for `[tunnel]` and `online:` and
blank the addresses before you post it. Never post `online_key.txt`: it is your identity on the matchmaking
server. Do not attach files of the game.

## Most wanted

- **ONLINE between two PCs over the internet**, through a matchmaking server (the only way ONLINE connects). Nobody forwards a
  port: please say what kind of internet connection each player has (home router, mobile, company), and what the log's
  `[tunnel]` lines say ("reached directly" or only "through the server"). So far it has only run between copies on one PC. To run a server of your own, see [server/README.md](server/README.md).
- **Running a server of your own**, with each of the three kinds of certificate ([server/README.md](server/README.md)), on other
  machines and networks than the one it was tried on.
- **SYSTEM LINK between two PCs on the same local network.** Finding the
  match, the lobby and a full match.
- **More than four players in one room.** Matches of three and four have been
  fought to their end, as copies on one PC, which has room for four.
- Everybody in an ONLINE match needs the same version, 0.5.42 or later: earlier
  ones do not find it.

## Also wanted

- **The campaign.** Missions past the first ones, through to the ending.
  Anything that stops you finishing a mission.
- **Videos.** Briefings, chapter movies, the ending and videos shown inside a
  menu window: do they play, with sound, in the right shape?
- **Controllers other than Xbox pads.** PS4 (DualShock 4), PS5 (DualSense),
  Switch Pro and others. They should work through SDL but have not been tried.
- **Displays and graphics cards.** FULLSCREEN, WINDOWED, resolution and render
  scale changes from VIDEO OPTIONS, ultrawide and high refresh displays, and
  AMD or Intel graphics (only an NVIDIA card has been used).
- **Keyboard and mouse in missions.** The key layout and MOUSE LOOK.
- **SPLIT-SCREEN.** A whole match with two pads, each player's own AC and
  saves.
- **The Release build.** Built from a clean folder it loads a save, opens
  SYSTEM and starts a mission here. Longer play, and a second PC, are open.

## Not worth reporting

- Pilots without a name in their data are "Unknown" in the lobby.
- `Resolve region is empty` in the log.

## The tests there are

**All of them, or a few: `tools\run_tests.ps1`** (the same switches as For Answer's). Switches pick the tests (`-SelfTest -Documents -OwnPad -Menus -SkipIntro -Online -Lan -SameSave -Fuzz -Cheats -Startup -DefaultServer -Display -Fps -MatchList -Controller -Board -OwnBoard -TeamMatch -Slots -Regulation -Draw -Trade -Rematch -Tunnel -Https -Server -ServerGuide -Hostile`, `-All`, `-CleanBuild` (only when asked for: it builds the port from a clean folder, as a release, and plays it), `-Only <name>`); with none, all run. `-Hostile` plays a hostile client against the matchmaking server; it uses up this PC's sign-ups there for an hour, so it waits until nothing else is left in the queue, of either game. The menu suite's mouse tests run only with `-Mouse`, its keyboard groups (INPUT DEVICE, the menus, KEYBOARD CONFIGURATION with every key changed and kept, typing on the ONLINE forms, every standard key in a mission) only with `-Keyboard`; both use the copy's own mouse and keyboard, never the real ones. A small status window (on the main screen, never made the active window) shows the test running, the results so far and the time; at the end there is one table with each test's result and time (also in `work\run_tests\results.txt`). A failed test's logs are kept: `work\run_tests\failed\<date>_<time>_<test>` has the log of every game copy it started, its output and why it failed. No later run deletes such a folder (a Full menu suite's can be large: delete old ones by hand); a passed test's logs are not kept (`tools\keep_logs.ps1`, the same in both games). `-List` shows what would run. Every game copy the tests start listens to a virtual pad of its own; the online test goes through the matchmaking server (`-ServerName`, default acmp.duckdns.org) only. Its own checks, without a game: `tests\run_tests_selftest.ps1`.

Every test runs the game from a fixed folder, `work\test_games\ac4\1` to `4` beside the repositories, to which it copies its own branch's build first (`tools\test_build.ps1`). Windows' firewall asks about a program once for each place it lies in, so it asks once for each of these folders and not again for a new build. A folder in use by another branch's test is never written over; the test waits for it.

**Two matches at the same time.** The test queue plays up to four game copies at once, so also two matches of two copies: the first on this game's own row of windows, from folders 1 and 2, the second on the other row, from folders 3 and 4. Each has logs, saves, addresses, a port for the changed datagrams and pilots on the server of its own (`tools\pair.ps1`; the queue tells a test which it is, `TEST_PAIR`): the first as ever (`ac4\run.log`, `ac4_prof_b\b.log`, 127.0.0.1 and .2, PilotA and PilotB, Team1 and Team2), the second `ac4\run_2.log`, `ac4_prof_b_2\b.log`, 127.0.0.8 and .9, PilotC and PilotD, Team3 and Team4. Only one at a time makes its room ONLINE and has its players come in, and the player who comes in looks for the test's own match on the list. Never together, because they need the same thing: two on the test LAN, two RANKED MATCHes, two with the Heero pilots (same save, draw), and the same test twice. A match ONLINE hosts on port 5031 or 5032 (`--ac4_online_port`), never the usual 5003: a match by SYSTEM LINK must have that one, and the game stops when another program on the PC has it.

**The time left** in the status window comes from how long each test took when it last passed: `work\test_queue\times\ac4.txt` beside the repositories, one list for every branch (the menu suite's groups in `ac4_menus-Short.txt`, `-Full`, `-Picked`). The queue plays its waiting tests forward with these times, both games' tests together. "At least" means that some tests have no time yet.

**The menu suite: Short or Full.** `-Menus` plays the short suite: the cases marked `Short` in the cases file, the ends of every screen and one of each kind of control (each screen the pad reaches opens and closes; a page change with RB / LB; a question and its CANCEL (TUTORIAL, TEST, auto-tuning); the schematics' Y view; the save, load and delete lists). `-Full` plays every case. `run_tests` picks Full by itself, and says why in its output, the status window and `results.txt`, when this branch changes menu files compared with main (committed, not committed or new: `ac4/src/*menu*`, `tests/menu_cases.ps1`, `tools/menu_*.ps1`, `tools/nav.ps1`, `tools/seq.ps1`, `tools/garage_goto.ps1`), when no Full run has passed in the last 7 days (each Full run's date, result and commit go to `work\run_tests\full_runs.txt`), when the mouse or keyboard groups are asked for (they have no short set), or when it cannot compare with main. To run only some menu cases: `-MenuOnly <regex>` (the groups or cases whose name matches; neither Short nor Full, never recorded as a Full run). `-MenuRead` plays the reading pass instead of the cases (`tests\menu_read.ps1`): it checks nothing; on each screen it presses each direction only until the game's log stops changing or comes back round, and prints what it read (rows, pages, values). The edge cases are written from it: on SYSTEM, CONTROL OPTIONS, GAME OPTIONS, VIDEO OPTIONS and REGULATIONS the row each opens on, up from the first row round to the last and down from the last round to the first; on the assembly screen LB on the first page and RB on the last (both stay; 6 pages). CONTROL OPTIONS (KEY TYPE, the AUTO rows, INPUT DEVICE, MOUSE SPEED) and REGULATIONS at their lowest and highest values and one step past each: the game logs a value row's change as `[ac4] state: value <row> <text>` (its label; MOUSE SPEED its step). The bars (VIBRATION, BRIGHTNESS, MUSIC, SOUND EFFECTS, VOICE) say their value too, BRIGHTNESS as its marker's place. Every game copy the tests start plays from a folder of its own (`%USERPROFILE%\ac4_test_a`, `--user_data_root`), made anew at each launch from a seed taken once from the player's saves (never the player's settings, online files or logs), with the test's own fixed settings. The player's paths by pad: a real save into slot 2, its delete, and a load of slot 1, checked in that folder. Also an option kept after a planned restart (AUTO-BOOST), a mission started (accepted from the mission list, the mission on, START pausing it), and a part changed and applied (its change is not yet checked: the game does not say which part a row holds). The menus' highlight is read from the game's log (`state: menu focus`), never from the screen. Every game run goes through `run_tests.ps1` with its status window; a suite is never called on its own. The rules are in `tools\menu_scope.ps1` (the same in both games); their own checks, without a game: `tests\menu_scope_selftest.ps1`. Short: 34 cases in 27 groups; Full: 672 cases in 37 groups (40 of them run without `-Mouse`). Not in the short suite yet, because no pad case exists for them: the first and last rows and the wrap-around by pad, a value at its lowest and highest, the first and last page, and saving, loading or deleting for real, a part changed and applied, an option changed and kept.

Known gap of the menu suite on the pad (2026-12-15): the D-pad steps do not reach the KEY CONFIGURATION and KEYBOARD KEYS rows of CONTROL OPTIONS yet (6 failures in the run of that day).

| What | How | Needs |
|---|---|---|
| The server itself, on the same PC (directly, without HTTPS) | `python -I server/test_server.py`, `server/test_relay.py`, `server/test_https_keeper.py` | Python, openssl |
| Ranked matches (`-Ranked`) and the pilots for LEADERBOARDS on one PC | first, once on that server: `ac4_admin.py test-pilot <name> on` for Team1 to Team4, Rival1 to Rival4 and Board1 to Board10 (server/README.md); without it the server does not rate matches from one address. House1 and House2 must not be marked: `ranked-address` checks that their match is not rated | the server's own machine |
| The three kinds of certificate, on the same PC | `python -I server/test_https_live.py <folder>` | [Caddy](https://caddyserver.com/) and [Pebble](https://github.com/letsencrypt/pebble) in that folder |
| The game's HTTPS | `tools\test_https.bat` | Visual Studio with Clang, Python, openssl |
| A running server against a hostile client | `tools\run_tests.ps1 -Hostile` (`python -I tests/https/hostile.py <address>`) | the server; its pilots HostileMany stay in the database until they are taken out (it prints their ids; no ranking shows them) |
| ONLINE's protocol | `tools\test_tunnel.bat` | Visual Studio with Clang |
| The menus | `tools\menu_suite.ps1` | the game, and nobody at the mouse |
| The first starts of a new player: folder, downloads, settings repair | `tools\run_tests.ps1 -Startup` | the game, the internet |
| Fullscreen and the ultrawide shape chosen in VIDEO OPTIONS, F10 / F11, 16:9 movies and menus | `tools\run_tests.ps1 -Display` (some 1.5 minutes of fullscreen) | the game |
| FRAME RATE 60 and 90 as the game measures it itself, in the menu and in a mission (`--ac4_log_fps`) | `tools\run_tests.ps1 -Fps` | the game |
| CUSTOM MATCH's list, a draw, the game's own LEADERBOARDS with the pilot's page, our own list | `tools\run_tests.ps1 -MatchList -Draw -Board -OwnBoard` | the game, the matchmaking server |
| The server for everybody on every ONLINE form and in LEADERBOARDS; another one typed or chosen is kept | `tools\run_tests.ps1 -DefaultServer` | the game, the matchmaking server |
| [PLAYING.md](PLAYING.md) against the game: every setting, key, menu name and file in it; and the version number, the same everywhere | `tools\run_tests.ps1 -Documents` | Python, the game's files (it is not started) |
| Two ONLINE matches one after the other in the same lobby, each counted by the server | `tools\run_tests.ps1 -Rematch` | the game, the matchmaking server |
| [server/README.md](server/README.md) done as it says: an empty server of its own on this PC, without Docker, with it, and the game connecting | `tools\run_tests.ps1 -ServerGuide` (`-Only server-guide`: without Docker and the game) | [Caddy](https://caddyserver.com/) in `https_tools\bin` beside the repositories, openssl, Docker Desktop (started and stopped by itself), port 443 free, the game |
| TRADE over ONLINE between two pilots: a schematic each way, from the ONLINE menu and in a match's lobby | `tools\run_tests.ps1 -Trade` | the game, the matchmaking server |
| A controller only the downloaded mapping list knows | `tools\run_tests.ps1 -Controller` | the game, ViGEmBus (a gamepad in Windows for about a minute) |
| Three and four players: TEAM MATCH 4 by SYSTEM LINK and ONLINE, four in a TEAM MATCH 8 ONLINE | `tools\run_tests.ps1 -TeamMatch` | the game, the test LAN with 10.250.0.1 to .4, the matchmaking server |
| Players on controllers 2 to 4: SPLIT-SCREEN on 3 and 4 and on 2 and 1, each with their own save and control settings; an ONLINE match of 4 against 2; SYSTEM LINK matches of 4 against 2 and 3 against 1; an AC's name typed on the on-screen keyboard with controller 2 | `tools\run_tests.ps1 -Slots` | the game, the matchmaking server |
| Both pilots fight on the regulation the host sets, and one with only regulation 1.00 is taken out of the lobby and told why, ONLINE and by SYSTEM LINK | `tools\run_tests.ps1 -Regulation` | the game, the matchmaking server |
| The port built from nothing but the repository, the game and the SDK | `tools\run_tests.ps1 -CleanBuild` | Visual Studio, the SDK; all processors for some minutes |
| Starting at the title screen (`ac4_skip_intro`) | `tools\skip_intro_test.ps1` | the game (its controller is a private one, not in Windows) |
| Two copies on one PC | `tools\mp2.ps1 -Online -Server <name> -Ready` | the game (its controllers are private ones, not in Windows; the mouse stays yours) |
| Damaged data in the game itself | `tools\run_tests.ps1 -Fuzz`: 3 matches through the server, one copy damages what it receives | the same, Visual Studio and the SDK (it makes its own build) |
| Cheating is seen: each cheat in a match through the server, one copy cheating; and the judging alone, without the game | `tools\run_tests.ps1 -Cheats` (`-Only watch`: without the game, `-Only cheats -Cheat speed`: one cheat) | the same, Visual Studio and the SDK (it makes its own build) |
| Damaged data between them | `tests/tunnel/fuzz_proxy.py`, with `-JoinPort` above | the same, and Python |
| SYSTEM LINK as two PCs on one LAN (the game's own broadcast, no peer list) | `tools\test_lan.ps1` once (adds Windows' test network adapter; asks for administrator rights), then `tools\mp2.ps1 -Lan -Ready -Fight` | the same |
| Two identical pilots (both copies on the same save): lobby, match, results, and ONLINE's leaderboard | `tools\same_save_test.ps1 -Lan` and `tools\same_save_test.ps1 -Server acmp.duckdns.org` | the same |
