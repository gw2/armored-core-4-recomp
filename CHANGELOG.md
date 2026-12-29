# Changelog

## About the test claims in this file (checked 2026-12-14)

The claims below were compared with what is kept on the PC the port is made on: test logs, the test servers' databases, screenshots and
scripts. Wrong or unproven ones were corrected in place; those lines say "Correction".

- Never tested, in any version: two separate PCs, play over the internet, and this project's server over HTTPS.
- "Local server" means a copy of the server on the same PC (127.0.0.1), over plain HTTP.
- Three or more players have never been tried in this game.
- The menu suite: the latest full run passed 669 of 669, on 0.5.33 before its last fix. It has not been run whole on any later version.
- Not confirmed: the "Watched" lines about menus and missions in older versions. Screenshots from most of those days are kept, but they
  were not compared with each line. Read these lines as what was written at the time, not as proof.

## Not released yet (branch online-title)

- The title at the top no longer says SYSTEM LINK while ONLINE looks for a match or hosts one. The two screens ONLINE shares with SYSTEM LINK (ENTER
  MATCH / CREATE MATCH, and CREATE MATCH with its RULES) now have the title of the menu the player came from: PLAYER MATCH, RANKED MATCH or
  TRADE. SYSTEM LINK keeps its own. The titles are the game's own pictures (match.xpr, texture 1); the menu patch puts them on both screens
  beside the old one (`AddOnlineTitles`), and the one that is true is shown, as the game does on its own screens.
- Tests: the ONLINE, SYSTEM LINK, RANKED MATCH and TRADE matches fail when one of these screens has a wrong title, by the game's log; a menu group for
  the titles of both; `startup` checks the pictures in the game's data. All passed, the matches through acmp.duckdns.org.
- The full menu suite passed with the work of the branches below in it: 1,054 of 1,054 cases, with controller, mouse and keyboard (2026-12-29).

## Not released yet (branch small-test-gaps)

- ONLINE: the on-screen keyboard for a server's address has a ":" key, between 123 and SPACE, so a controller alone can type an address with a port
  (192.168.1.20:8444). Names have no such key. Tested in the game with the pad and the mouse (`menus: Title menu and MULTIPLAYER`).
- Fixed, ONLINE and SYSTEM LINK: a pilot whose game does not have the host's regulation (its download failed or is off) could join, and fought on
  another regulation than the rest, with other part stats. They now leave the lobby at once and are told that their game needs the download.
  Tested with a pilot who has only 1.00, ONLINE through acmp.duckdns.org and by SYSTEM LINK (`regulation-old`, `regulation-lan`). QUICK MATCH and
  RANKED MATCH come through the same lobby; they were not played with such a pilot.
- Tests, passed in the game: every match test also checks that the other AC is on the screen when it is faced, by the game's own
  decision to draw it; both pilots fight on the regulation the host sets in the lobby (`-Regulation`); an AC's name typed on the on-screen keyboard with controller 2
  (`slots-name`); every key of the on-screen keyboards; the image editor's canvas; a click on a part's picture in ACSIS fits it. The checks
  without the game pass (269).

## Not released yet (branch roadmap-current)

- Tests: PLAYING.md is checked against the game (`-Documents`, `playing`): every setting, key, mouse button, menu name and file in it has to be
  in the port's source or in the game's own menu texts. `version`: VERSION, this file and the roadmap say the same version.
- Tests: the server guide is done as it says, with an empty server of its own on one PC (`-ServerGuide`): without Docker (`server-guide`), with it
  (`server-docker`), and with the game connecting to it (`server-game`).
- Tests: a rematch in the same lobby (`-Rematch`): two matches in one lobby, each counted by the server.
- Tests: in a test match the weaker pilot stops firing once every pilot has lost AP, no longer at half its AP: `rematch` ended in a draw, both ACs shot
  down in the same moment from 69 % and 54 % of their AP.
- Roadmap: eight entries that say what was decided or found out, with nothing to test, are plain notes without a box.

## Not released yet (branch time-left)

- Tests: the time left in the status window is right again. The times of earlier runs are one list for all branches, beside the shared test queue, so
  a new branch no longer starts with none. The queue works the time left out by its own rules: tests that run side by side, tests that wait for
  each other, and the other game's tests all count. Tests with no time yet are said ("at least 4:00 left (2 tests not timed yet)", or "time left
  not known yet"); they counted as 0:00 before. The checks without the game pass (263, and 65 of the shared queue).

## Not released yet (branch two-matches)

- Tests: two matches of two game copies run at the same time, the second from the test folders 3 and 4 with logs, saves, addresses and pilots of
  its own (`tools/pair.ps1`, TESTING.md). Before, one match of this game ran at a time. The checks without the game pass (261, and 51 of the shared
  queue). All 19 tests of two copies passed two at a time on 2026-12-27, the online ones against the real server: 18 in one run, `cheats` after the
  correction below.
- Tests: the three- and four-player tests (`team-3`, `team-4`, `online-3`, `online-4`, `online-4of8`, `ranked-4`) and the short menu suite passed the same day.
- Tests: a match ONLINE hosts on port 5031 or 5032. On 5003 it stopped the SYSTEM LINK match beside it, and `trade` could not host again.
- Tests: `cheats`: the false place of `speed` and `blade` is 300 m up. Over low ground the honest copy let that AC fall under the battlefield, which
  ended the match there and failed the round. The test's build logs when an AC is outside the battlefield.
- Tests: a copy that comes in by CUSTOM MATCH takes its own test's match from the list, by the host's name; before, it took the first.

## Not released yet (branch split-screen-players)

- SPLIT-SCREEN: each player gets the save of the controller they play with. Before, player 1 always got the first controller's and player 2
  the second's, whichever controllers they had pressed START on.
- SYSTEM LINK and ONLINE for a player who started with controller 2, 3 or 4: the network now has a name and an ID for them, and the ONLINE forms
  listen to their controller. Before, both were there for the first controller only.
- Control settings: each player's vibration, look inversion and buttons were already their own, from their save. Only what a new pilot (or DEFAULT)
  starts with differed: chat volume 100 on the first controller, 80 on the others. It is the same on all four now.
- Test: `slots-3and4`, `slots-2and1`, `slots-online` (against the real server), `slots-lan` and `slots-lan-3` (SYSTEM LINK, controller 4 against 2
  and 3 against 1), all new. Passed 2026-12-26, as did the SPLIT-SCREEN, CONTROL OPTIONS and GAME OPTIONS menus, `online`, `quick`, `lan` and the
  self-test, and `ranked`, `ranked-address`, `ranked-points` and `ranked-4`. SYSTEM LINK was played on the test LAN of one PC, not between two PCs.
  The team matches were stopped, not passed: `team-3` passed, `team-4` was stopped during its match, `online-3`, `online-4` and `online-4of8` did not run.
- Tests: in a test match the weaker pilot fires the heavy weapon too until both have lost AP. With the machine gun alone, which Primal Armor takes
  nearly all of, `lan` failed once as "never hit". The check of raised windows fails only when a window of its own takes the focus, no longer when
  the person changes windows.
- Tests: the pilots of a test match really fly (`tools/pad_duel.ps1`, as in For Answer): each turns to the nearest enemy, never a partner, boosts in and
  fires. Until now they walked straight ahead for 43 s and fired ahead. The game logs where the enemy is only for the tests (`ac4_log_state`).
  They hold fire and step aside while a partner is in the line of fire (shots hit partners too), and walk out of the brace of the heavy shoulder
  weapon: an AC that has fired it neither moves nor turns until the left stick is held for about a second without boost. Two pilots who did not
  do that stood still in `online-4of8` until the match time was over.
  They stay near, go round an obstacle that takes their shots, and change weapons when one is empty. The weaker one stops firing at half its AP: two
  who were both nearly down shot each other down in the same moment, a draw, in `slots-lan-3`.
- Tests: `cheats`: against the shield the cheating pilot fires only once enough damage was shot at it (`mp2.ps1 -Late` is damage now, not seconds), and
  the false place of `speed` and `blade` stays well inside the battlefield: at its edge the match ended on the honest copy.
- Tests: `team-*`, `online-3`, `online-4`, `online-4of8` and `ranked*` fail when the clock decides the match: every pilot who did not win must have
  been shot down, by every copy's log. Until now such a match passed.
- Tests: the menu suite can run beside a match. Each start of it deleted the match's log, and failed while the match had it open.

## Not released yet (branch match-ping)

- The list of matches shows each host's ping to the server, in ms. The host's game measures it when the match is listed and every 20 seconds
  while others can join. A host with an older version of the port is shown with "-".
- Long names of hosts are drawn smaller where they would run into the ping, with every letter.
- Test: `match-list` (29 results now), through the real menus and the real server. Passed 2026-12-25.

## Not released yet (branch match-cheat-check)

- ONLINE, cheat detection inside the match: each game watches what the others' games say of their ACs. It sees AP above what the AC has or
  going up, hits that take no AP (matches of two), a speed no AC reaches, a game that runs too fast, a false result from the host, tuning
  above the limit, and blade hits from far away. The match then does not count for anybody in it, its players are told why, and the
  server writes it down (`server/ac4_admin.py caught`). Nobody is banned by it.
- It does not see aiming aids, endless energy, small changes, shields in matches of more than two pilots, or forbidden parts.
- Test: `cheats` (new), two copies through the real menus and the real server: a match for each of seven cheats in one room, each noticed, told to
  both players and written down, and not counted. Passed 2026-12-25 with every ONLINE, SYSTEM LINK and damaged-data test; honest matches
  accuse nobody.

## Not released yet (branch default-server)

- ONLINE starts with a server: acmp.duckdns.org, the server for everybody, is on every form that asks for one, and LEADERBOARDS shows its ranking,
  so a new player types nothing. Before, SERVER was empty and somebody had to give the player an address. A server typed, or chosen in
  SERVER LIST, stays the player's from then on, as before, and `ac4_online_server` in `ac4.toml` still comes before both.
- Test: `default-server`, one copy through the real menus and the real server, started three times (new). Passed 2026-12-25, with the ONLINE tests this touches.

## Not released yet (branch keep-failed-logs)

- Tests only: every failed test keeps the logs of all its game copies, its output and why it failed, in a dated folder that no later
  run deletes (`work\run_tests\failed`). Until now the next test could delete them.

## Not released yet (branch display-mode-wording)

- Correction: a DISPLAY MODE change does not freeze the game for 25 s, as BUGS.md said. That was the time the menu suite checks a failed case
  again; it now writes "checked again for 25.0 s, still not right". The game is unchanged.

## Not released yet (branch anti-cheat)

- The host's game tells the server who is in the match being played, and only they can report it. Each report also says what the copy saw of the
  others (result and AP left), and the server compares.
- The server: names are given once ("Heero 2"), ranked matches from one address are not rated, fewer points for the same opponent within 24
  hours, and reports have to agree on the match's length and on the AP. `server/ac4_admin.py` bans a pilot, takes a result back and gives a new key.
- Tested 2026-12-23 in the game, through the matchmaking server over HTTPS: matches of two, three and four, ranked matches, two copies on one
  save, and the new `ranked-address` (1 VS 1 between two players on one address: counted, not rated)
  and `ranked-points` (four ranked matches against the same opponent: the fourth gives half the points). The security tests passed too.
  Also the server's own tests,
  damaged data, a hostile client and the admin commands. Not tried: two players at two addresses.

## Not released yet (branch online-messages)

- Nothing says any more that ONLINE joins by a host's address, or that a host has to forward a port (since 0.5.42 every match goes through the
  matchmaking server): ONLINE's help line in the MULTIPLAYER menu, the README and the server's guide. SYSTEM LINK is unchanged.
- Test: the menu suite reads the help line from the game's log. Passed 2026-12-23, with the rest of its group (title menu and MULTIPLAYER, 43 of 43,
  mouse tests on, against the matchmaking server over HTTPS). The rest of the menu suite was not run.

## Not released yet (branch frame-profiler)

- For Answer's frame profiler, for whoever tests: with `--ac4_log_fps=true` the game logs once a second its frame rate, the time step its main loop
  works with and how long the last frame was held back (`ac4_frameprof.cpp`). Off unless asked for; the performance overlay is as it was. This game has no
  frame limiter of its own to read, as For Answer has: the wait logged is the port's, which holds menus and videos to 60 at a higher FRAME RATE.
- Test: `-Fps` measures FRAME RATE 60 and 90 in the mission menu and in a mission. Passed 2026-12-23, 14 of 14, one copy.

## Not released yet (branch graphics-speed)

- Less work for the graphics card: two settings of the graphics toolkit are off now, `clear_memory_page_state` (it sent everything to the card again on
  every frame) and `d3d12_submit_on_primary_buffer_end` (it sent the work in many small pieces). The game adds them to `ac4.toml` once, if the file does
  not name them; a player can turn them on again there.
- Test: `-Startup` checks that both are added and used, and that a player's own value stays.

## Not released yet (branch ranked-player-match)

- RANKED MATCH: the server puts pilots of about the same rating together, for 1 VS 1 or a match of 4 or 8; one of them hosts, and all are taken into
  the lobby. Only these results count for the leaderboards. PLAYER MATCH is as before, and counts for none.
- LEADERBOARDS asks which: 1 VS 1, or matches with more than two pilots. Matches of more than two are reported to the server now.
- A pilot's page has statistics: shots fired, parts and schematics used and how often, average AP left on a win.
- SERVER LIST on the forms that ask for a server: every server players run, with its ping, the nearest first. The list comes from the server in
  `ac4_online_directory`; anybody can run a server, and any server can keep a list.
- The server: the ranked queue, the two leaderboards, the statistics, PRIVATE rooms with a password (For Answer), and the list of servers
  (`server/ac4_directory.py`; settings in [server/README.md](server/README.md)).
- CREATE MATCH and OPEN YOUR OWN TRADE take a free UDP port by themselves when the one on the form is taken, as RANKED MATCH does. The others come
  through the server, so they need no port number.
- Fixed: a host whose UDP port was taken went on another one, but then answered nobody.
- Server, fixed: a pilot with a space in their name had no page and no statistics (`/v1/pilots/Heero%20Yuy`: the address was not decoded).
- Tests: `tools\run_tests.ps1 -Ranked` (`tests\ac4_ranked_test.ps1`): RANKED MATCH with two and with four copies. 2026-12-21 and 22, through
  acmp.duckdns.org over HTTPS: all 22 multiplayer tests, the MULTIPLAYER and LEADERBOARDS menu groups, and the server's own tests passed.

## Not released yet (branch ac4-small-gaps)

- TRADE works over ONLINE. From the ONLINE menu it lists the open trades on the matchmaking server: join one or open your own. In a match's lobby the
  TRADE button works too, with a pilot in the room. The trade is the game's own screen, encrypted as a match is; no port has to be forwarded.
- PAINT's APPLY DECAL works with the mouse, with every INPUT DEVICE: moving the mouse turns the AC (with Shift it moves it), the wheel changes the decal's
  size, a left click puts it on, a right click goes back.
- Fixed: the layer rows of PAINT's image editor ignored the mouse at times: the mouse code could take a list that was gone.
- Fixed: with a message up over another menu, the mouse could work on the menu under it.
- New test: `-Trade` (two pilots trade schematics through the server, from the menu and from a match's lobby). `-Lan` and `-Online` check that each
  lobby names both pilots. The menu suite reads DECAL's layers (MOVE, LEVEL UP / DOWN, REMOVE) and the wheel on the tune, STABILIZER and GAME OPTIONS rows.

## Not released yet (branch native-board-pilot-page)

- LEADERBOARDS, the game's own ranking: the mouse works in it. The wheel scrolls the list, and the pointer chooses a pilot. (Until now the wheel and the
  pilot's page were only in our own list, which no player sees unless a setting is changed.)
- Tests go the way a player does: none starts at PRESS START by a setting (`ac4_skip_intro`), none skips ONLINE's connect form, and none is given the server
  by a setting: it is typed on the form with the pad. Fullscreen and the ultrawide shape are chosen in VIDEO OPTIONS (`-Display`).
- New tests: `-Board` (the game's own LEADERBOARDS with the mouse, the pad and the keyboard), `-Controller` (a controller only the downloaded mapping list
  knows), and in `-Startup` the restart VIDEO OPTIONS asks for and QUIT TO DESKTOP answered OK.
- Fixed: a controller that is not an Xbox pad (read through SDL) stopped working while another window was in front, although
  `ac4_background_input` (on by default) is meant to keep it. It keeps working now, as an Xbox pad does.
- The log says the picture's shape from the first frame on, not only when it changes; a copy on a test's folder also says which folder Windows' own is.

## Not released yet (branch server-hostile-test)

- Fixed: with a network that never answers, the download of the regulation file (and of the controller list) was given up after 8 seconds, not
  the 5 it is limited to: the limit was watched only once the server had begun to answer. It holds from the first connection on now.
- Tests for what was built but had none, all through the real menus, ONLINE through acmp.duckdns.org: `-Startup` (a new player's first starts: the
  folder in Saved Games, a settings file to repair, the downloads, a dead network, a save, the ONLINE title strip), `-Display` (borderless
  fullscreen, F11, F10, 16:9 movies and menus, a mission in full width, `cache:\`), `-MatchList` (CUSTOM MATCH with the pad, the wheel, the mouse and
  the keyboard), `-Draw` (3 minutes, counted by the server), `-OwnBoard` (our own leaderboard list and a pilot's page), `-CleanBuild` (a release
  built from a clean folder and played); menu cases for the ranking's rows, TRADE's notice, the regulation kept, no storage device options.
- ONLINE takes as many players as SYSTEM LINK: a match is on the server's list for the players its RULES are for, 2, 4 or 8. Every match was listed
  for two, and before the host had chosen its RULES; it is listed as its lobby comes up now. While it is played it is offered to nobody.
- The CUSTOM MATCH list shows who is really in the lobby. The number only went up: who left still counted, and kept the place. The host's game
  tells the server how many it has, and the server (`ac4_server.py`) believes it; a host that tells nothing, an older game, is counted as before.
- Tested 2026-12-21 through acmp.duckdns.org, copies on one PC: three and four players in a TEAM MATCH 4 and four in a TEAM MATCH 8, one leaving the
  lobby and coming back, each to its end with the same result on every copy. Only 1 VS 1 is reported to the ranking, as before.
- SYSTEM LINK with more than two players was tried for the first time, 2026-12-21, on the test LAN of one PC: three and four copies in a TEAM
  MATCH 4 (`-TeamMatch`), each to its end with the same result on every copy. With one player missing the game asks whether to begin without.
  More than four players are not tried.
- Tests: "an option kept after a restart" set AUTO-BOOST to ON, which the test save has anyway: it could not fail. It sets OFF now, and saves.
- Known: the regulation chosen in SYSTEM: REGULATIONS is part of the save. OK alone keeps it until the game is closed; SAVE GAME writes it.
- The log says more with `ac4_log_state`: the ranking's row, the font of our own screens; and always how wide the picture is shown.
- Tests: a hostile client against the running matchmaking server is part of the suite (`tools\run_tests.ps1 -Hostile`, `tests/https/hostile.py`; it was
  only run by hand). It runs last and alone, after both games' tests. 2026-12-21, through acmp.duckdns.org over HTTPS and UDP: 36 of 36.
- Tests: its check of mass sign-ups came right after its flood, where every request is refused: it passed whatever the server did. It comes
  before the flood now and looks for the server's own refusal of sign-ups; the flood is checked against the limit itself (240 in any minute).

## Not released yet (branch ac4-fuzz-test)

- Tests: damaged online data is a real test now (`tools\run_tests.ps1 -Fuzz`, `tests\ac4_fuzz_test.ps1`; it was only listed as skipped). Two copies
  play through ONLINE and the matchmaking server while one damages what it receives, after it was unsealed; neither may crash. It plays a build
  of its own (`tools\fuzz_build.ps1`, `ac4\out\build\fuzz`); the build for playing has none of it. 2026-12-20, through acmp.duckdns.org over HTTPS:
  15 of 15 checks (4, 197 and 158 messages damaged; the first match never began (damage in the lobby), the other two played to their end).
- Tests: with two copies the mute helper quit at once; they were silent only as long as Windows remembered the mute of the same program file.
- Tests: the buttons a test holds for a match are let go when its controllers are gone; after a match that never began they went on into the
  menus of the next copies.

## Not released yet (branch ac4-menu-pause)

- Fixed: menus stood still for 0.3 to 3.4 s as they opened, when the game had put them low in its memory (the title menu, ACSIS, the mission
  menu, MULTIPLAYER after LEADERBOARDS). The mouse code searched 64 MB for PAINT's image grid at every menu; it takes the game's own pointer now.
- Fixed: after a trip to ACSIS the mouse could do nothing on the mission list again: its scene was searched for in memory from one place up, and
  the game had put it lower. It is the game's own pointer now; the other searches of the mouse code begin where the game's objects begin.
- Fixed: with VSYNC off one press of a direction acted up to 13 times in the menus (the highlight ran on, an option changed and changed back). The
  game counts how long a direction is held in frames, meant for 60 a second; it counts by the clock now, the same at any frame rate.
- Tests: the game logs a pass of the mouse code of 0.1 s or more, and the menu suite fails the case it happens in.
- Tests: every group leaves its copy at the mission menu (one that starts a mission left the next group in it), a match is judged up to the moment
  it is decided (shots still in the air could destroy the winner too), and the logs kept for a failure show every press that reached the game.

## Not released yet (branch ac4-mission-list-mouse)

- Fixed: after some minutes in ACSIS the mouse did nothing on the mission list's tiles, its wheel and the chapters' rows. The mouse code read
  the lists at a fixed distance after their page in memory, true only while the game's memory is fresh; it follows the game's own pointers
  now. The same in PAINT's PALLET (the tiles, the page arrows and the wheel).
- Tests: four mouse cases for PALLET, which had none; `run_tests.ps1 -MenuLast <regex>` plays the groups that match last.

## Not released yet (branch shared-test-queue)

- Tests: every test of this game and of For Answer goes through one queue now (X360 decomp\tools\test_master.ps1, above both repositories),
  which plays up to four game copies at once, of one game or both. It gives each test its window spots, keeps track of the copies and their
  controllers, and closes what a test leaves behind. `run_tests.ps1 -Copies` is the most copies for the menu suite (4 unless given). The status
  window has a line for each copy. A self-test can not open a game any more.

## Not released yet (branch ac4-leaderboards-freeze)

- Fixed: the game stood still for 3 seconds each time LEADERBOARDS opened. The game waits after each of its ranking requests until a
  second has passed, so as not to ask Xbox Live too often; the console did that on a network thread, the port on the game's own. Nothing is
  waited for any more when our server's ranking answers.
- Tests: LEADERBOARDS is opened twice by pad in every full menu run, with the ranking from acmp.duckdns.org; a pause of a quarter of a second or
  more fails it. The menu suite's copies keep their online files in their own folder; they read the player's before.

## Not released yet (branch ac4-keyboard-tests)

- Fixed: on the ONLINE forms and the on-screen keyboard every key of the PC keyboard acted twice, as itself and as its pad button
  (Backspace deleted a letter and closed the keyboard, Up moved two rows). While one is open the keys only type and move; a pad works
  as before. Where nothing is typed, W A S D move too, and Backspace and R go back.
- Fixed: KEYBOARD CONFIGURATION left the highlight on a hidden row when the new group had fewer rows; it goes to the last row shown.
- Fixed: a mouse click on a key row of KEYBOARD CONFIGURATION did nothing; it asks for the new key, as Enter does.
- Tests: keyboard groups in the menu suite (`run_tests.ps1 -Menus -Keyboard`), 152 cases on each copy's own keyboard, all passed on
  2026-12-18. The key change, a known gap until now, is one of them. `NoLogRx` in the cases file was never checked; now it is.
- Fixed: the game could crash on the way back from SCHEMATICS to the mission menu with the pointer on a mission (the scroll bar of the
  closed screen was used again).
- Fixed: in the image editor the mouse selected no layer any more once the layer menu had been closed.
- Fixed: the pointer could select a tile that is not there in a small image grid (EDIT IMAGE).
- Tests: every case of the menu suite checks the game's own log or data (61 checked nothing, 8 compared a picture). For that the game logs,
  with `ac4_log_state` only, the part shown and fitted, the mission page, the colour values, the image and layer selection and the end of a
  SYSTEM LINK match. A multiplayer match counts only with one winner and one loser on both copies; a draw fails.
- Tests: the two pilots of a test match really fight. Until now the test held the boost triggers, nobody fired a shot, and the match ended
  when a pilot had walked off the battlefield. They now walk up to each other on PARABOLIC GROVE, stop and fire, and the match counts only
  when the game's log (`state: match AP`, with `ac4_log_state`) shows both pilots hit and one shot down, on both copies.
- Tests: what a run got past is listed and counted: each press or group tried again (RETRY), each late answer and each time the game stood
  still for a second or more (SLOW). A crash of the game fails the run, also when the second try passes.
- Tests: a test copy listens to a private controller that Windows does not have (`ac4_test_pad`), so other programs no longer react to the
  tests; only the own-pad test needs ViGEmBus. A window clicked by a person comes to the front of the test windows.

## Not released yet (branch system-link-broadcast)

- **SYSTEM LINK finds a match by the LAN's broadcast** when a copy has its own LAN address (`ac4_net_ip`) and no peer list, and a
  datagram to one address goes straight from the PC's socket: the SDK's own send failed (10051), so a join never reached the host.
- The log says "match over" at the end of a SYSTEM LINK match too (what the tests wait for).
- Tests: `tools\test_lan.ps1` (Windows' test network adapter), `mp2.ps1 -Lan` and `-SameSave`, `tools\same_save_test.ps1`.
- Tested on 2026-12-15, as a player (real menus, a virtual controller each, two copies on one PC): SYSTEM LINK over the test adapter
  (10.250.0.1 / .2, no peer list): found, joined, a fight to MATCH RESULTS; ONLINE through acmp.duckdns.org: a fight, the result
  counted. Both also with the same save on both copies (two "Heero Yuy"): names right in both lobbies and on MATCH RESULTS.
  The lobby's "Unknown" seen before was a test copy whose pilot has no name: nothing was wrong. Found and listed in BUGS.md, not
  fixed: a pilot's page on the server by name reaches one of two same-named pilots.

## Not released yet (branch `ac4-skip-intro`)

- `ac4_skip_intro = true` in the settings file starts the game at the title screen: no logos and no opening movie, as For Answer's
  `acfa_skip_intro`. Off by default, and not in the game's menus. Each logo is given its full time on its first frame and the opening
  movie is not opened, so the game goes on the way it always does after them. `ac4_skip_logos` (a click skips the logos) is unchanged.
- Tested with `tools\skip_intro_test.ps1` (two copies at once, windowed, muted, the virtual controller): with the option, PRESS START
  came up 2.6 s after launch, the three logos passed in 0.15 s, nothing of them showed in pictures taken every 0.4 s, and START on the
  controller reached the title menu; without it, the opening movie still played. 7 of 7 checks passed.

## 0.5.42

- **ONLINE goes through the matchmaking server only.** The connect form asks for the SERVER (a name or an IP address) and nothing
  else; CREATE MATCH asks for the SERVER and the PORT, and the match is always listed. IP ADDRESS, DNS NAME, CONNECT BY and LIST ON
  SERVER are gone, and the network code refuses any copy that the server did not bring: nobody connects to a player by address.
- **Every match datagram is sealed** (AES-256-GCM, Windows' own cryptography): what is changed, made up or sent again is refused,
  and the log counts it. The keys come from a key exchange between the two games and a key the server gives both over HTTPS, so
  the server passes the match on but cannot read or change it. The server refuses games older than this one ("update the game").
- Tested on 2026-12-15 through acmp.duckdns.org over HTTPS, as a player: two copies on one PC, the new form accepted with a virtual
  controller, a fight, the result counted; once directly and once through the server's relay (the test setting
  `ac4_online_direct = false`). Network unit tests: tampering, replays, forgery, eavesdropping, a man in the middle, wrong keys.
- Not tested yet: two PCs; the security tests on the server path (held, 2026-12-15).

## 0.5.41

- **HTTPS only.** Every server address is asked over HTTPS, IP addresses included; an address with `http://` in front is refused, and there is no
  way back to plain HTTP. The certificate is checked before anything is sent. One that Windows trusts is fine; of a server that made its own, the game
  shows the fingerprint and asks (NEW SERVER: TRUST / CANCEL), remembers it in `online_servers.txt`, and does not connect if it ever changes. The
  fingerprint can also be typed behind the address (`address:port#fingerprint`), which is not asked about.
- **No port forwarding through a server.** The server brings the two players together (`relay_core.h`, `server/ac4_relay.py`): their games
  send to each other at the same moment, which home routers let through, and where they do not, the server passes the match on. The log's
  `[tunnel]` lines say which. By address, the host's port still has to be forwarded.
- It finds only matches of its own version, and needs a server of this version.
- The server's setup asks for one of three certificates and keeps it working: a DuckDNS name (which follows the host's address by itself),
  the public IP address (Let's Encrypt, about six days at a time, anew when the address changes), or a self-signed one. It needs the
  router's port 443, TCP and UDP. `docker-compose.https.yml` and the plain HTTP setup are gone.
- The match list no longer gives anybody the hosts' addresses.
- Tested without the game: the HTTPS client against servers on this PC (8 tests), the three certificates on this PC with Let's Encrypt's test
  authority (3), the connection on simulated routers of every kind, and a hostile client against a server on the NAS (33 checks).
  On the NAS all three kinds of certificate worked, with real ones from Let's Encrypt for the name and for the address.
- Watched, two copies on one PC through the project's server at acmp.duckdns.org (over the internet address, back in through the home
  router): the match list without addresses, the two brought together and connected directly, a whole match, WIN and LOSS counted. During the
  match `tests/tunnel/strangers.py` sent the host 2.2 million datagrams without a session: it answered only HELLOs, and the match went on.
- Testing: `ac4_online_direct = false` sends everything of a match through the server.
- The connection keeps listening after a receive error (one ended it, and with it a For Answer match, as the match started).
- Security retest, 2026-12-14/15: `tests/https/hostile.py` against a server on the NAS over HTTPS and UDP (33 of 33); 8 damaged-data runs between
  two copies (`fuzz_proxy.py`), none crashed (in two, the damage kept the joining copy out of the room); `strangers.py` during a match through
  acmp.duckdns.org. A copy can still show a result its opponent sent it that is not true: the game believes the other copy, and only the
  server's check (both reports have to agree) stands between that and the ranking.
- Tests: both copies start together and go through the menus at the same time, the title menu's highlight is logged (no blind presses),
  a match can end in a fight (`-Fight`), pads are held only while both copies are in a match (`Nav-PadHold`), every copy a test starts is muted.
- Not tried yet: two separate internet connections.

## 0.5.40

What other players send is checked before the game uses it. The game's own network code was written for friends in one room and believed the
lengths, numbers and texts it was sent. It plays with 0.5.39: nothing that a game sends has changed.

- A host could close the game of everybody who searched for a match, with an answer that claims more than it has. Answers to a search are
  looked through first, and one that makes no sense is dropped.
- Also gone: an empty datagram and a match result for more than 8 players, which closed another player's game, and a movement state that does
  not exist for the other player's AC (found in For Answer, which shares the code).
- A pilot's name ends where its room does, and what a short message leaves out is 0 instead of what the last one said.
- Any crash now writes where it happened to the log, not only one kind.
- `tests/tunnel/fuzz_proxy.py` corrects the game's checksum after damaging a message: before, the game threw nearly all of the damage away.
  A build configured with `AC4_NET_FUZZ` (never one for playing) damages messages after they were put together and makes up new ones.
- Tests with two copies use virtual controllers, one for each copy (`ac4_test_pad`), instead of the mouse, and put the two windows side by
  side. `-Mouse` is the old way.
- Watched, two copies on one PC: a match to its results through a local server over plain HTTP (WON and LOST agree, counted) and a
  SYSTEM LINK lobby. With damaged messages: 9 runs on this version without a crash. One more, with damaged answers to a
  search, saw only 6 messages: too few to count as a test. The movement state's check never came up in this game's
  runs; it was only seen working in For Answer. Not tried: two PCs, more than two players, and a server over HTTPS.

## 0.5.39

Small things around ONLINE and the server.

- Matches are listed and found by a new protocol number ("3"), so that versions which cannot play together (0.5.36 and earlier do not
  know the one-port connection) do not see each other's matches.
- Names of a home network (.local, .lan, .home, .home.arpa, .internal) are asked over HTTP too. A server that sends the game somewhere
  else is not followed, and the player is told where it wanted to send them.
- The server refuses a result with more pilots destroyed than lost, takes nobody into a listing that is gone, and registers at most 500
  new players an hour in all.
- `server/check_server.py` tries a running server from the outside. `.env.example` has the settings of the HTTPS setup: its ports can be
  moved, and it serves the local network over HTTP on 8080 as well.
- `tests/tunnel/strangers.py` sends a running host what a stranger could; `fuzz_proxy.py` damages the game's data between two players.
- Watched: two copies on one PC through a local server over plain HTTP, a match to its end; WON and LOST on the screens, the reports and the
  ranking agree. Not run for this version: the two tools of the line above. `fuzz_proxy.py` was run for 0.5.40; no result of `strangers.py`
  is kept. `check_server.py` has no recorded run over HTTPS.

## 0.5.38

Code for reaching the matchmaking server over HTTPS. Not tested: see the correction at the end of this entry.

- A server's name typed in the form (play.example.com) is asked over HTTPS. An IP address or a name without a dot is a server on the
  player's own network and is asked over HTTP, as before. https:// or http:// in front decides it.
- The game says in words what is wrong: a certificate that has run out, is for another name or is from nobody known, a name that is not
  found, a server that does not speak HTTPS. It never goes on with a bad certificate, and never follows a server to another address (the
  player's key is for this one).
- `server/docker-compose.https.yml` puts Caddy in front of the server: it gets and renews the certificate by itself. `docker-compose.yml`
  stays the one for a local network. Both run the server without rights it does not need.
- Fixed: behind a proxy the server believed the first address in X-Forwarded-For, which anybody can write there. It takes the last one,
  which the proxy wrote.
- A match listed over IPv6, which nobody could join, is refused with a word about it.
- 23 server tests (`python -I server/test_server.py`; none of them uses HTTPS).
- Correction, 2026-12-14: this entry said the client "was tried against the server, and against servers with good and bad certificates", as if
  HTTPS were done. It is not. No test ever reached this project's server over HTTPS, and the Caddy setup was never started, with a real name
  or without. All there is: on 2026-12-14 a small test program with this code, not the game, asked public websites. It refused five bad
  certificates and accepted two good ones. That proves nothing about this project's server.

## 0.5.37

ONLINE goes through one UDP port, and takes nothing that comes to it on trust.

- The host forwards one port (5003, or the one typed in the form) instead of five. A player who joins forwards nothing.
- With three or more players, what two who joined have for each other goes through the host, so it no longer matters that they cannot
  reach each other.
- Nobody reaches the game, or gets more out of the host than they put in, without showing first that they receive what is sent
  to the address they send from. Every player then has a session with a secret of its own: datagrams without it are dropped.
- A player speaks for their own address and name only. What goes to a port that is not the game's, is larger than the game's
  datagrams, or comes by the thousands a second is dropped.
- The game's own sockets listen on this PC only while ONLINE is on.
- 9 tests of the protocol without the game (`tools\test_tunnel.bat`): lost datagrams, a host started again, strangers, players who
  pretend to be others, floods, and 300000 damaged datagrams, with Clang's address and undefined behaviour checks.
- What it does not do: hide the traffic from somebody on the way between the players.
- The connection closes, and the listing leaves the server, when the player leaves ONLINE.
- Fixed: "... has left the session." showed the help text of the ONLINE button: the port replaced text 10120 in the messages too, not
  only in the menus.
- Both players need this version: 0.5.36 and earlier do not find it.
- Watched: two copies on one PC, a match on PARABOLIC GROVE, the joiner leaving (screenshots kept). Correction, 2026-12-14: it also said the
  result reached the server, but no record of that is kept for this version. The first one kept is of 0.5.39 (local server, plain HTTP). Not
  tried: two PCs, and three players, so the way through the host described above has only run in the protocol's tests, without the game.

## 0.5.36

The matchmaking server gets limits meant for the open internet. It has never been run there.

- The match list, which has the hosts' addresses, is for registered players only.
- Limits for each address (an IPv6 /64 counts as one): 240 requests a minute, 16 connections, 3 listings, 20 registrations an hour. At most 256 connections and 2000 listings in all.
- A connection that sends nothing for 10 seconds, or lasts longer than 30, is cut off. A bad, doubled or missing Content-Length is refused.
- A report that no match allows is refused: more than 99 kills or deaths, more than 99999 AP, or a longer match than the time since it was listed.
- Every reading of the database is under the same lock as the writing.
- The game registers again by itself when the server no longer knows its key.
- 22 tests (`python -I server/test_server.py`). Not on the test server yet.

## 0.5.35

ONLINE reports the result the game decided.

- Fixed: the win, loss or draw sent to the matchmaking server was worked out from two words of the pilots' emblems, which the old code took for a "lost" flag: it read the result screen's records 220 bytes off. Pilots with other emblems would have had wrong results.
- The report now comes from the results the game hands to the result screen when a match ends, for this copy's own slot: the same WIN, LOSE or DRAW the screen shows and the game counts for its statistics, with the AP left, the pilots destroyed and the match time.
- A match that ends because the connection or the other pilot is lost is not reported: the game calls those neither a win nor a loss.
- Watched: two copies through a local server, both with the same emblem and AC, the joiner destroyed after 2:17. Both result screens and both reports agree (27182 AP and 0), and the server counted it. Correction, 2026-12-14: no log, picture or database of this match is kept. Later matches with the same code are on record (0.5.39 and 0.5.40, local server).

## 0.5.34

Two PCs could not share a lobby.

- Fixed: in SYSTEM LINK and ONLINE, the player who joined became the host of an empty lobby of their own. The SDK gives every PC the same profile ID, and the lobby does not take the same ID twice. Each copy now tells the network an ID of its own, made up when the game starts. Saves keep the profile's ID and stay where they are.
- It was missed because the two-copy test gives its second copy another ID (`ac4_xuid_offset`). With the same ID on both, 0.5.33 fails every time.
- Watched: two copies on one PC with the same profile ID, ONLINE by address: both in the lobby, READY, the match running on both. Not tried: two PCs; the full menu test suite.

The matchmaking server serves Armored Core: For Answer too.

- A listing, the ranking and a pilot's page belong to a game (`game`: "ac4" or "acfa"). A client that names none gets Armored Core 4's, so copies of 0.5.33 and earlier work with it as before.
- An existing database is upgraded at the first start: its totals and history become Armored Core 4's. (Keep a copy of `leaderboard.db` first: an older server does not see results counted by this one.)
- New for For Answer: a listing made with `rematch` is a room that stays for several matches, hidden while its host says it is full or in a match; its results are counted round by round, with two pilots or more, once everyone in the round has reported.
- 14 tests (`python -I server/test_server.py`). Running on the test server since 2026-12-12; its Armored Core 4 scores came through the upgrade unchanged.

## 0.5.33

The mouse no longer fakes controller buttons in the menus.

- Its keys are given to the game at the point where the game turns controller presses into menu messages.
- A click on PRESS START runs the same steps a real START press does.
- Fixed: a menu that had closed without being noticed could be taken for the open one, so clicks or screen checks went to the wrong menu (seen in SIMULATOR, PAINT's color screens and TUTORIAL).
- Fixed: the mouse could not confirm a pattern on PAINT's PATTERN screen. Only its two arrows step now; a click anywhere else on the row presses A ("Confirm Pattern").
- Full menu test suite: 669 of 669, run before the PATTERN fix above. After that fix only part of the suite was run (125 of 125). Playing with the keyboard still reads keys as controller buttons.

## 0.5.32

PAINT, the image editor's LAYERS list.

- Once, in a full run on 0.5.31, the mouse did nothing on the layer rows (664 of 669; the five failures were these). The cause is not proven: the same screen passed in three PAINT runs and a full run (669 of 669) since.
- Added: if the list is not near its dialog, the whole heap is searched for it. A guess at the cause, not a confirmed fix.
- Added: the log now says where the list was found, or that it was not, and when a row is past its layer count, so the next failure shows which it was.

## 0.5.31

Building for other people.

- Fixed: without an ac4.toml the game ran with a black window (no graphics plugin named). It now uses its one plugin by default, so the settings file is optional.
- tools\configure.bat and tools\build.bat no longer hold this PC's paths (Visual Studio is found with vswhere, the SDK is sdk\ or REXSDK) and take `release` for the Release build.
- PLAYING.md: instructions for players (controls, online, files).
- Watched: a fresh clone, the disc extracted and the code generated as the README says, built as Release, started with an empty player folder: the regulations downloaded and the title menu showed. Not tried: the SDK and Visual Studio on a second PC; playing further than the title menu in the Release build.
- Tried and undone: sending every menu key as a message instead of a pad button (57 of 667 cases failed); see ROADMAP.

## 0.5.30

- Fixed: a mouse click on OK of the online MATCH RESULTS screen did nothing (the button has no id and was taken for a tab selector).

## 0.5.29

- Fixed: the bars of CONTROL OPTIONS (VIBRATION, MOUSE SPEED) and GAME OPTIONS (BRIGHTNESS, MUSIC, SOUND EFFECTS, VOICE) crept to a click with repeated Left / Right presses, and MOUSE SPEED could stop short. A click or drag now sets the step nearest the pointer at once.
- Fixed: the mouse could stay on the tutorial's hidden pause menu after CONTINUE; the DECAL image list was rejected when the image dialog took the address of the page before it.
- Menu suite: the bar cases check the step reached; player 2 waits for a screen to load before pressing B; an object left on top during play no longer counts as an open menu.
- Menu suite: the split-screen cases are their own group; `-Split` runs them alone; they now also play a match (player 2 picks a schematic, start, pause, quit): 27 of 27.
- Full suite without retries: 662 of 662, one known bug listed and not counted (keyboard key change needs a real keyboard).

## 0.5.28

- Fixed: after YES on "Cancel editing?" in PAINT's EDIT COLOR the mouse could stay on the closed color rows, so the list under it ignored the mouse.
- Fixed: PAINT's COLOR SET grid only answered the mouse when its list happened to sit right after the window in memory; the DECAL image list was sometimes not found; the first HSV row of EDIT COLOR could not be clicked.
- Fixed: the mouse could be taken for the hidden tutorial list, and a click made in the same moment as a pointer move could be lost. A closed dialog is no longer chosen because it still looks focused.
- Menu suite: more diagnostics in the failure files; the whole game log is kept at a group's first failure.
- Full suite without retries: 635 of 660, no crash. The 25 failures are the two open items in ROADMAP.

## 0.5.27

- Fixed: the crashes the menu suite hit ("write of guest 00000000", in the game's allocator). Our mouse code runs inside the game's command handler and calls game functions with its registers, which were not put back. The handler's fifth argument (r7) is an address it writes a record to when not zero: a leftover value was written through, over a free block of the sound heap, and the next allocation or free crashed. Reproduced with the 0.5.24 bar-click code and gone with the registers saved and restored, that code unchanged. The same flaw is closed in the pad read, split-screen question, dialog-open and key-message hooks.
- A crash through a null guest pointer now writes its call chain to the log. Menu suite: `-NoRetry` shows every failure on its first try.
- Full suite without retries: no crash in 660 cases. Other first-try failures remain (see ROADMAP).

## 0.5.26

- Fixed: on PAINT's EDIT COLOR the rows (RGB, HSV) stayed greyed out and unmarked while the mouse changed their values. The pointer on a row now goes into the rows with the game's own call (sub_82398258), as A on the mode tab does with the pad, and the pointer back on the mode tabs or their arrows lights the tabs again.
- Fixed: a click or drag on an EDIT COLOR bar sets the value at once. It walked there one step every 20 ms (0.5.25's crash fix); the value is now written as the panel's own Left / Right handler writes it, followed by the game's redraw and "colour changed" calls (RGB and HSV).
- Menu suite: cases that check the hovered row is lit and marked, and that the tabs light again.

## 0.5.25

The gaps that 0.5.24 listed as not covered now have cases that check their results, and the bugs they turned up are fixed.

- Covered now, with results: the STABILIZER MANUAL page (the slot selector's arrows, every row's focus and part window, the part window's arrows, the equipped-part message, REMOVE ALL and AUTO with their questions and the weight that changes, >>TUNE), the TUNE rows (every row's focus and its tuning panel, B back) and the tuning bars (each click, drag and arrow must change the bar's value), PAINT COLOR SET (every tile, the gap, the wheel, the page arrows, a click that recolors the AC), PATTERN (both arrows through the patterns), EDIT COLOR for MAIN, SUB, SUPPORT, OPTIONAL, JOINT and DEVICE (the bars, the arrows, RGB / HSV / PALLET and the mode arrows), DECAL (the parts, the image list and its arrows, the tile menu, REMOVE ALL), the EMBLEM picked tile (the emblem picture must change and REMOVE must change it again) and the ONLINE host and connect forms (the arrows, the numpad and the keyboard keys, DELETE, ABC, OK, CANCEL, B).
- Fixed: a click on a PAINT EDIT COLOR bar crashed the game (steps in a burst wrote through a null pointer in the game now and then; it is one step every 20 ms now, like a held key, and the click's target is kept until the value gets there); the arrows above and below PAINT's COLOR SET grid, the DECAL image list and the emblem grid did nothing; the PATTERN row's left arrow stepped the wrong way; the STABILIZER slot selector's arrows did not step from a row (the keys are queued together with the Ups now); the STABILIZER REMOVE ALL and >>TUNE buttons did nothing with the mouse; the ONLINE form's left arrow stepped the wrong way (it was matched to the middle of the row, not to the drawn arrow).
- Menu suite: `NotBack` (a part of the picture must be different from a marked one); the STABILIZER group runs last before the title group, because AUTO and REMOVE ALL change the AC's stabilizers for the groups after it.
- Menu suite: a failed group's second try starts a fresh game (what the first try left in the AC or the menus failed the paint groups); the wheel cases hover first (the wheel went to the parked pointer). Last full run: 654 of 654, five groups needing their second try (EDIT COLOR, part window, tuning, STABILIZER, title / MULTIPLAYER).
- Not tested by a result: the DECAL placement (move / level) on the AC and the emblem editor's canvas, which are 3D scenes with no state to read.

## 0.5.24

The three bugs that 0.5.23 had written down as Known are fixed, and the mouse reaches the lists that were still missing.

- Fixed: the BRIGHTNESS bar on GAME OPTIONS follows a click (its value is read from the dialog, the bar is drawn inline); the MOUSE SPEED bar on CONTROL OPTIONS steps with the mouse whether or not Mouse Look is on; DEFAULT on CONTROL OPTIONS now shows the game's question, YES puts our two rows back (INPUT DEVICE and MOUSE SPEED) and CANCEL after B keeps the screen open.
- New mouse input: the SIMULATOR lists (data packs, opponents, maps) select on hover and open on a click; the ALL LINX DATA grid (tiles select on hover, a click opens the detail); the layer rows of the image editor (hover selects, a click opens the layer menu). The emblem grid is found even when it sits far from its dialog in a long run (one wider search per dialog, never repeated: a search every frame starved the title screen).
- Menu suite: 536 cases. A group that fails is run once more from a fresh hub and only the second try counts; the groups that passed the second time are listed as flaky. New cases for the SIMULATOR lists and LINX grid, the layer rows, the TEST restart question, the Terminate question.
- Not reproduced: two crashes seen while hovering the OK button of "Terminate battle simulation?" and on RESTART in the TEST pause; stress cases are in the suite.
- Still known: a key change waits for a real keyboard key, which the suite never presses.

## 0.5.23

Many more menu options have a case that checks their result, and the bugs that turned up are fixed.

Correction, 2026-12-14: this said "every menu option". That was not true, and it still is not: changing a key, placing a decal, the emblem editor's canvas and the mouse on the game's own LEADERBOARDS screen, for example, have no case that checks the result.

"A test for every menu option" had been read as "the screens on my list". This pass went through the game screen by screen instead, and a case now says what the option must DO (a page changes, a row takes the focus, a value or bar changes, a question appears), not only that the click found a target.

- New kinds of check in tools\menu_suite.ps1: `Changes` / `Same` (a part of the picture changed / did not: a page plate, a value, a category name; `txt:` compares only the light letters, `bar:` the length of a slider's fill, `hl:` the orange highlight), `Mark` / `Back` (a value is back to how it was), `MinDiff`, `TopOpen`, `Known` (a bug that is written down: shown as KNOWN and not counted as a failure), and the steps `pad2:` (a second virtual pad), `x2` (side button 2), `waitbtn:`, `waitlog:` and `startuntil:`.
- Covered now, with results: the mission pages (the title plate's arrows through MISSION LIST and Chapters 1 to 6, LB / RB, the mission tiles, the chapter rows, START's key guide), the SCHEMATICS list (every category, rows, Y, X, the wheel), every SYSTEM screen (CONTROL OPTIONS, CONTROLLER CONFIGURATION, KEYBOARD CONFIGURATION, GAME OPTIONS, VIDEO OPTIONS with all eleven rows, REGULATIONS, SAVE / LOAD / DELETE), the assembly screen (every row of BASE, BOOSTER and WEAPON with its picker, the page dots), PAINT COLOR (every row of ALL), SYSTEM LINK, SPLIT-SCREEN, the part window, the tuning panel, the EMBLEM and EDIT IMAGE grids, SIMULATOR, TEST, TUTORIAL and the ONLINE forms.
- Fixed: the SCHEMATICS category arrows did nothing with the mouse; CONTROLLER CONFIGURATION and KEYBOARD CONFIGURATION could not be opened with the mouse, and their group arrows and the key rows did nothing; CONTROL OPTIONS crashed the game on OK and DEFAULT with the mouse (and the game's own DEFAULT crashed it too: it now sets our two rows back and does not run); the SELL / DISPLAY window's mouse input broke the WEAPON page once more (it is told apart by its SELL button now).
- Known, written down in the cases: the BRIGHTNESS bar does not follow a click on it; MOUSE SPEED only moves with Mouse Look on; DEFAULT on CONTROL OPTIONS leaves INPUT DEVICE and MOUSE SPEED as they were; a key change waits for a real keyboard key, which the suite never presses.
- Not tested by a result (3D scenes, no state to read): the AC model, the part pictures themselves, and everything inside a mission.

## 0.5.22

The menu test suite covers the screens it left out (209 cases, about 30 minutes), and four mouse bugs it found are fixed.

- New cases: SYSTEM LINK and SPLIT-SCREEN (a second virtual pad plays player 2: `pad2:` steps), the part window's SELL / DISPLAY / arrows, the tuning panel (AUTO / MANUAL, rows, bars, arrows, the discard question), the EMBLEM and EDIT IMAGE grids and popups, SIMULATOR (to a battle and back), TEST, TUTORIAL (the pause menus too), the ONLINE screens (ranking, PLAYER MATCH, the host and connect forms, the numpad and keyboard overlays). New step kinds: `pad2:`, `waitbtn:`, `waitlog:`, `startuntil:`; new check `TopOpen`.
- Fixed: the part window on X (SELL / DISPLAY) took no mouse input again (the mouse was sent to an old menu dialog); the SELECT IMAGE grid's tile areas began at the first tile's middle, so the left half of a tile picked the tile before it; a press on a pause-menu button of a mission, the craft test or a tutorial crashed the game now and then (a write to guest 0 to 4): it is now a focus and a queued A, like the pad's.
- Known, not fixed: the EDIT IMAGE editor's LAYERS list does not follow the pointer (the wheel works); the SIMULATOR's pack, opponent and map lists ignore hover and click (the pad works); hovering the OK button of "Terminate battle simulation?" crashed the game once (write to guest 0); RESTART in the TEST pause menu crashed once. The pause-menu cases of TEST, TUTORIAL and SIMULATOR are timing-sensitive and fail now and then on a run (they pass alone).

## 0.5.21

The menu test suite covers more screens (85 cases, about 12 minutes), and a crash on Y in the schematics FULL view is fixed.

- New cases: the ACSIS PAINT screens (COLOR, DECAL, EMBLEM, EDIT IMAGE, FINISH), the Y and X mouse buttons (mission menu, SCHEMATICS), the X part window, the TUNE page, the title menu, MULTIPLAYER and ONLINE. `tools\seq.ps1` has `middle` and `x1` steps for the mouse buttons.
- Fixed: on the SCHEMATICS list, Y twice with the mouse's middle button crashed the game (the message to the menu root, sent when no dialog is tracked, is not safe in the FULL view). Y and X with no tracked dialog now go the pad's way, and the schematics row popups (82045718, 82028F98) are no longer taken for the screen from the focus history.
- The mouse buttons write `[ac4] mouse menu: middle button -> Y` / `side button 1 -> X` lines with `--ac4_log_mouse_menu`.
- Safety of the test tools: a click is only sent while the pointer is inside the game window (otherwise it is skipped and says so); the suite never moves the pointer to another screen, parks it at the left edge of the game window only during the boot, and puts it back.
- Not covered yet: SYSTEM LINK and SPLIT-SCREEN, the tuning panel's controls, the SELL / DISPLAY window's buttons, the EMBLEM / EDIT IMAGE grids, SIMULATOR / TEST / TUTORIAL (hover only), the keyboard overlay screens.

## 0.5.20

The menu test suite, and the ACSIS part picker that went dead after a trip out of the assembly screen.

- `tools\menu_suite.ps1` boots the game once to the mission menu and runs every case in `tests\menu_cases.ps1`: the mission menu, the ACSIS menu (each entry opens and comes back), the assembly screen (every page: each row takes the focus on hover, the picker arrows, the picture click, the page dots and arrows, LB / RB), the SCHEMATICS list, and the SYSTEM menu (each entry opens and B comes back, and every button of CONTROL / GAME / VIDEO OPTIONS and REGULATIONS takes the focus on hover). 55 cases, about 7 minutes, `-Only text` runs part of it, `-List` prints the cases. A failure names the group and the case and keeps the log lines and a screenshot of it (work\suite_failures.txt, work\suite_<case>.png).
- The cases read what the game says, not the picture: two test cvars write `[ac4] state:` (top dialog, assembly page and focused slot) and `[ac4] buttons:` (every visible button of the dialog the mouse works on, with its rectangle) lines when they change (`--ac4_log_state=true`), and the generic "every button takes the focus on hover" case builds itself from that list, so a new button is tested without writing a case.
- Found by the first full run and fixed: after leaving the assembly screen (B, NO) and entering it again, the part picker's arrows and the picture click did nothing on every page (the weapon selection in particular). The dialog tracker kept a dialog whose close it had missed, the screen's own dialog was never the top one, and the page's own dialog then counted as "a window with buttons of its own". The screen is now looked for among all the tracked dialogs, and the page's own dialog never counts as a window.
- `tools\menu_test.ps1 -GameArgs` takes several flags (commas or spaces).

## 0.5.19

ACSIS: the picture click equips on the BOOSTER and WEAPON pages too.

- The part picker's picture is in the same place on BASE, BOOSTER and WEAPON; the click now works on all three (it presses the page's focused slot button through its owner). The STABILIZER page has its own part window, which already took a picture click.
- Watched: BOOSTER (arrow right showed GAN01-SS-ML.CG, a click on the picture gave EQUIPPED and the totals changed). WEAPON: the click pressed the slot's button (3F2) but this save has no other weapon for R ARM (the pad's Right stays on REMOVE too), so no equip was seen there.

## 0.5.18

ACSIS: a click on the part picker's picture equips the part.

- On the BASE page the picker's arrows browse the parts (they worked) but nothing equipped the shown part with the mouse except a click on the slot's row; a click on the picture, the natural place, did nothing. It now presses the page's focused slot button through its owner, which is what A does (a {0x180, A} message to the menu root asked "Apply changes to schematic?" instead, so that is not used).
- Watched: arrow right showed GAN01-SS-H (red numbers), a click on the picture gave the EQUIPPED tag and the totals changed. Not tried: the BOOSTER and WEAPON pages' pictures (the click is only handled on BASE).

## 0.5.17

The overlay screens use the game's own font.

- The on-screen keyboard (names, the numpad), the ONLINE connect and host forms, the match list, the leaderboard list and the pilot page are drawn with the game's text font (ac4_e1) instead of ImGui's.
- The font is read from the game folder at run time (bind\us\app.000 / app.001: the glyph table ac4_e1.ccm and the 256x256 atlas ac4_e1.xpr, DXT5, Xbox 360 tiling), so no game data is stored in the repository. It becomes a texture of its own through the SDK's immediate drawer (ImGui's font texture is uploaded once only, so the atlas could not be added to it). If the files cannot be read the overlay keeps ImGui's font.
- tools/app_extract.py lists and extracts the files inside app.000 / app.001 (font\, and the rest of that archive).
- Watched: the HOST A MATCH form, the ONLINE connect form, the numpad, the full keyboard (ADDRESS), the leaderboard list and the pilot page, all in the game's glyphs.

## 0.5.16

The ranking is fetched on a background thread before the game's board opens (the game no longer freezes while the server is slow or down); if the server does not answer, our own list opens with the "server did not answer, REFRESH" note. Watched: default board with the server up (five rows, down, B back) and with an unreachable server (the menu stays at normal speed, our list opens after about 16 s).

The game's own board is now the default for LEADERBOARDS; --ac4_native_board=false brings back our own list (it has the pilot page on A).

Tested on the native board (pad): up/down, scrolling past five rows and B work; A on a row does nothing; the mouse does nothing. New test setting --ac4_native_board_fake=N pads the list with fake rows.

The game's own leaderboard, fed by our server (experiment, off by default).

- LEADERBOARDS can open the game's own RankingBoard (its font and layout) with --ac4_native_board=true. The Xbox Live statistics calls it makes are taken over: the stats enumerators and XamEnumerate answer from the server's /v1/leaderboard, the board's queued requests are run by our per-frame tick, and the board's reader is told each request finished.
- Watched: the board showed PilotB 1052, Raven 1024, Stinger 1000, Nightfall 976, PilotA 948 (the server's top five) in the game's font.
- Not tried yet: scrolling, BACK, X (gamer card) and A on a row; the ImGui list is still the default.

## 0.5.15

A draw, watched, and reported as a draw.

- Two copies on a default profile (%USERPROFILE%\ac4_prof_a for A, %USERPROFILE%\ac4_prof_b for B: both get the preset AC GAN01-SUNSHINE-L, 45670 AP) played a 3 MIN match on DESERT with the pad idle: both result screens said DRAW (45670 / 45670, match time 3:00). A draw is both result records carrying the lost flag (0x37).
- Fix: the result hook checked "we lost" first and reported a loss for a draw; it now reports "draw" when both records carry the flag.
- tools\mp2.ps1 -DefaultA starts copy A on the default profile too (its log is %USERPROFILE%\ac4_prof_a\a.log).
- Seen on the server: A's draw report was accepted ("waiting for the other player"). Not seen: the draw counted, because B joined by IP in that run (mode=0) and reported "not a listed match". On the backlog (ROADMAP.md).

## 0.5.14

Per-pilot statistics: each pilot's totals and recent matches.

- The server already kept wins, losses, draws, kills, deaths, time and best AP per pilot (the leaderboard rows). It now also keeps a history of every counted match per pilot: opponent, win/loss/draw, kills, deaths, seconds and AP.
- New `GET /v1/pilots/<name>?limit=N` returns one pilot's totals with the most recent matches (newest first).
- In the game: on LEADERBOARDS, A / START / a click on a pilot's row opens that pilot's page: rating, battles, wins, losses, draws, kills, deaths, time fought, best AP and the last four matches (opponent, WON / LOST / DRAW, kills, deaths, time, AP). BACK (A, B, START, X or the button) returns to the board on the same row.
- Watched: the page for Raven on the TrueNAS server (totals, "no matches recorded yet": older matches have no history) and for Sparrow on a local server (three matches: draw, won, lost, newest first); BACK returned to the board on the same row (mouse). The pad: down moved the selection, A opened the page (PilotA) and A again returned to the board on the same row.
- Deployed to the TrueNAS server (10 server tests pass).

## 0.5.13

Kills and deaths in the result report; a test map where two copies fight.

- A 1 VS 1 result has no kill counter anywhere in its data. A pilot whose AP is 0 on the result screen was destroyed, so the report now says one death for the destroyed pilot and one kill for the other (a match that runs out of time reports none).
- The result screen's time (+1252) is the time the match ended: 1:25, 1:16 and 1:14 on three early finishes, the time limit when nobody was destroyed.
- Found for testing (tools/hold_pad.ps1 holds one virtual pad that both copies read, work\padhold.txt sets its sticks and buttons): on PARABOLIC GROVE with both copies holding forward + A + X, the two meet and fight, and the host's AC (AP 36892) is destroyed by the joiner's (45670) every time: four runs, matches ending at 1:25, 1:16, ~1:19 and 1:14. Virtual Space -B- and Normal Factory do not work: the mechs pass each other or get stuck on walls and nobody is hurt (that match ended on the timer, and the pilot with the higher AP won although both were undamaged: so a draw needs ACs of the same AP). Forward only moves a mech after about a minute of the mission has passed.
- Watched on the server: PilotB (the winner) got kills 1 and the match seconds 74.
- Also: a second match in the same lobby is not reported (the match is reported once; a rematch is not a listed match any more).

## 0.5.12

The mouse wheel scrolls the match list and the LEADERBOARDS screen.

- The wheel was taken by the mouse menu (which turns it into Up / Down for the dialog underneath) even while the match list or leaderboard was on top, so with more than 7 rows the wheel did nothing. It now leaves the wheel to the screen on top (the same check the clicks already had).
- Watched against a local server holding 12 pilots: 7 rows show, ten wheel steps move the selection to rank 11 and the view to ranks 5 to 11, with the "^" and "v" markers. The pad's Up / Down use the same code (not watched with a pad).
- Also found: the result screen's value at +1252 is the one it divides by 60 and prints as MATCH TIME, so it is the time the screen shows (not checked on a match that ends early).

## 0.5.11

The result report carries the match time and AP.

- Found in the MATCH RESULTS screen object (both copies dumped, values checked against the screen and each other): the match time in seconds at +1252 (0x12C = 300, the 5 MIN setting), this copy's own name at +1344, AC name at +1392 and AP now / max at +1440 / +1444. The other pilot's values stay in their record from +1556. A 1 VS 1 result has no kills or deaths anywhere in the data (the screen shows none), so those stay 0.
- Watched: a two-copy match played to the end; the server took seconds 300 and best AP 45670 (joiner) and 36892 (host).
- Not verified: the time on a match that ends early (it may be the setting, not the elapsed time); a draw (still a guess); kills in team matches.

## 0.5.10

The game reports its results: a finished match is counted on the server.

- When the MATCH RESULTS screen (vsresult.drb, built by sub_82355BE0) comes up in a match listed on the server, each copy works out its own result and sends it (win / loss / draw). A copy knows its match from the listing it hosts, or from the list entry it joined. The server counts the match once both reports agree. The match is not reported when it was joined by IP address or by a host that is not listed.
- How the result is read (watched in a real match, two copies, played to the 5 minute limit): the screen's object holds the number of players at +1248 and a 356-byte record per player from +1556. Only the other player's record is filled in (the LINX name from dword 36, the AC name from dword 48, AP at dword 60); this copy's own record is the one with no name. The record of the player who lost has the halfword 0x0037 at byte 4. So a copy lost when its own record has it, won when the other's has it. The draw (neither has it) is a guess: no draw has been watched.
- Watched: the host (PilotA, listed on the TrueNAS server) and the joiner (PilotB, QUICK MATCH from the server's list) both played the match to the end. The screens read WON for the joiner (45670 / 45670) and LOST for the host (36892 / 36892); the logs say "we win" / "we loss"; the server answered "waiting for the other player" and then "counted", and the leaderboard moved: PilotB 1012 with 1 win, PilotA 988 with 1 loss.
- Fix (found by this test): START in a lobby ended the game on both copies at once. The mouse menu's check of the dialogs looked at the memory of dialogs the game had just released ("Unhandled guest access violation" in Load32, ac4_mouse_menu.cpp). It now asks the system whether the page is committed before reading it.
- What is NOT sent yet: kills, deaths, the match time and the AP (the server takes them as 0; the screen shows the AP and the time but only the other player's record carries data and the time was not found); LEADERBOARDS does not show anything from them. Not done: the game's own RankingBoard (it needs Xbox Live statistics calls).

## 0.5.9

LEADERBOARDS screen, and the server keeps the statistics of the game's result screens.

- The Xbox Live menu's LEADERBOARDS button (the game's own RANKING, which needs Xbox Live) now opens a LEADERBOARDS screen with the matchmaking server's ranking: RANK, PILOT, ONLINE RATING, BATTLES, WINS, KILLS (the column names of the game's own RANKING screen). It is the match list's screen without JOIN: pad up / down, X refresh, B back; mouse rows and buttons; keys arrows, F5, Esc. BACK returns to the Xbox Live menu. The help text of the button now reads "Show the pilots' ranking from the matchmaking server." The server is the ONLINE setting (ac4_online_server, or the one saved by CUSTOM MATCH with MATCHMAKING); without one the screen says so, and a server that does not answer says so.
- Server: a result can be win, loss or draw and carries the statistics of the game's MATCH RESULT screen (kills, deaths, seconds, AP). When the two players' reports agree (win + loss, or draw + draw) the match is counted: rating (Elo, a draw changes nothing), wins, losses, draws, kills, deaths, time and best AP are added. /v1/leaderboard returns them all (rank, name, rating, battles, wins, losses, draws, kills, deaths, seconds, best_ap). Existing databases get the new columns. (Server tests: 9.) Redeployed on the TrueNAS.
- Watched (single copy, server on the TrueNAS with three test pilots filled in by curl): the Xbox Live menu's help text, LEADERBOARDS opening the screen with Raven 1024 / 3 battles / 2 wins / 6 kills, Stinger 1000, Nightfall 976 (the numbers the server reported), the first row highlighted, REFRESH asking the server again (log: 3 rows), BACK returning to the menu. Without a server: the red-less note "No server set. Enter one under CUSTOM MATCH first." in the box.
- NOT done: the game does not report results yet. What was found for it: the game's versus result screen is vsresult.drb (Back, Detail, PlayerList8/4, PlayerItem8/4), built by sub_82355BE0; the WIN / LOSE / DRAW / team dialogs of vssortie.drb are chosen from a table of dialog-name pointers at 0x82A99108 (32 bytes per game mode), used by sub_823D03A0; the game's own RankingBoard is built by sub_823400E0 and RankListItem by sub_823A9C80, with Xbox Live statistics enumerators sub_8258B160 / sub_8258B1C0 (XamUserCreateStatsEnumerator). Reading the winner and the numbers needs a finished match between two copies (the 0.5.0 item "check a full match" is still open), watched with the game's memory.
- Not verified: scrolling beyond 7 pilots, the pad and PC keyboard on this screen.

## 0.5.8

A full match leaves the list.

- The server counts a join: when the second player joins a listed match (the game already tells the server on JOIN), the listing shows 2 / 2 and no longer appears in the list, until the host lists it again. A host's plain heartbeat does not reset the count. (Server only; the client is unchanged. Server tests: 8.)
- Watched live on the TrueNAS (curl, with two test players): a listing showed 1 / 2; after the join it was gone from the list. Redeployed there.
- Limits: the game gives the host no signal of who is in the lobby, so a joiner who then fails to connect, or leaves, still keeps the match off the list until the host stops hosting and lists again; the host's "match started" is not sent (a match leaves the list when it fills, or when the host leaves hosting). Not watched with the two game copies.

## 0.5.7

A list of the matches on the server, to choose from (CUSTOM MATCH with MATCHMAKING).

- CUSTOM MATCH with CONNECT BY MATCHMAKING now opens a MATCH LIST screen in the game's style: one row per open match (host name, the match's name, players, address and port), JOIN, REFRESH and BACK buttons. Pad: up / down choose, A or START join, X refreshes, B goes back; mouse: pointing at a row chooses it, a click joins it, the buttons work; PC keyboard: arrows, Enter, F5, Esc. BACK returns to the form, REFRESH asks the server again. QUICK MATCH still joins the first match without a list.
- The server only stores plain text in a match's name, rules and version (letters, digits, space . _ -): the game reads the JSON by hand. (server tests: 7.)
- Fix: both copies of the game on one PC shared online.txt and online_key.txt (they sit next to the saves, which is one folder for the player), so the second copy read the first's mode, and signed in to the server with the first's key. Hosting no longer overwrites the search's mode and address in online.txt. For two copies on one PC the setting ac4_online_dir keeps both files in another folder (tools\mp2.ps1 sets it for copy B). A single player is unaffected.
- Watched (two copies on one PC, the server on the TrueNAS, with two extra test listings): B's CUSTOM MATCH showed the list with three matches (Dummy1, Dummy2, PilotA); pointing at the PilotA row highlighted it and a click joined the lobby of A (the log names the match id the server gave to PilotA); REFRESH reloaded the list (two matches once A's listing had gone); BACK returned to the form; QUICK MATCH joined the first match on the list (Dummy1's, which pointed at the same 127.0.0.1) and reached the lobby.
- Not verified: the pad and PC keyboard on the list (they share the code of the form's events); more than 7 matches (scrolling: written, not seen); the listings' players count stays 1 (the host does not tell the server); two real PCs; every listing in the test pointed at 127.0.0.1 (a test setting), so which row was joined was read from the log, not from a different lobby.

## 0.5.6

The game's side of matchmaking: CONNECT BY MATCHMAKING finds a match on the server, and a host can list its match there.

- The ONLINE form's CONNECT BY now has MATCHMAKING (it was "not available yet"). Its ADDRESS row becomes SERVER (the server's address, for example http://192.168.1.29:8080; typed with the full keyboard) and PORT reads FROM THE LIST. CONNECT asks the server (on a worker thread, so the game does not stall) for open matches and connects to the first one as a search; the form comes back with the reason when the server does not answer or lists nothing ("No matches listed on the server. Host one, or try again later"). QUICK MATCH and CUSTOM MATCH do the same for now: there is no list to choose from yet.
- The host form (CREATE MATCH) has a new row LIST ON SERVER (YES / NO). With YES the match is listed on the server with its port; a heartbeat every 20 seconds keeps it listed; the listing is removed when the host leaves hosting (a search, or the player's own SYSTEM LINK) and expires after 60 seconds if the game is closed. It starts at NO until a server has been set in a search. The joining player registers with the server for the match (so that a result can be reported later: not done yet).
- A player signs up with the server once, by the name in ac4_online_name (default "Pilot"; nothing else about the player or PC is sent); the key is kept in online_key.txt next to the saves, for that server. The server address, the mode and LIST ON SERVER are kept in online.txt.
- Settings for testing: ac4_online_server (the form's server; with ac4_online_ask=false it is used at once), ac4_online_name, ac4_online_mm_host (connect to this address instead of the listed one: the server lists the host's LAN address, which two copies on one PC cannot use). tools\mp2.ps1 -Server http://host:port runs both copies through matchmaking (the host form's HOST button moved to y 397).
- Watched (two copies on one PC, the server on the TrueNAS): A: ONLINE, PLAYER MATCH, CREATE MATCH, LIST ON SERVER YES, HOST: the server lists it (host_name PilotA, the PC's LAN address, port 5003) and keeps listing it past the 60 seconds (heartbeat); B: ONLINE, PLAYER MATCH, QUICK MATCH or CUSTOM MATCH with MATCHMAKING and CONNECT: found the match on the server, reached the lobby (members Unknown and Heero Yuy). With the form (mouse) and with the settings only (-NoForm). With nothing listed B's form shows the "No matches listed" message in red. The form with MATCHMAKING (SERVER and PORT rows) and the host form (PORT, LIST ON SERVER) were read at full size.
- Not verified: the pad on the new rows (the same code as the other rows); the PC keyboard in the SERVER field; the listing's removal when the host leaves (the code is there; the 60 second expiry was what was seen); two real PCs (the listed address was overridden to 127.0.0.1); a server that is down while hosting; a match that is full or already started is still listed (the host does not tell the server about its lobby: the player count stays 1).
- Not done: a list of matches to choose from (CUSTOM MATCH); reporting results; the leaderboards screen; HTTPS (WinINet would do it, the server has none).

## 0.5.5b

The server is running on the TrueNAS box for testing the client side.

- Deployed with docker compose to /mnt/SSD1TB/ac4-server on the NAS (192.168.1.29), port 8080, restart unless-stopped. From the PC: /v1/health answered, a player registered, a match was listed and fetched; the listing showed the PC's real address (192.168.1.199), so the Docker NAT problem of Docker Desktop does not happen there. A test player "LanTest" is in its database (it has no games, so it is not on the leaderboard).
- Plain HTTP, LAN only: not exposed to the internet.

## 0.5.5a

The server runs in a Docker container.

- server\Dockerfile (python:3.13-slim, runs as an unprivileged user, database on the /data volume, a health check on /v1/health), server\docker-compose.yml (port 8080, a named volume ac4-data, restart unless-stopped) and .dockerignore. Start it with `docker compose up -d --build` in the server folder. Settings by environment: AC4_PORT, AC4_DB, AC4_TRUST_PROXY=1.
- Watched: the container built and started; a player was registered, a match listed and fetched over localhost:8080; after `docker compose restart` the registered players were still in the database on the volume; the process runs as "ac4". The test volume was removed afterwards.
- Found: the server saw the host as 172.19.0.1 (Docker Desktop's NAT address), not the real client. A server on a Linux host with a published port normally sees real addresses; behind a reverse proxy set AC4_TRUST_PROXY=1 (the proxy must set X-Forwarded-For). Check that the listed address is the real one before relying on it.
- Not done: HTTPS (put a reverse proxy in front for the internet); running it on a public machine.

## 0.5.5

The server side for matchmaking and leaderboards: the server only (serverc4_server.py); the game does not talk to it yet.

- serverc4_server.py: Python standard library only (HTTP + JSON + SQLite). Players register once for a name and a secret key (only a hash of the key is stored). A host lists its match (the server takes the host's address from the connection, so a host cannot list someone else's address); the listing lives 60 seconds and is kept alive by heartbeats, with the player count; searchers get the open matches (not full, same game version). The server never carries game traffic: the game connects to the listed address and port as ONLINE does now.
- Leaderboard: players who join a match register with the server; after the match each of the two players reports win or loss, and the result is counted only when the two reports agree (one win, one loss). Rating is Elo-style (start 1000, 24-point K). Both claiming a win is not counted. This stops a single player from inventing wins; it does not stop two players agreeing to cheat together.
- Limits: 3 listings per address, 20 registrations per address per hour, names of 1 to 24 simple characters, bodies of 4 KB. --trust-proxy takes the client address from X-Forwarded-For (only behind your own proxy).
- Tests: server	est_server.py (6 tests: listing, heartbeat, expiry, removal, authentication, validation, results counted only when both agree, a disagreement, the listing limit); run with `python -I server	est_server.py`.
- Not done: the game's side (the MATCHMAKING row of the connect form, QUICK MATCH asking the server, the host listing its match, reporting the result, a LEADERBOARDS screen); where the server runs; NAT traversal (a host behind a router still has to forward its port); the server's address is not yet a setting.

## 0.5.4

Leftovers of the ONLINE menu: the title strip reads ONLINE, the Live-only buttons say so, and more of the flow was watched.

- The title strip of the ONLINE menu said "Xbox Live". It is a picture in match.xpr (the 512x128 Xbox 360 texture number 9: tiled, byte-swapped DXT5; the data starts 12 bytes after the header size), not text. The menu patch (ac4_menu_patch.cpp) now also rebuilds the "match" bundle in the cache folder: the lettering of the "ONLINE" strip that the 512x512 atlas (texture 1) already has is pasted on the title strip's own gradient, and only the 46 x 9 blocks it touches are written again; anything unexpected in the file and the bundle is left as the game has it. Built from the player's own game files at install time; none of the game's pictures is stored in the project. (The SYSTEM LINK title picture is unchanged.) Tools: tools\xtex.py (decode of the XPR2 textures), tools\title_proto.py (the prototype of the edit).
- RANKED MATCH, TRADE and LEADERBOARDS (they need Xbox Live) now show "Not available: this needs Xbox Live." as their help text; pressing them still does nothing. (Greying the buttons like the game greys a button was tried: the flag the game sets on its own greyed Xbox Live button was already set on these, so it changed nothing.)
- tools\mp2.ps1: -Quick (copy B joins with QUICK MATCH instead of CUSTOM MATCH) and -PortB n (copy B uses another port than A).
- Watched (two copies on one PC): QUICK MATCH finds the host (the form's CONNECT) and joins the lobby (members Unknown and Heero Yuy); READY on B shows "Ready" in the host's lobby; START on the host starts the mission on both copies (each shows its own AC, its AP, the timer, and the other player's AP: "2P 45670" / "1P 36892"). With a virtual pad: the form's ADDRESS opened the numpad, X deleted, the digits 10.0.0.5 were typed and START accepted them; CONNECT BY changed to DNS NAME with right, ADDRESS then opened the full keyboard and "localhost" was typed with the pad. A different port on the two sides: copy B says "No sessions found. Select Create Match to create a new session, or try again later." (the game's own message). The title strip reads ONLINE on the game screen.
- Not verified: the AC moving on one copy was seen once (the stick forward moved copy A's AC away) but the other copy's view of that AC, shots, damage and the end of the match were not; copy B's AC black; the PC keyboard on the form (a real keyboard would have had to be used); MATCHMAKING (no server); more than two players; two real PCs.

## 0.5.3

A connect form for ONLINE: choose how to connect, see the address, set a port; the keyboard only comes up when a row is chosen.

- QUICK MATCH / CUSTOM MATCH now open a form in the game's style (the same panels and orange highlight as the keyboard): CONNECT BY (IP ADDRESS or DNS NAME; MATCHMAKING is listed as not available yet and is skipped), ADDRESS (shows the address; choosing it opens the numpad, or the full keyboard for a name), PORT (shows the port; choosing it opens the numpad), then CONNECT and CANCEL. CREATE MATCH opens the same form with only PORT and HOST / CANCEL. A bad entry stays on the form with the reason in red at the top (not a valid IP address, port outside 1 to 65000); a name that does not resolve brings the form back with "Could not find <name>". Controls: pad (up / down rows, left / right changes the mode or the port by one, A chooses, START connects, B cancels), mouse (rows and buttons under the pointer, left / right half of the mode row), PC keyboard (arrows, Enter, Esc). The last mode, address and port are kept in online.txt next to the saves.
- The port: the game's own ports (5001, 5002, 5003, 5020 and 6001) are moved by the amount PORT differs from 5003, for the sockets it binds and the datagrams it sends to a fixed port; a datagram received from a moved port is reported to the game with the usual number (it may check it); addresses learned from received datagrams carry their port already. Both players must use the same PORT.
- Settings for testing: ac4_online_port (the form's starting port), ac4_online_host (the form's starting address), ac4_online_ask=false (no form: use those settings). tools\mp2.ps1 -Online [-Port n] [-BHost name] [-NoForm] runs both copies through the form.
- Watched (two copies on one PC): A: ONLINE, PLAYER MATCH, CREATE MATCH, the HOST button, lobby; B: ONLINE, PLAYER MATCH, CUSTOM MATCH, the form with ADDRESS 127.0.0.1 (set by a startup setting) and CONNECT, joined the lobby. Same with PORT 6003 on both (the host then listens on 6001 to 6003, 6020 and 7001; the first try failed until the received port was reported as the usual one). Same with CONNECT BY DNS NAME and "localhost". Clicking ADDRESS opened the numpad; 1 2 7 0 0 1 came back as 127.0.0.1 on the form; clicking PORT opened the numpad with 5003. An empty address on CONNECT shows "Not a valid IP address" at the top.
- Not watched: the pad on the form, the PC keyboard on it, a name typed on the full keyboard, a port different on the two sides (it cannot work), more than two players. MATCHMAKING needs a server and is not built.

## 0.5.2

ONLINE now opens the game's own Xbox Live menu, and the address is asked inside it (when a search starts), not before it.

- ONLINE (the old Xbox Live button) opens the Xbox Live menu: RANKED MATCH, PLAYER MATCH, TRADE, LEADERBOARDS, with the game's own title picture and help texts. PLAYER MATCH opens QUICK MATCH / CUSTOM MATCH / CREATE MATCH. RANKED MATCH, TRADE and LEADERBOARDS need Xbox Live and do nothing.
- QUICK MATCH and CUSTOM MATCH ask for the host's address (the keyboard, as before, on the numpad) and then search there; CREATE MATCH hosts, with no question. The Xbox Live buttons would start Xbox Live sessions (watched: CUSTOM MATCH left a "searching" box up for ever with no socket opened; CREATE MATCH's OK did nothing because its REGULATIONS list is empty), so the port does what a player would to reach the working system link path: it asks the scene for the MULTIPLAYER menu, presses SYSTEM LINK, then ENTER MATCH (or CREATE MATCH). The SYSTEM LINK screen shows for a moment on the way; its title picture still says SYSTEM LINK.
- PLAYER MATCH was refused ("The Regulations file has not been fully checked") until the regulation manager's "latest file downloaded" flag (+0x118) is set; it is now set at the title when ac4_online is on (the full archive is installed from disk).
- Found while working: the SYSTEM LINK dialog's buttons are ids 1B78 (ENTER MATCH) and 1B79 (CREATE MATCH); the scene object's state word at +0x30D3C is the page (0 MULTIPLAYER, 1 Xbox Live, 2 PLAYER MATCH, 3 SYSTEM LINK) and +0x1B0 is a transition state, not a mode flag. Setting ac4_debug_page=N asks the scene for page N once the MULTIPLAYER menu is up (testing).
- Watched (two copies on one PC, tools\mp2.ps1 -Online): A: ONLINE, PLAYER MATCH, CREATE MATCH reaches the lobby ("ONLINE MATCH"); B: ONLINE, PLAYER MATCH, CUSTOM MATCH with the address 127.0.0.1 finds the match and joins the lobby (members Unknown and Heero Yuy). Not watched: the keyboard prompt in this flow with a real typed address (ac4_online_ask=false was used), QUICK MATCH, READY and START through this flow (the lobby is the same as 0.5.1), the pad, the title picture "Xbox Live" at the top of the menu (it is a texture in match.xpr / match.tpf, not text: not changed yet).

## 0.5.1c

The on-screen keyboard only shows up with a controller (INPUT DEVICE: CONTROLLER or KEY + CON), and a bug in 0.5.1b's numpad is fixed.

- With INPUT DEVICE set to KEYBOARD (pads ignored) there are no on-screen keys: the game's name requests (AC NAME, player names) go to the SDK's own text box, and ONLINE's address request is just the text field with the PC keyboard typing into it (any text, so a host name works; ENTER accepts, ESC cancels). With CONTROLLER or KEY + CON the keyboard with its keys (and the numpad for the address) is as before.
- Fix: 0.5.1b's numpad had room for 10 key labels but 11 keys, which overwrote the flag that tells the game the keyboard is open. OK and CANCEL then never completed the request (the keyboard drew, took clicks and typing, but the game never got the answer and a second press of ONLINE said "the keyboard is busy"). Found by logging the flag over time (it read true on the first frame and false half a second later with nothing pressed).
- Watched: with the mouse, ONLINE then the numpad 1 2 7 0 0 1 and OK: "connecting to 127.0.0.1" and the SYSTEM LINK screen. With INPUT DEVICE KEYBOARD (launched with --mnk_mode=true --ac4_keyboard_only=true): ONLINE shows only the text field; typing 1 9 2 a b with the PC keyboard shows 192ab; ESC returns to the MULTIPLAYER menu with nothing else popping up; ENTER with the saved address goes on to the SYSTEM LINK screen. Not watched: a name request (AC NAME) with INPUT DEVICE KEYBOARD going to the SDK's text box, the pad's Y switch on the numpad.

## 0.5.1b

The on-screen keyboard has a numpad for typing an IP address (ONLINE).

- ONLINE's address request starts on a numpad (1 to 9, a dot key, 0, DELETE, and ABC, CANCEL, OK) and the dots go in by themselves: an octet is closed with a dot when it has three digits, is a 0, or cannot take another digit (26 would become 260), and a digit that would make an octet bigger than 255 starts the next one (typing 1 2 7 0 0 1 gives 127.0.0.1; 1 9 2 1 6 8 gives 192.168.). At most four octets. The ABC key switches to the full keyboard (for a host name) and its 123 key switches back; the text is kept. A name saved from last time starts on the full keyboard. The pad: A types, X deletes, Y switches (on the numpad), START accepts, B cancels; the PC keyboard types digits and dots. Leading zeros are dropped before the address is used (001 becomes 1).
- Watched with the mouse: ONLINE opens the numpad, 1 2 7 0 0 1 shows 127.0.0.1, ABC shows the full keyboard with the text kept and 123 lit. Not watched: the pad's Y switch, the PC keyboard on the numpad, joining through an address typed on it (the same address was joined in 0.5.1).

## 0.5.1a

ONLINE discovery tested through a NAT with Docker (no code change; tools
at_test.ps1 and tools
atnet\joiner.py).

- Setup: the game runs as an ONLINE host on this PC (CREATE MATCH). In Docker Desktop, a stand-in joiner (a Python script sending the game's 12-byte session search from source port 5003) sits behind a Linux router container (iptables MASQUERADE with --random, so the source port is rewritten); the router's outside faces the host through host.docker.internal.
- Watched: the router's outside saw the search leave as 172.28.0.2:39449 (not 5003) and the 361-byte announcement come back to that port; the joiner received it (exit code 0). The host logged the search as coming from a changed address and port (Docker Desktop adds its own NAT: 127.0.0.1:51070 here) and answered exactly that address and port ("[broadcast sent to a peer]"), so the answer survives a NAT that changes the source port.
- What it does not cover: the real game as the joiner, the session on port 5002 and the match traffic on 6001 across a NAT, a real router, or more than two players. pfSense and OPNsense cannot run in Docker (FreeBSD needs a VM), and both game copies on one PC would not cross a router anyway.
- Found while building it: a container on two Docker networks gets its default route through the last network joined (here the LAN side), so the "router" sent traffic back out the wrong way and nothing was translated (the router's MASQUERADE counter stayed at 0). The script now sets the router's default route through the outside gateway; check the counter and the router's tcpdump when changing it.

## 0.5.1

ONLINE: connect to a match by IP address. The "Xbox Live" button of the MULTIPLAYER menu (greyed out: there is no Xbox Live) is now ONLINE. New file ac4/src/ac4_online.cpp.

- What it does: ONLINE asks for the host's address with the game-style on-screen keyboard (new note line beside the title: "Host's IP address. Empty: host a match"; it starts with the address typed last time, kept in online_host.txt next to the saves; a name such as a dynamic-DNS host works too; something that is not an address reopens the keyboard with "That is not an address"). An address means "join": the SYSTEM LINK screen opens (the port presses SYSTEM LINK for the player) and ENTER MATCH sends its search to that address instead of broadcasting on the LAN. An empty address means "host": CREATE MATCH, and the other player types this PC's address. The lobby calls the match ONLINE MATCH while ONLINE is in use; pressing SYSTEM LINK yourself goes back to the LAN broadcast and "SYSTEM LINK MATCH".
- How: the game greys the button unless a "network state" word reads 2 (signed in to Live): it is made 2 for the menu's own two readers (sub_8235F0F0 called from 82325754 and 8232994C), so the button is lit and the first focus is on it. The label and help text are text-table entries 10110 and 10120 (the lookup sub_8249C270 answers "ONLINE" and "Connect to a match over the internet by typing the host's IP address"; 10844 reads ONLINE MATCH during ONLINE). A press is caught at "press the control with this id on a dialog" (sub_824A4D68, what the pad's A ends in; the mouse code calls it too, so it asks ac4_online first), so the game's own Xbox Live path ("Lost connection to Xbox Live.") never starts.
- Network: the host answers a search with a LAN broadcast, which never reaches a player on the internet. In ONLINE the host sends the answer to whoever searched (the source address and port of the 12-byte search datagrams of the last 5 seconds) and the joiner sends its search to the typed address. The host announces its own LAN address in its XNADDR, which a joiner on the internet cannot reach: the joiner now maps the host's XNADDR to the typed address. Settings: ac4_online (default true: false brings the greyed Xbox Live button back), ac4_online_host / ac4_online_ask (testing: use this address without the keyboard; "-" means host), ac4_net_announce (testing: the address a host announces).
- Watched (two copies on one PC, tools\mp2.ps1 -Online): host A presses ONLINE with no address and CREATE MATCH, joiner B types 127.0.0.1 (keyboard, mouse clicks on its keys), ENTER MATCH finds the match and joins the lobby (members Heero Yuy host and Unknown), READY and START, and the mission runs on both (timers 04:21 / 04:18, scores 2P 45670 and 1P 36892). Again with -Announce (the host announces 10.9.9.9): B still joins through the typed address and the match runs. The pad: A on ONLINE opens the keyboard (starting with the last address), B cancels back to the MULTIPLAYER menu. The mouse: hover lights ONLINE, a click opens the keyboard. SYSTEM LINK through tools\mp2.ps1 still reaches the lobby ("SYSTEM LINK MATCH").
- Not checked: a real network (two PCs, a router in between, the host forwarding UDP 5001 to 5003, 5020 and 6001), movement and shots crossing, the end of a match, more than two players (a third player's address in the lobby is a private one), ENTER MATCH finding a match by a name that resolves to IPv6 only. The SYSTEM LINK screen reached from ONLINE still shows "SYSTEM LINK" in its title picture.

## 0.5.0

SYSTEM LINK works between two copies of the game: find a match, join, share a lobby, READY, START, and the mission loads and runs on both (no code change since 0.4.99b; this marks the milestone).

- Tested with tools\mp2.ps1 on one PC (see 0.4.99a and 0.4.99b for the details).
- Still open, moved to the ROADMAP: movement and shots crossing between the copies, the other AC appearing on screen, the end of the match and the return to the lobby, copy B's black AC, two real PCs (a real LAN broadcast is untested).

## 0.4.99b

SYSTEM LINK: a match starts and runs between the two copies (no code change; tested with tools\mp2.ps1).

- Correction to 0.4.99a: the mouse does press READY on the joined side. The click had missed only because the joined side's lobby has fewer buttons (READY sits lower than on the host's), so my test coordinate hit nothing (menu y 184 instead of 158).
- Watched: B READY (its row shows Ready), A START ("Starting Sortie"), then both copies load the mission and reach the battle: A shows its own AC with the other player's score (2P 45670), B shows the mirror (1P 36892), the timers agree to within two seconds (04:18 / 04:16) and both copies stay responsive, with match traffic on port 6001 (56-byte packets, header F5 01 00 01) beside the 5002 session packets.
- Not checked: that movement and shots cross between the copies (no pad input was sent), the other AC appearing on screen, the end of the match and the return to the lobby, ending with the user's controller, two real PCs. Copy B draws its AC as a black silhouette (copy A's looks right); not investigated (copy B has a fresh shader cache and a different profile).

## 0.4.99a

SYSTEM LINK: two copies of the game on one PC find each other, join and share a lobby (0.5.0 work, first part). New file ac4/src/ac4_netlog.cpp.

- Found with call traces (setting ac4_log_net logs every socket and XNet call the game makes, and a null-pointer crash also prints the host call stack and the game's own fatal-assert message). ENTER MATCH never touched the network because the SDK reports "no Ethernet cable" (XNetGetEthernetLinkStatus = 0): it now reports an active 100 Mbit link (ac4_net_link, default true).
- The game's protocol: UDP. A match host listens on 5002 (the session's own packets, header F5 01 00 01), 5003 (discovery: a searcher sends a 12-byte datagram to the broadcast address, port 5003; the host answers with a 361-byte announcement holding its XNADDR and its session key id), 5001, 6001 and 5020. A joiner registers the announced key (XNetRegisterKey), maps the host's XNADDR to an address (XNetXnAddrToInAddr) and talks to it on 5002: numbered, acknowledged messages (hello with the player's name and ID, key exchange, member data), then a keep-alive every quarter second.
- What the SDK got wrong, now fixed by hooks: XNetCreateKey returned failure and left its buffers empty (CREATE MATCH then died in the game's own assert "Failed to start host service", Xbox360SystemLinkSession.cpp line 2395): it now makes a random key id (system-link flag) and key. XNetXnAddrToInAddr returned failure with no address and XNetInAddrToXnAddr was the same, so a joiner could never address the host. XNetGetTitleXnAddr answered 127.0.0.1 with an uninitialised MAC: it now answers the PC's LAN address (or ac4_net_ip) with a MAC made from it. recvfrom stored the sender's port byte-swapped (5003 as 35603): swapped back. A broadcast send failed with WSAEACCES (10013) although SO_BROADCAST is set: it is now sent from a short-lived socket with the same source port (the cause was not found: a fresh host socket sends it fine).
- Two copies on one PC: ac4_net_ip gives each copy its own loopback address (127.0.0.1 and 127.0.0.2: sockets bound to "any" are bound to it), ac4_net_peers (e.g. 127.0.0.1,127.0.0.2) replaces the broadcast with a send to each listed address, and datagrams are sent straight from the host socket (the SDK rewrites every destination to the broadcast address on a socket flagged for broadcast, which fails from a loopback address). ac4_xuid_offset moves player 1's profile ID (the lobby refuses to show the same ID twice: the second copy became host of its own lobby); the second copy's saves follow the ID (offset 1 is player 2's folder). ac4_net_reuse (default true) binds sockets with address reuse.
- Test tooling: tools\mp2.ps1 launches both copies (A: the real profile, 127.0.0.1, creates a match; B: a copy of the profile in %USERPROFILE%\ac4_prof_b, 127.0.0.2, ENTER MATCH) and drives them to the lobby. tools\nav.ps1 / seq.ps1 take NAV_PID, NAV_LOG and NAV_NOLAUNCH to drive a copy that is already running. The second copy needs its settings on the command line (--user_data_root also moves the settings file, so it starts without a GPU plugin otherwise) and a path without spaces (a space split the argument).
- Watched: A hosting, B's ENTER MATCH found the match, both lobbies list both players (A: Heero Yuy, Unknown; B: Unknown, Heero Yuy) with regulations 1.60x, and A's READY showed as Ready on B's list. Not done: READY from B (the mouse cannot press READY on the joined side: "click hit nothing", see the ROADMAP), starting a match, the loading and in-match packets, two real PCs.

## 0.4.99

- Mouse-navigable menus: most menu screens work with the mouse (hover, click, wheel, arrows, slider drags, right click back), with no simulated pad presses except START on the title screen and in movies. Correction, 2026-12-14: this said "every menu screen". The mouse still does nothing on the game's own LEADERBOARDS screen, and placing a decal (APPLY DECAL) needs the pad or keyboard. See the entries below (0.4.98x to 0.4.98zk) for the screens. What was not re-tested after the last change (0.4.98zk) and the screens still pad / keyboard only are in the ROADMAP backlog.

- Mouse menus, no more simulated pad presses (0.4.98zk): every key the mouse sends (Left / Right / Up / Down / A / B, the wheel's steps, row hover on STABILIZER and COPY / SETTINGS, slider steps, the X and Y mouse buttons) now goes to the game as the message {0x180, key} to the menu root (sub_82386490), the route the pad's own keys take, with no virtual pad state or button hold. Only START (the title screen, movies) is still a pad press. Slider dragging sends a step message every 12 ms instead of holding a direction, and the drag now follows the bar being moved (GAME OPTIONS draws four bars, the value of the last one drawn was read before: MUSIC now drags to 5 %, 59 % and 91 %). The STABILIZER group arrows also work while a row's part window is open (Up steps back to the selector first). Watched: ACSIS part picker arrows, slot hover, STABILIZER rows and arrows and AUTO / MANUAL prompt, SETTINGS rows / arrows / OK / CANCEL, GAME OPTIONS arrows and drag.

- Fix (0.4.98zi): the ACSIS part picker arrows (the ones beside the part's picture) did nothing since 0.4.98v: they called the dialog's key handler, which only moves the slot cursor on that screen (the earlier build, 0.4.98u, and this one use a pad press, and the part changes again; found by building the older versions of the mouse code). Then (0.4.98zj) the pad press was removed too: a call trace of the game during a pad press (every function in the garage and menu code logged, compared with a quiet window) showed the pad's Left / Right reach the menu root as the message {0x180, key} through sub_82386490(root, msg, 0, 0x10, 0x20), which fires the picker's own step. The arrows now send exactly that (watched: part steps forward and back on CORE).

- Fix (0.4.98zh): clicking a save row on LOAD GAME dropped the game back to PRESS START (0.4.98ze sent the row's A straight to the list's handler, which acts as a cancel on that screen). That path is now only used in split-screen; the mouse reaches the mission menu again (title, LOAD GAME, No. 1, OK, "Game data loaded.").

- Checked with the mouse, no code change: COPY of a schematic (new name from the on-screen keyboard with SHIFT, CATEGORY, PROTECT, OK: schematic 11 appeared) and SETTINGS (category MAIN > STOCK-A saved: the schematic moved lists); DELETE refuses the schematic in use as the game says; the STABILIZER part window's picture click equips a part (EQUIPPED, weights change); the LOAD GAME list's wheel and scroll thumb; keyboard Esc cancels and Enter accepts.

## 0.4.98ze

- SPLIT-SCREEN: both players' saves load on join (player 1's own data goes into the split-screen object too, so the PLAYER 01 panel shows YODA / Heero Yuy rather than the default AC) and "Game data loaded." is answered by the game itself, so nothing needs pressing. Watched: PLAYER 01 YODA, PLAYER 02 GAN01-SUNSHINE-L. With the mouse: START > "Commence multiplayer match?" YES starts the match (the PAUSE > Terminate battle? OK came back to the menu), MAP and TIME selectors (arrows step, a click picks), SCHEMATICS / SYSTEM choosers, a click on player 2's LOAD GAME row (the list screen's own key handler takes the A), and the right click back on those screens.

## 0.4.98zd

- Mouse, SCHEMATICS with a big save: the rows hover (the list, vtable 82028EB0, keeps some other row's rectangle where the others keep the first one's, so its rows are placed from y 274, 62 apart) and click (opens LOAD / COPY / DELETE / SETTINGS); the category arrows and the A press go to the screen's own key handler (no pad presses). Watched on the completed console save (10 schematics): hover, wheel, click, MAIN / STOCK-A.
- Mouse, PAINT: the SELECT IMAGE grid of EMBLEM and EDIT IMAGE (6 columns, grid object vtable 82028AA0, found near the dialog; +0x34 selected, +0x6C first row) takes hover (the game's set-selection call; the preview follows), the wheel (a row at a time, scrolling the view) and click (picks the image; EDIT IMAGE's NEW IMAGE / saved images open their EDIT / COPY / DELETE menu). The click picks the image with A sent as a key to the grid's owner (the grid is also found when the page's dialog is vtable 82028AF8, as after DECAL's SELECT). DECAL's tile menu buttons (ids 2B0C to 2B10) take A the same way, as a key to their owner: a direct press did nothing there. Watched: tile, SELECT, grid pick (hover selects, click picks), the APPLY DECAL placement screens, and the "Apply decal to the selected location?" YES / NO answered by the mouse; the decal then showed in its slot. The placement screens themselves (move / scale / rotate the part, OK / Remove) have no dialog and stay pad / keyboard driven.

## 0.4.98zb

- Mouse, PAINT, the rest: the EDIT COLOR mode tabs and mode arrows now call the game's own mode setter (sub_823961C8, which wraps round) instead of pad presses; the PALLET page turns with its arrows and the wheel (selection put on the edge row and a Down / Up step through the panel); a palette click takes the focus into the palette (command 0x8354, what A on the mode row sends) and presses a tile with command 0x8357, so the colour is taken as with A (watched: cyan on the AC). DECAL: the IMAGES list (list object vtable 82028108 near the page dialog, tiles 100 apart from y 238) takes hover (selects the tile), the wheel (scrolls its view and thumb) and click (opens SELECT / MOVE / LEVEL UP / LEVEL DOWN / REMOVE, whose buttons take hover and click). The tile click now opens the tile's menu without a pad press: the scene (vtable 82028090, next to the list) has a request word at +0x30 that A sets, found by diffing the heap around a pad press; the game's set-selection call crashes on this list, so its +0x34 is set directly. EMBLEM (SELECT / REMOVE), EDIT IMAGE (SELECT IMAGE list) and FINISH ("Apply changes to schematic?" YES / NO / CANCEL) open with the mouse; their own lists and the YES / NO buttons were not exercised further.
- Mouse, PAINT > EDIT COLOR: the sliders take the mouse. RGB (Red / Green / Blue, 0-255) and HSV (H 0-360, S / V 0-100) rows: hover takes the row's focus, a click or drag on the bar sets the value to the pointer (the panel's own key handler steps the value, up to 24 steps a frame so a drag keeps up), a click on an arrow steps by one. The PALLET page: hover selects the tile under the pointer (the colour preview follows, as with the pad) and a click presses it, through the game's own selection and press calls (list at panel + 0x150, control 0x1FEA); the panel is the one at the edit dialog's +0x138 (RGB) / +0x13C (HSV) / +0x140 (PALLET). The RGB / HSV / PALLET tabs: a click steps the mode to the tab, still with pad presses (the dialog's own key call moves the highlight but not the rows below; backlog). Watched: red 17 > 116 by one click, G/B drags, HSV rows, arrows, palette tiles 15 and 31 (yellow, cyan) in the preview.

## 0.4.98za

- New on-screen keyboard in the game's style (ac4/src/ac4_keyboard.cpp) for every name the game asks for (AC NAME, player names, ...). The game asks the dashboard for a keyboard (XamShowKeyboardUI, sub_8258AC48) and the SDK only had a small PC text box; this replaces that call with a screen of dark panels and the orange highlight: 10 x 4 keys, SHIFT, SPACE, DELETE, CANCEL, OK, the text so far with its length limit. Controller: stick or D-pad to move, A types, X deletes, Y shift, START accepts, B cancels (the game sees none of those buttons meanwhile). Mouse: hover selects, click presses. PC keyboard: type, BackSpace, Enter, Esc. The name goes into the game's buffer and its request is completed as the console would (the game polls the record's result word). Setting ac4_game_keyboard (default true; false brings the SDK's box back). Watched: typed with the pad (YODA2 and test), the mouse (w, c, OK) and the PC keyboard (test), OK filled AC NAME, B cancelled leaving it unchanged.
- Mouse: the COPY and SETTINGS dialogs (SCHEMATICS row menu) no longer use pad presses: row moves, CATEGORY / PROTECT steps and the OK / CANCEL side step go to the dialog's own key handler (its slot 7 hands the key to the focused button, as the pad's do), and a click on a message with no button ("Cannot overwrite the selected schematic.") closes it the same way. Watched with the virtual pad stopped: hover and click on rows, CATEGORY to STOCK-D, PROTECT to ON, OK (refused with that message, nothing written), CANCEL.
- Mouse: the STABILIZER page no longer uses pad presses. Hovering a row moves the focus with the focused button's own key handler (virtual slot 8: what the pad's Down / Up reach), which opens the part window; the part window's arrows and picture click go to the same handler; and the group selector arrows (R FRONT, L FRONT, ... R REAR) take the focus of the selector control (id 0x442 in the focus dialog, vtable 82023508: the game builds one per group, so the one in its list of open dialogs is used) and step it through that dialog's handler. Watched with the virtual pad stopped.

## 0.4.98z

- Mouse: the chapter pages' mission lists (the pages the mission screen's arrows reach, Chapter 1 to 6) work like the other lists: hovering a mission selects it (the page's own Down / Up handler steps it, so the picture, objective and figures change), the wheel scrolls the view without moving the selection, and a click opens "Accept this mission?". The list is the object at the page's +0x170 (vtable 820474A8); the scene's +0x12C tells the MISSION LIST page (1) from a chapter page (0). Watched on Chapters 2 to 5 (Chapters 1 and 6 hold a single mission).
- Mouse: the ACSIS page arrows and the six page dots turn the page through the game's own page switch (sub_822FC338 on the garage scene, no pad press); a dot goes straight to its page. The MISSION LIST / chapter title arrows work: they send the game's own previous / next commands (0x81B3 / 0x81B4, to the object at 87C93C10) that LB and RB end in, so the arrows step MISSION LIST > Chapter pages and back (the mission screen's top arrows are those: on a completed save they move between the mission list and the chapters).
- SPLIT-SCREEN: player 2 reads their own save automatically. When player 2 joins, the "Load 1P data?" question is skipped (ac4_split_force_p2 now defaults to true; false asks again), the game is asked for player 2's storage device (the request its SYSTEM scene makes when "No storage device has been selected" is answered OK) and, half a second later, the game's storage scene (singleton at 82B34CD8: user +380, target data +360, slot +9112, request +21872/+21876/+21880/+21884) is given a load request for user 1 into player 2's data (split-screen object +0x260). The game's own per-frame update carries it out: "Game data loaded." comes up (press OK), then player 2's panel is redrawn (sub_82318550) and shows their own AC and designer (GAN01-SUNSHINE-L / GA America), and player 2's SYSTEM screen shows their cash and regulations. Watched with the completed save as player 2. Player 2's newest save (slot No. 1) is loaded; the "Game data loaded." box is not auto-dismissed yet.
- The 2026-11-16 crash of the user's PC (bugcheck 0x3B) was a kernel fault inside vjoy.sys (vJoy 2.2.2.0), found by matching the dump's faulting
  module to the installed driver by size and entry point (work/crash_analysis.md); the user has disabled vJoy. Test scripts now write a
  write-through trace to work/crash_trace.log (tools/trace.ps1: pad server, every pad press, every seq.ps1 step, device snapshots).
- Test tooling, much faster menu navigation: tools/seq.ps1 runs a whole sequence of mouse steps in one process (go / hover / right /
  wheel / until / lit / shot) and waits on the game's log or on a button lighting up instead of fixed pauses. Its `title` step
  launches the game and skips the logos and the intro movie with clicks, so the title menu is up after about 7 s instead of about
  70 s; tools/mp_goto.ps1 and tools/title_goto.ps1 use it (boot to the MULTIPLAYER menu in about 23 s). The first version never
  skipped anything (it took the window focus once, before the window existed).
- SPLIT-SCREEN with the mouse (checked with a second controller pressing START): the MAP and TIME selectors keep their rectangles
  relative to the button they open from (offset in the dialog at +0x70 / +0x74), and their arrows step while a click between the
  arrows chooses; the SCHEMATICS player chooser has the same offset (13 controls). The MAP and TIME selectors were watched working
  (DESERT, COLLAPSED CITY, HUGE FAULT and back; 5 MIN, 10 MIN). The SCHEMATICS player chooser works too (hover on PLAYER 01 / PLAYER 02, click opens that player's schematics list). With a second virtual pad: START on pad 2 moves on to "Load 1P data?" (YES / NO click fine) and the PLAYER 01 / 02 screen; player 2's schematics list shows only the default TYPE-HOGIRE (the data issue already in the backlog), and that screen belongs to player 2's pad: the mouse is player 1, so a right click does not leave it, B on pad 2 does. START (the match itself) was not tried.

## 0.4.98y

- The multiplayer screens work with the mouse (watched, through tools/mp_goto.ps1 which clicks from the title to the MULTIPLAYER
  menu): title > MULTIPLAYER, "Load game progress data?" YES / NO, the save list and "Load game data?" OK, "Game data loaded." OK,
  the MULTIPLAYER menu (SYSTEM LINK, SPLIT-SCREEN, SYSTEM hover and click; Xbox Live stays greyed), SYSTEM LINK (ENTER MATCH,
  CREATE MATCH), CREATE MATCH's RULES row and OK, the SYSTEM screen from there, right click back out everywhere.
- Fixed: the error messages of the network screens ("No sessions found.") open on the prompts' own list, so the screen under them
  stayed the one the mouse worked on and its OK button could not be clicked (and a click went through to the screen below). A
  prompt that the game's own stack says is up now takes the mouse.
- Fixed: the RULES row (about 650 wide) keeps its value between two arrows in its right quarter, so a click on the left arrow
  stepped the value forward; its split is now at three quarters of the row (watched: 1 VS 1 > TEAM MATCH 4 > TEAM MATCH 8 and back).
- Not working, not the mouse: CREATE MATCH's OK runs into the game's own "failed to start the host service" panic and the game
  crashes (system link is the 0.5.0 work). SPLIT-SCREEN opens "Determine assignments for the Xbox 360 Controllers" which waits for
  START on a second controller; its CANCEL works with the mouse and returns to the MULTIPLAYER menu. The screen behind it (START,
  SCHEMATICS, ...) needs a second pad and was not tried.

## 0.4.98x

- With the pad the mission list's scroll thumb reached the bottom two rows early (the game scales the position by rows minus rows
  shown, so rows 11 to 13 of 14 all sat at the bottom). The position is now scaled by the whole span, so the thumb reaches the bottom
  on the last row and moves evenly. Watched: pad Down through all 14 rows, the thumb top went 181, 202, 226, 251, 251 ... 447 and
  only the last row is at the bottom. (Applies to every list that uses this scroll helper.)
- Test tooling: work/padserver.ps1 keeps one virtual pad connected for a whole session (it used to connect and disconnect for every
  press); tools/nav.ps1 and work/padpress.ps1 hand presses to it while it runs.
- The scroll bar only follows the selection with the pad, and no longer jitters. Before, the mouse wrote the thumb's rectangle itself every
  frame while the game kept easing it towards the selected row (two writers). Now the game does all the moving: its helper
  sub_8239B1C0(helper, rows in all, rows shown - 1, position) aims the thumb from the selected row, and while the mouse holds the view
  (wheel, hover, click) it is given the view's first row as the position (scaled the same way), once when the view or the mouse's
  selection changes (the game only re-aims when the selection changes), and the game's own easing moves the thumb. The pad's
  selection hands the bar back. Watched on the mission list: hovering tiles left the thumb at the top, the wheel eased it down and it
  held still (five shots), a hover afterwards left it, and pad Down / Up moved it with the selection.
- When the wheel stops (300 ms), the row or tile under the resting pointer is selected, as a movement of the pointer would: the
  save list, other lists and the mission list grid (0.4.98r had dropped this for lists, so the highlight stayed on the old row
  until the pointer moved). Watched on the save list (wheel with the pointer on a row: the highlight went to the row under it) and
  the mission list (ICEBREAKER DEFENSE, then SHARPSHOOTING after scrolling back).
- The MISSION LIST grid's wheel scrolls the view and leaves the selection alone, like the save list (0.4.98r): the grid's row axis
  (grid object + 0x5C: +4 selected row, +8 rows shown, +0xC rows, +0x10 first row) is the same kind of object the game asks
  sub_823891A8 about for its first row, so the same hook and scroll-thumb code serve it. Watched on the completed save: three
  notches down showed rows 3 to 6 with the selected mission (ELIMINATION) off screen and unchanged, the scroll bar followed, back up
  worked, and the tile under the pointer is selected only when the pointer moves (BARBE-BLEUE).
- The MISSION LIST's scroll bar follows the view too: its track and thumb are held by the list wrapper (scene + 0x108), not the
  mission dialog the thumb code looked in, so the thumb kept showing the highlighted row. Watched: the thumb moves with the wheel
  (selection unchanged) and back up.
- Reviewed the other wheel users: every list control (save list, schematics, part lists) already takes the same scrolling; plain
  button menus keep moving the highlight (nothing to scroll).
- PAINT's COLOR SET grid is paged (1 / 4): the wheel now turns the page instead of walking the selection tile by tile. The game
  turns a page when the selection leaves the last (or first) row, so the wheel puts the selection on that edge row with the game's
  own set-selection call and sends the step to the dialog's own handler (the menu root ignores it here); the new page opens with the
  first (or last) row selected, as it does with the pad. Watched: 1 / 4 > 2 / 4 > 3 / 4 and back to 2 / 4.

## 0.4.98w

- Re-test of 0.4.98v's key changes, and fixes: the Left / Right / shoulder / Up / Down steps go to the menu root's key handler only for
  the dialogs watched to take it (GAME OPTIONS, PAINT's edit colour, the garage pages); for the STABILIZER page and the COPY /
  SETTINGS dialogs the root says "handled" and nothing happens, so those still queue pad presses (backlog). The garage page
  arrows (LB / RB) are pad presses too (no handler turns the page). Fixed: the part picker arrows (the shoulder key message
  codes are 0x5804 / 0x5805, not the pad mask values). Watched after the fix: page arrows, STABILIZER selector arrow, row
  hover, part window and its arrow, >>TUNE hover; SETTINGS dialog: CATEGORY steps (MAIN > STOCK-A), PROTECT flips, OK and
  CANCEL hover.
- Found (completed save, not yet looked into): in SCHEMATICS the mouse does not hover or click the rows ("hit nothing", the
  dialog has no list control); the pad opens the row menu. The user's own save works.
- tools/menu_test.ps1 now stops on the mission menu by default (-System goes on to SYSTEM); the *_goto scripts no longer back out.

## 0.4.98v

- Selector rows, tab arrows and the Left / Right / shoulder steps no longer go through the virtual pad: the dialog's own message
  handler (virtual slot 7) is called at once with the key message the pad's press makes ({0x180, key}); each dialog keeps its row
  values in its own code, so there is no common value setter. PAINT's RGB / HSV / PALLET tabs are pressed directly (the press
  sets the mode), and their arrows step the row. Watched: GAME OPTIONS' MUSIC row steps left and right, PAINT tabs and arrows
  (HSV, PALLET, RGB, wrap-round). NOT re-watched after the change: the STABILIZER selector / part-window arrows and hover, the
  COPY / SETTINGS dialogs, the garage part picker arrows (they now call the handler instead of queueing keys).

- PAINT's SELECT COLOR SET grid selects and presses without the pad: the dialog holds a list object at +0x2C0 (index +0x34 =
  4 * row + column) that the game's sub_8238A280 sets, and the click is the command 0x834A sent to the menu root
  (sub_82386000, as the pad's A does). Watched, and compared with the pad: the same colour set was applied, the same page stays.

- The MISSION LIST grid selects with the game's own set-selection call instead of walking there with pad keys: the grid object
  (list + 0x138) keeps the selected index at +0x34 (3 * row + column) and sub_8238A280(grid, index) sets it; the highlight and
  the details panel follow at once (watched, six places). The click's press is still a virtual A (see the backlog).
- Clicks on buttons press them DIRECTLY now, with no virtual pad: the game's own sub_824A4D68(owner, control id) is what A does on a
  button (it sends the command 0x8036 with the owner's id; found by logging the pad's A press at sub_824A4420). Watched: ACSIS,
  ASSEMBLY and a prompt's NO from the mission menu. The mission list tile click presses directly too: the pad's A on the list reaches the menu root (the one object of class 82041E68,
  found once by scanning) as the command 0x81B1, and sub_82386000(root, 0x81B1, 0, 0, 0) sends the same (watched: "Accept this
  mission?" opened and its CANCEL closed it). Still a pad A: clicks on selector rows (Left / Right), tab arrows and the other key sites in the backlog.

- PAINT with the mouse (watched on the completed console save): the PAINT menu (COLOR, DECAL, EMBLEM, EDIT IMAGE, FINISH), the
  COLOR page's ALL / BASE / WEAPON / STABILIZER and its part list (COLOR SET, PATTERN, MAIN, SUB, ...) hover and click. On EDIT
  COLOR the RGB / HSV / PALLET tabs and their arrows work: a click on a tab only moved the focus into the sliders (A), and an
  id-0 control over each tab won the hit test; the mode is kept at dialog + 0x148 and the row wraps round, so a click steps
  the row with Left / Right by the right number; the arrows focus the row (the right trigger does that) and step once.
  The SELECT COLOR SET page (COLOR SET) works too: its tiles (four to a row, four rows) are no controls, so the pointer is matched
  to them by place and the dialog's own selection (column +0x2F8, row +0x2FC) is walked there with the pad's keys; a click
  presses A (watched: the AC took the colour set and the page went back to the part list).
  Not done: the colour sliders (Red / Green / Blue, H / S / V) and the palette grid are no controls the mouse can hit, and
  where the game keeps the row in focus was not found; DECAL, EMBLEM, EDIT IMAGE and FINISH's prompts are not tried.

## 0.4.98u

- The garage's STABILIZER and TUNE pages work with the mouse. Their buttons keep no rectangle where the other screens do, so
  hover found nothing. The game answers a rectangle request for any button (the same call it makes to move its highlight),
  and that is now the fallback for buttons with no stored rectangle: STABILIZER's rows (HEAD / TOP, HEAD / R SIDE,
  CORE / R UPPER, LEGS / R UPPER, REMOVE ALL, >>TUNE) and TUNE's eight rows plus >> FINISH hover and click at once.
  Two other things were in the way: the tracking highlight frame (an id-0 control that moves with the focus) was winning the
  hit test over the row under it and a click on it was taken for a tab selector, and after the AUTO/MANUAL popup or the
  tuning panel closed the mouse code kept working on the closed dialog (the game puts the focus back with a call that was
  not watched, and the page-type dialog was never swapped for the page's own). Now the game's set-focus call is watched
  too, and with no dialog open the page's own dialog is used.
  Watched on STABILIZER: CORE / R UPPER, REMOVE ALL, HEAD / TOP and >>TUNE lit under the pointer; on TUNE: ACQUISITION,
  PRIMAL ARMOR, SPECIAL BOOST and >> FINISH lit, CAPACITY opened the tuning panel (four rows with arrows) and a right click
  closed it, and >> FINISH took the screen to the FINISH page. BASE, WEAPON and the X window were checked again and still work.
  Not done: a click on >>TUNE does nothing for the pad either (the page arrow is the way); the SCHEMATICS list hover bug.
- The tuning panel's bars are set with the mouse: a click on a bar sets it to the step under the pointer (each bar has 50
  steps), holding the button and moving drags it, and a click on the arrow at either end steps it by one. The panel is run by
  one persistent command object (vtable 820231B0, seen in the refresh sub_822FAA68) that holds the tuning data (selected row,
  category, one byte per category and row). The mouse selects the row with the game's own row step (sub_822FB7F0) and changes
  it with the game's own step (sub_822FB8D8, delta steps), which keeps the points limit and redraws the numbers, the bar and
  the AC's stats. One more thing was in the way: the X part window's arrow zone (y 362 to 412) lay over the second bar and
  turned a click there into a Right press, so that zone is left out while the tuning panel is up.
  Watched (with 200 points given for the test, as this save has none): a click at 40% of the first bar set it to step 21
  (the bar filled to 42%, EN Output 32819 > 34197, the memory counter went 200 > 179); the arrows stepped it up and down by
  one; a drag across the third bar ran it from 11 to 50; a click at 80% of the second bar set it to 40.
  Watched again (60 points given for the test; the build was rebuilt after an earlier test round ran an old binary): a click
  at the far end of the first bar filled it to 50 (memory 10 / 60), the same click on the second bar gave only the 10 steps
  left (memory 0 / 60) and a click on the third did nothing; the left arrow gave a point back (1 / 60); in ATTACK the bars
  and a drag worked and stopped where the points ran out (0 / 60); in STEADINESS a click on the third bar set 26 steps
  (34 / 60). Three of the eight categories were watched (CAPACITY, ATTACK, STEADINESS); they run the same code.
- The "Discard tuning adjustments?" prompt (right click in the tuning panel) works with the mouse: its OK button sits in the
  part window's arrow zone (y 362 to 412, x 510 to 550), so a click on OK was taken for an arrow and pressed Right. The zone
  is left out for prompts now. Watched: right click, click on OK, back at the category list with the points restored (60 / 60).
  Not tried: the other five categories' panels.

- Clicks skip the logos and the intro movie again. A dialog left over from the boot (vtable 82041F10, found through the focus
  history) counted as an open menu during the logos, so the click handler sent the click to the menu code, which had nothing
  to click, instead of skipping. The logo and movie skips no longer depend on the "menu open" flag. Watched on a fresh launch:
  a click during the ESRB logo went through the remaining logos to the intro movie (the log shows each logo scene skipped),
  and a click in the movie went to the title screen (PRESS START BUTTON). Before the fix the same click left the ESRB logo up.

- The STABILIZER page's group selector (R FRONT, L FRONT, R REAR, ...) works with the mouse. A click on its arrows was taken
  for the shoulder buttons and turned the whole page (the right arrow took the page from STABILIZER to WEAPON), because the
  arrows are small controls with no id. The selector itself is the button with id 0x413: the mouse now focuses it and sends
  Left or Right, as the pad does. The left arrow keeps no rectangle, so that spot is picked by position.
  Watched (virtual pad as the reference, which gives R FRONT > L FRONT on Right): the right arrow went R FRONT > L FRONT >
  R REAR, the left arrow went back to R FRONT and on to R REAR; MANUAL, the rows and REMOVE ALL lit under the pointer; a hover on a row showed nothing where the pad shows the part window (see below). On TUNE, after the AUTO / MANUAL choice,
  hover and a click on ATTACK opened its panel. Note: the AUTO / MANUAL popup appears on arriving at STABILIZER and TUNE and
  has to be answered first (a click outside it does nothing, as on the pad); the bars cannot move on a save with 0 points.

- The COPY and SETTINGS dialogs (AC NAME / CATEGORY / PROTECT / OK / CANCEL) work with the mouse. CATEGORY is a narrower
  selector than the others, so a click pressed it (A) instead of stepping it: ids 0x1399 and 0x139A now step by half, like
  the wide rows. Hover on OK and CANCEL moves the game's focus with keys (a focus call does not take there; OK and CANCEL
  sit side by side, so Left / Right between them). A row without the 0x20 flag cannot take the focus (COPY's PROTECT, and
  SETTINGS' CATEGORY while PROTECT is on): the pointer leaves it alone, and a click on it does nothing. SETTINGS' PROTECT
  does take it and flips ON / OFF. The host's keyboard window for AC NAME takes its clicks (ImGui's WantCaptureMouse), so its
  OK / Cancel can be clicked. After COPY closes, the screen behind it takes the pointer at once. Watched on screen; also
  watched: SCHEMATICS (category arrows, row hover, the LOAD / COPY / DELETE / SETTINGS menu), "Load this schematic?", PAINT's
  "No paint data found" (CANCEL, then OK), the test stage's pause menu (CONTINUE / RESTART / TARGET SETTINGS / QUIT TEST and
  their prompts, right click backs out), the BOOSTER rows and part window arrows, all eight TUNE categories on hover, and the
  pointer on a 1100x900 and a 1800x700 window.
- Tested with a completed save (a console save from the Xbox 360 hard drive backup, unpacked with the new
  tools/stfs_extract.py and put in place for the test only; the user's own save was backed up and put back): TUNE with FRS
  points (309): bars of CAPACITY (clicks set the bars, the points count 8 > 32 > 66 followed), ACQUISITION, PRIMAL ARMOR, BOOST,
  SPECIAL BOOST, MOBILITY and STEADINESS all moved by a click (watched, values in red / blue changing), "Discard tuning
  adjustments?" OK.
- The MISSION LIST grid (picture tiles with RANK, three to a row, the first row holding one) works with the mouse. The tiles are
  no controls, so the pointer is matched to them by place; the game keeps the selection in the list object (column, row and
  first row on show), and the pointer moves it with the pad's own keys until it sits on the tile under it (columns first when
  going up, since the first row has one tile only; a tile that is not there is given up after a few tries). A click then sends
  A: "Accept this mission?" opened and right click backed out. Watched: hover on six places (up and down, first tile, the short
  last row), the click, the wheel moving the selection by rows, and the old CURRENT MISSION screen of a new save still works.
- After AUTO / MANUAL on TUNE the popup (a stale dialog) kept the pointer, so the categories did nothing; an answered popup is
  now forgotten.
- Not watched: bars of the other TUNE categories (0 FRS points), PAINT beyond the "no paint data" question (creating it
  would write a file), mission list rows past the first (this save has one mission), the multiplayer lobby (no system link
  yet), SETTINGS' CATEGORY while PROTECT is on, and one crash seen once on confirming "Terminate the test?" with the mouse
  (not seen again in four tries, nor with the pad; the log is kept as work/crash1.log).

- STABILIZER, more watched: the group selector arrows (R FRONT > L FRONT > L REAR and back), hover on the selector, REMOVE ALL
  and >>TUNE (a long jump takes about a second, one key per row), a click on the part window's picture picks the option (A on
  the pad: "EQUIPPED", weight committed) and it is still there after leaving the page and coming back, REMOVE ALL's
  "Unequip all stabilizers?" (CANCEL keeps, OK removes: weight 15199 > 15139), a click on >>TUNE opens TUNE. Fix: after a
  flip or a prompt the mouse worked on the part window's own dialog (82044A98) and row clicks hit nothing; it now keeps to
  the page's dialog (82044628).

- The STABILIZER rows open their part window with the mouse, and its arrows flip through the options. With the pad, moving to
  a row (HEAD / TOP, CORE / R UPPER, ...) shows a window at the bottom (REMOVE, or the stabilizer's picture, weight, EN
  cost and rectification) with arrows, and Left / Right on the row flip through the stabilizers owned (GAN01-SS-CUSO,
  03-ALIYA/CUS1, ...), the AC's numbers updating. The mouse only called the game's focus function, which skips the key
  handling that makes the window, so nothing showed. On this page the pointer now moves the focus with the Up and Down keys,
  one per row passed, and a click on the window's left or right arrow sends Left / Right. (I first wrote that the options
  did not exist in this save: wrong, I had pressed A, which does nothing there; it was the arrows that flip them.)
  Watched: hover on CORE / R UPPER opened the window (REMOVE), the right arrow showed GAN01-SS-CUSO (the numbers went red:
  weight 15194 > 15199) and then 03-ALIYA/CUS1, the left arrow went back to GAN01-SS-CUSO; hover on LEGS / R UPPER showed
  its own window. Not tried: the selector row above, REMOVE ALL and >>TUNE with the new hover, and keeping a chosen part
  after leaving the page.

## 0.4.98t

- The garage's part window (X: SELL and DISPLAY) works with the mouse. 0.4.98s sent the mouse to the assembly page underneath
  whenever a window sat on top of it, so a click on this window went to the page behind. And even on the right window the
  hover did nothing: the game's focus-by-id takes the first control with that id, and this window holds several controls
  with the same id, the first one not the visible button, so the focus never moved (a click then pressed SELL, which only
  got as far as the game's own "Sell this part?" question; nothing was sold). Now the mouse hands the game the exact control
  under the pointer (the dialogs' own set-focus function, which the pad's direction keys end in too), and a window with
  buttons of its own keeps the mouse to itself. Watched: hovering DISPLAY lit DISPLAY, clicking it gave the game's own
  "Currently equipped parts cannot be hidden" message, hovering SELL lit SELL again, a right click closed the window.
  The part window's two arrows (previous / next part) are clickable too (the log shows them; only one part is owned here,
  so the picture did not change).
- A left click on a message with no button of its own ("Cannot change settings on Company standard AC schematics.") now closes
  it, as A does (it used to need a right click). A prompt that has buttons ignores clicks on empty space, as before.
  Watched: the "Open tutorial?" prompt stayed up when I clicked next to its buttons; the SETTINGS message closed on a click.
  Still open: hovering the SCHEMATICS list's row selects a row below it.
- tools/mouse_test.ps1: `-Click x1` (the first side button, X).

## 0.4.98s

- The assembly screen's mouse control works on the BOOSTER and WEAPON pages too, not only BASE, and the selection now follows
  the pointer at once instead of pressing Up and Down to catch up. The slot rows of the BASE, BOOSTER and WEAPON pages are
  real buttons (ids 1000 and up, and the ">>NEXT PAGE" row 1050) in a dialog of their own (one per page, reached through
  the garage scene's page table: the scene object has the current page number at +0xAA0 and the page objects after it, and
  each page object points to its dialog at +4). The mouse works on that dialog, so hover uses the game's own focus call,
  as on every other screen, and a click presses A. (Found by watching which function writes the screen's selected slot
  when Down is pressed: the game moves the focus by direction, and the screen's command handler follows the focus.)
  Before that, the code needed the screen's two selection numbers to be equal, which is only true on BASE, which is why
  only BASE worked. The arrows beside the page's name turn the page like LB and RB, and the part picker's arrows work
  while the picker has the focus. Watched on all three pages with half a second between pointer moves: R BACK, L BACK,
  L HANGAR, the >>STABILIZER row and R ARM on WEAPON, SIDE and the >>WEAPON row on BOOSTER, and GENERATOR, CORE and the
  >>BOOSTER row on BASE each lit up, with the part picker and the stats following (R BACK showed the Plasma Cannon);
  the picker arrow changed R ARM's preview from the Laser Blade to the Machine Gun; clicking a slot pressed it (on R ARM
  the game's own "This part is currently equipped" prompt).
  Not covered yet: the STABILIZER, TUNE and FINISH pages, and the page dots in the header.
- tools/mouse_test.ps1: `-Click middle` (the Y button).

## 0.4.98r

- The wheel over a scrolling list (the save slots, the schematics) only scrolls the view now: the highlighted row stays
  where it is (it can scroll out of sight), and only the mouse or the pad select. The list stops at the first and last
  rows instead of wrapping round, and the row under a resting pointer is no longer picked when the wheel stops. Watched
  on the 30-slot load screen: 10 notches moved the view to No. 11 with nothing lit, the bottom stopped at No. 28 to 30,
  and back at the top No. 2 was still the lit row.
  The scroll bar's thumb follows the view while the wheel scrolls (the game puts it by the selected row, and eases it there
  every frame, so the wheel writes the thumb's place and corrects for what the game leaves, frame by frame). Watched: the
  thumb is at the top, partway down, and at the very bottom to match the view, and hovering No. 28, No. 30 and (after
  scrolling back up) No. 20 selected each of them.

## 0.4.98q

- The logo skip is a setting in the settings file only (nothing in the menus): `ac4_skip_logos = false` turns it off.
  On by default for now (the final release is to default to off, see the ROADMAP). Checked by watching screenshots of a
  real run: with it off a click during the first logo (the rating one) did nothing; with it on the logo was gone within
  half a second.

## 0.4.98p

- Fix: the logos before the intro movie really skip now. 0.4.98o only told each logo to start its normal fade-out, so a
  click gained next to nothing (the timings it quoted were wrong: a run with no clicks also reaches the movie at about
  9 s). Now, while the logos are being skipped, the game's scene switcher (sub_822F30C8) is given no fade-out and no
  fade-in, so the logo goes at once. Checked by watching screenshots of a real run: a click at 3.0 s while the rating logo
  was showing, the logo was gone by 3.5 s and the intro movie was fading in by 4.0 s (about 9 s with no click).

## 0.4.98o

- Fix: 0.4.98n claimed the logos before the intro movie could be skipped with a click, but they were not (the intro only came
  a little sooner). The logos (FROM, SEGA, the publisher's, the rating's) are scenes whose message handler takes START only
  after the logo has faded in, and START as a pad bit was not what it listens to in time. Now a click during the logos hands
  START straight to the current logo scene's own handler (from its per-frame method, sub_8234A4E0), and keeps doing so for
  each following logo, so one click skips all of them. Tested on a fresh launch: one click at 3.2 s opened the intro movie at
  8.6 s (13.7 s with no input); a click for the movie and one for PRESS START got to the title menu. What is left (about
  1 to 2 s per logo) is the game loading and fading in each one.

## 0.4.98n – 2026-11-14

- The logos before the intro movie (SEGA, ...) are skippable with a click too. They are game scenes, not movies, and START
  skips each of them; a click now sends START until the title scene has first been created (so only the logos and the
  intro movie are affected, never gameplay). A run of clicks went from the logos through the intro movie to PRESS START.

## 0.4.98m – 2026-11-14

- Fix: the mission menu's pane switch (0.4.98l) did not work on a fresh launch: the scene object was looked up only near the
  dialog, but it lives much further away in the heap, so the mouse never found it, the focus stayed in the mission list,
  and a click on SCHEMATICS/ACSIS/SYSTEM opened the mission prompt instead. The whole heap is searched (16-byte steps, once
  per dialog, until found), and a stale scene (the menu was left and re-entered) is looked up again.
- tools/menu_test.ps1 -StopAtMission stops on the mission menu straight after loading the save.

## 0.4.98l – 2026-11-14

- Mission menu: moving between the buttons and the mission list no longer uses pad presses. The menu's scene object keeps
  which pane has the input (+0x11C: 1 the buttons, 0 the list) and switches it with sub_823A6240(scene, 0 = list / 1 =
  buttons), which is what the game runs for Left and Right; the mouse calls that directly. The transition is now instant
  (before: Up, Up, Left with half-second pauses). The scene is found as the object whose +0x110 is the mission dialog.

## 0.4.98k – 2026-11-14

- Fix: a click on the PRESS START screen did nothing on a fresh boot (it only worked after backing out of a menu; 0.4.98i and
  0.4.98j shipped with that). The screen is now recognised from the title scene's state (0), not from a dialog.
- Mission menu: hovering the FIRST STRIKE row (the mission list) moves the focus into the list, and a click does that and
  presses A (the game's "Accept the mission?" prompt, which has OK/CANCEL buttons that already took the mouse). The list is
  not made of controls, so its row is a hotspot (x 703 to 993, y 190 to 255); the focus gets into it with the pad's own
  presses: from SCHEMATICS Left, from ACSIS Up then Left, from SYSTEM Up, Up, Left, with pauses so the focus animation can
  finish. Only one mission row is available in the test save, so rows below it and the wheel are not done.

## 0.4.98j – 2026-11-14

- A mouse click skips a full-screen movie (the intro, cutscenes), as START does. Tested on the intro: the click closed
  opening.wmv and the title movie started.

## 0.4.98i – 2026-11-14

- Title menu: hover highlights NEW GAME / LOAD GAME / MULTIPLAYER, a click presses it, the wheel steps through it, and a
  click on the PRESS START BUTTON screen presses START. (The title menu is a dialog of three buttons, ids 1F4 to 1F6,
  with an id-less highlight frame that is skipped when hit-testing; the buttons keep no rectangle, so one is made from
  the frame's size: x 547 to 737, 50 tall from y 460 + 50 per entry.)
- tools/title_goto.ps1 boots to the title menu.

## 0.4.98h – 2026-11-14

- When the wheel has stopped (0.3 s, presses done), the mouse position is checked again and whatever the pointer rests on
  is selected (lists and ordinary menu buttons), so the highlight follows the pointer after scrolling.

## 0.4.98g – 2026-11-14

- Lists: hover works after scrolling a long way (it died after about three rows scrolled, because the list's first-cell
  rectangle stops being a usable row position). The pointer now uses the row grid remembered from when the list is
  unscrolled.
- After a wheel turn, the next pointer movement (even a few pixels) selects the row under the pointer; the row under a
  resting pointer still is not selected just because the wheel moved the selection.

## 0.4.98f – 2026-11-14

- Scrolling lists (save slots, schematics, ...) now scroll only when the selection moves past the rows shown, for
  the pad, the wheel and the mouse (the game kept the selected row centred, so every press scrolled). A hook on the
  game's "which row should be first" calculation (sub_823891A8) does this.
- With that, the mouse just sets the selected row: hover and click select any shown row with no scrolling, and
  sweeping the pointer across the rows no longer moves the list. The earlier pinning and rectangle snapping are gone.
- The pointer maps to the rows as drawn in a scrolled list (the list's first cell is row 0 of the whole list, so the
  first row shown is taken off).

## 0.4.98e – 2026-11-14

- Save-slot lists (LOAD/SAVE/DELETE GAME): the wheel scrolls them and stops when you stop (no backlog of presses).
  Hovering or clicking any of the three visible rows selects it without scrolling the list: the pointer sets the
  selected row directly, holds the list's scroll words, and snaps the row rectangles to the row grid so the game's
  edge-row shift does not move the list. Hover only selects after a real pointer move (not when rows slide under
  a resting pointer).
- tools/load_goto.ps1 boots to the LOAD GAME screen without the virtual pad.
- Known: a faint ghost of the next row can show beyond the panel when an edge row is selected (the game's own fade).

## 0.4.98d – 2026-11-14

- Garage (ASSEMBLY) screen: hovering a slot (HEAD, CORE, ARMS, LEGS, FCS, GENERATOR) selects it, a click presses it,
  and the part picker's left and right arrows change the part. Not done: the BOOSTER sub-rows, and the arrows
  could not be seen changing a part because the test save owns one part per slot.
- tools/garage_goto.ps1 drives the mouse from boot to the assembly screen in about 23 s (one process, waits on the
  log, not fixed sleeps).

## 0.4.98c – 2026-11-14

- The SCHEMATICS category selector ("< ALL >") works with the mouse: left half is LB, right half RB.
- A big id-less panel could be taken for a slider; panels and frames are now ignored.
- Still not done: the mission list on the mission menu (its selection is not in the menu's dialog, so the mouse
  cannot tell which row is current), the title menu, and the garage part lists.

## 0.4.98b – 2026-11-14 (toward 0.4.99, the mouse menus)

- Sliders: press on the bar and the slider goes to the pointer (drag to keep it following). The game's own
  slider-fill call is hooked to read the slider's value, so the steering checks each step against the result.
  The arrows at the ends still step once.
- Lists (save slots, schematics): hovering a row selects it, a click presses it, the wheel moves and scrolls.
- The mission menu (SCHEMATICS, ACSIS, SYSTEM), the ACSIS menu and the prompts (OK/CANCEL, YES/NO) work with the
  mouse. Stale entries in the dialog lists no longer capture the mouse.
- Middle click is Y, the mouse's back button is X and its forward button is START. On the keyboard screen the
  group selector steps with a click on its left or right half.
- Not done: the title screen's menu (NEW GAME / LOAD GAME / MULTIPLAYER is not a dialog, and its selection is
  not readable), the SCHEMATICS category tabs, and screens not yet checked (garage part lists, mission briefing,
  results, multiplayer lobby screens).

## 0.4.98a – 2026-11-14

(First part of the mouse menus; 0.4.99 is for when they are complete.)

The menus can be used with the mouse.

- Hover a button or row to select it, left click to press it (on a selector or slider row the right half steps up
  and the left half steps down), the wheel moves up and down, right click goes back. It works in the game's own
  menus, the yes/no prompts, and the screens added in this port. Turn it off with `ac4_mouse_menus=false`.
- How: the game's dialogs keep each control's rectangle, so the mouse position is converted to the menu's
  1280 x 720 space and the game's own focus call is used for hover. Clicks are fed to the game as pad button
  presses on player 1's pad (the game builds its own messages), which is what makes repeated clicks safe. An
  earlier attempt that called the dialog's message handler directly crashed on the second click.
- While a menu is open the mouse pointer is free (not locked for looking around).
- Not covered: the save-slot lists (DELETE/LOAD/SAVE GAME) do not react to hover or click on a slot; the wheel,
  right click and keys still work there. Sliders can be stepped, not dragged.

## 0.4.98 – 2026-11-14

SYSTEM LINK no longer freezes the game.

- Choosing SYSTEM LINK in the multiplayer menu hung the whole game (0 FPS). A stack dump of the hung
  process showed the cause: the game's network thread was blocked in `recvfrom` (a socket with nothing to read)
  while holding the network lock the main thread needed. On the console `WSAEventSelect` also puts the socket
  in non-blocking mode; the SDK's `WSAEventSelect` is an empty stub, so the sockets stayed blocking. The game's
  `WSAEventSelect` wrapper (`sub_82960678`) now sets non-blocking mode (and reports success), and the network
  thread's zero-timeout polling sleeps 2 ms instead of spinning.
- Now SYSTEM LINK opens (ENTER MATCH, CREATE MATCH). ENTER MATCH answers "No sessions found" (there is no other
  console), CREATE MATCH opens its rules screen, B goes back. About a quarter of a core is used on that screen.
- New `tools\stack_dump.ps1` prints the call stack of every thread of a hung ac4.exe (the game's recompiled
  functions show up as sub_XXXXXXXX) using dbghelp and the build's PDB. New `tools\mp_test.ps1` boots with two
  virtual pads and drives the multiplayer menus; `mp` gets from the title screen to the multiplayer menu in about
  12 seconds by pressing each button only when it is shown highlighted.

## 0.4.97 – 2026-11-14

Split-screen tracing (no behaviour change).

- `ac4_log_users` now logs every save-file open (name, type, flags, result) and the split-screen's own
  decisions (which controller has a user, whether the "Load 1P data?" flag is set), and `ac4_signin_state`
  (default 1) can report state 2 for players 2 to 4 for experiments. Findings and what is still open are
  in the ROADMAP (Player 2's own data in split-screen; SYSTEM LINK freezing the game).

## 0.4.96 – 2026-11-13

Players 2 to 4 on by default.

- `ac4_local_profiles` is now on by default: START from a pad in any slot starts the game, and
  each slot has its own save profile (player 1's folder is unchanged; the others use
  `B13EBABEBABEBABF`, `...BAC0`, `...BAC1` next to it). Set `ac4_local_profiles = false` in
  `ac4.toml` to go back to one profile.
- Tested with virtual pads: player 2 started a new game from the title screen (first-run
  settings, pilot name, schematic choice, opening movie, first mission load, mission menu),
  saved to No. 1, and LOAD GAME then shows that save for player 2 and your save for player 1.
  Player 1's folder was not touched. The multiplayer menu opens and loads a player's own save.
- Not yet tested: player 4 on screen, and SPLIT-SCREEN (the multiplayer menu did not react to
  the pad, with the setting off as well).

## 0.4.95 – 2026-11-13

Players 2 to 4: sign-in and separate save profiles (off by default, `ac4_local_profiles`).

- The game treats the first pad to press START as player 1 but keeps using that pad's Xbox
  slot (1 to 4) for the profile and saves. The SDK only has a profile for player 1, so START
  from a pad in any other slot asked to sign in and never reached the menu (tested with
  virtual pads in slots 2, 3 and 4).
- New setting `ac4_local_profiles` (default off while it is tested): players 2 to 4 count as
  signed in, so START from any pad starts the game, and each of them gets their own save
  profile. The save-data calls (create, enumerate, delete, get creator) see the asking
  player's profile ID for the length of the call: player 1 keeps the SDK's
  (`B13EBABEBABEBABE`), the others get the next numbers, so their saves live in their own
  folders next to player 1's under `Saved Games\Armored Core 4`.
- Checked: with it on, player 1 still sees its save on LOAD GAME and players 2 and 3 see
  none (the game's first-run "Select game settings" screen). Not yet tested: creating and
  loading a save as player 2, player 4 on screen, and the multiplayer menu.
- New `ac4_log_users` logs which player numbers the game asks the sign-in, save-data and
  input calls about (testing).

## 0.4.94 – 2026-11-13

A keyboard layout made for this game, and Mouse Look off by default.

- **New standard keys**, named after the game's own action on each pad button (CUSTOM A):
  WASD move; F lock on (L3); V or middle mouse reset view (R3); right mouse right weapon
  (A, also Enter); left mouse left weapon (X); R or Backspace shoulder weapon (B); X over
  boost (Y); Space boost (LT); C quick boost (RT); Q and E switch left and right weapon
  (LB, RB); arrow keys D-pad; Esc or P pause (Start); Tab Back. A key still on the SDK's
  own default gets the new standard at start-up; one you changed is left alone. DEFAULT on
  the keyboard screen restores them.
- Enter counts as Start until the title screen has been passed, then is Confirm.
- The key column lists every key bound to an input ("RMB / ENTER") instead of "RMB +1".
- Rows are labelled with the game's action ("A: Right Weapon").
- **Mouse Look is off by default** (`ac4_mouse_look`); the arrow keys aim until it is turned on.

## 0.4.93 – 2026-11-13

Mouse look done properly, and the keyboard screen shows the keyboard's own keys.

- **Our own mouse device** (`ac4_mouse_look.cpp`). The SDK turned the mouse into the right
  stick with one formula (movement x sensitivity x 200, each axis cut off on its own).
  Three things were wrong with that: the movement per poll depends on the frame rate;
  small movements fell inside the game's stick dead zone and did nothing, which is why
  even the top speed felt very slow; and a fast flick lost its angle. The new device
  measures the movement against time (the same speed at 60 and 120 fps), adds the dead
  zone back onto any movement, and cuts the stick vector off as a circle, so the angle
  survives a hard flick. The SDK still handles the keys, the mouse capture and the
  cursor; its own mouse stick is switched off (`mnk_sensitivity` is forced to 0).
  Verified by injecting mouse movement and logging the stick values (`ac4_log_mouse`).
- **MOUSE SPEED** (CONTROL OPTIONS) is now the horizontal speed, saved as
  `ac4_mouse_speed` (default 12x): 1x to 60x, and a new MAX step, where any movement
  turns at full speed at the angle the mouse moved. The old `mnk_sensitivity` setting is
  no longer used.
- **MOUSE group** on KEYBOARD CONFIGURATION: VERTICAL SPEED (0.5X to 3X of horizontal,
  `ac4_mouse_vertical`) and DEAD ZONE FIX (OFF, LOW, MEDIUM, HIGH, `ac4_mouse_deadzone`;
  MEDIUM is 0.27 of the stick range, a guess at the game's dead zone to be tuned).
- **MOUSE LOOK** (CAMERA group, new first row): turns mouse aiming on or off. While on,
  the four right stick direction rows show MOUSE and cannot be changed, and OK saves them
  as unassigned; Right Stick Press stays mappable. Turning it off gives back the
  standard keys. The mouse only aims when INPUT DEVICE is KEYBOARD or KEY + CON and
  MOUSE LOOK is on (`ac4_mouse_look`, default on). MOUSE SPEED does nothing while it is off.
- The right panel of KEYBOARD CONFIGURATION lists the keyboard keys that do each thing
  (ENTER, ESC, the two group keys, the two navigation keys, the A key), read from your
  current bindings, instead of controller buttons.
- Fixed: pressing X on the keyboard screen began a key change. X is bound to Start by
  default; while the screen is open Enter is now the only Start key (restored on leaving,
  and OK no longer undoes a Start key you changed).
- `tools\screen_test.ps1` now sets INPUT DEVICE to CONTROLLER itself before it starts.
- Decision (ROADMAP): the mouse stays a stick. Setting the camera directly would skip the
  turn limit that depends on the AC's parts, which is unfair.

## 0.4.92 – 2026-11-13

CONTROL OPTIONS no longer goes dead after a trip into CONTROLLER CONFIGURATION.

- Fixed: after opening the game's own CONTROLLER CONFIGURATION screen and backing
  out, INPUT DEVICE and MOUSE SPEED could no longer be saved. The game sends a back
  command (and several repeats of it) with nothing to say which screen it belongs to,
  and CONTROL OPTIONS took the other screen's back command as its own and shut itself
  off. A trip into that screen is now tracked, so its back command, its OK or DEFAULT,
  and the repeats are not taken for CONTROL OPTIONS' own. (0.4.91 had fixed the same
  thing for the KEYBOARD CONFIGURATION screen only.)
- New test `tools\screen_test.ps1`: goes into each screen we added items to and back
  out, then checks that the keyboard screen still opens and that CONTROL OPTIONS still
  saves a change to INPUT DEVICE (read from the game log and `ac4.toml`, not by eye).
  Covers the keyboard and controller configuration screens, the key guide popup,
  GAME OPTIONS, REGULATIONS, SAVE, LOAD, DELETE, VIDEO OPTIONS (back, abandon, OK)
  and the two quit prompts. All 17 trips pass. The settings file is put back
  afterwards. Needs the virtual pad (see 0.4.91), so a real controller in slot 0
  must be switched off.

## 0.4.91 – 2026-11-13

Keyboard and mouse in CONTROL OPTIONS, and a KEYBOARD CONFIGURATION screen.

- **INPUT DEVICE** (new row on CONTROL OPTIONS): CONTROLLER, KEYBOARD or
  KEY + CON. KEYBOARD uses the keyboard and mouse only and ignores pads, live
  and with no restart (a device assignment that feeds player 1 from the
  keyboard emulation alone, switched by `ac4_keyboard_only`). KEY + CON uses
  everything together. The mouse aims whenever the keyboard is on.
- **MOUSE SPEED** (new slider): 0.25x to 5x; it only changes while the keyboard
  is on. OK saves `mnk_mode`, `mnk_mouse`, `mnk_sensitivity` and
  `ac4_keyboard_only` to `ac4.toml`; B drops the changes and DEFAULT goes back to
  CONTROLLER.
- **KEYBOARD CONFIGURATION** (new button beside CONTROLLER CONFIGURATION): a
  screen built on the game's own KEY CONFIGURATION layout, for the keyboard keys
  of the emulated pad. Groups MOVE, CAMERA, BUTTONS, TRIGGERS, D-PAD and
  SYSTEM, changed with LB and RB; each group shows only the rows it has. Enter
  (Start) changes the key under the cursor (press the new key, Esc cancels),
  OK saves the `keybind_*` settings, DEFAULT restores the standard keys and B
  leaves without keeping changes. The keyboard works inside this screen even
  when INPUT DEVICE is CONTROLLER, and goes back to the setting when it closes.
- KEY CONFIGURATION is now called CONTROLLER CONFIGURATION, on the button and in
  the game's own screen title.
- Fixed: leaving the keyboard screen no longer switches CONTROL OPTIONS off (the
  game repeats a command, and the repeats of the back command reached the
  screen underneath).
- Test tools: the scripts now drive the game with a virtual Xbox pad
  (ViGEmBus, installed with `winget install ViGEm.ViGEmBus`, plus the
  Nefarius.ViGEm.Client DLL in `work\vigem`), so they no longer take the keyboard
  focus. They navigate by a measured map of the menus (`tools\menu_map.ps1`,
  measured with `tools\menu_crawl.ps1`) and wait for log lines instead of fixed
  times. A real controller in slot 0 has to be switched off while they run.

## 0.4.8 – 2026-11-12

Controller kept when the window loses focus.

- The SDK stops reading the controller whenever the game window is not the
  active window. It now keeps reading it (`ac4_background_input`, on by
  default), so the pad still works after you click another window.
- This only works with the XInput backend, for Xbox-style pads: set
  `input_backend = "xinput"` in `ac4.toml`. The default SDL backend also
  clears its pads in its own focus handler, which cannot be reached from the
  game's code, so pads on it still stop when the window loses focus. Tested
  with an Xbox pad. The default backend is unchanged because XInput does not
  see other kinds of pad.

## 0.4.7 – 2026-11-12

CHANGE STORAGE removed from SAVE, LOAD and DELETE.

- The CHANGE STORAGE key hint is gone from the top right of the SAVE GAME,
  LOAD GAME and DELETE GAME screens (the 0.3.2 fix only covered one place the
  game draws it). The two hint texts are blanked in the shared layout.
- The X button is hidden from the game while one of those screens is on top,
  so it no longer sends the storage request. The path to the device selector is
  untouched; `ac4_block_change_storage = false` turns the mask off.
- New developer switch `--ac4_log_commands=true` logs the menu commands the game
  receives. Findings about the storage request are in the roadmap notes.

## 0.4.6 – 2026-11-12

Warn before abandoning changes.

- Pressing B on VIDEO OPTIONS after changing a setting now asks "You have
  changed some settings. Leaving now will abandon those changes. Leave
  anyway?" in the game's own prompt style. OK puts every setting back and
  leaves; CANCEL stays on the screen with the changes in place. With nothing
  changed (or changes put back), B leaves at once.

## 0.4.5 – 2026-11-12

Restart prompt.

- Pressing OK in VIDEO OPTIONS after changing RENDER SCALE, ANTI-ALIASING or
  FRAME RATE (the settings the game only reads at start-up) now asks "Some of
  these changes need the game to restart to take effect. Any unsaved game data
  will be lost. Restart now?" in the game's own prompt style. OK closes the
  game and starts it again a few seconds later with the same arguments;
  CANCEL keeps the saved settings for the next launch.
- The settings are compared with what the game started with, so cancelling
  and pressing OK again asks again, and changing a live setting never asks.

## 0.4.4 – 2026-11-12

VIDEO OPTIONS text fixes.

- The RENDER SCALE and FRAME RATE descriptions are shortened to two lines;
  their third line ran over the OK and DEFAULT buttons. FRAME RATE no longer
  says videos may run slower (they have been held to 60 since 0.4.2).
- Checked by comparing screenshots: ANTI-ALIASING does not take effect until
  the game is restarted. RENDER SCALE is marked restart-only by the SDK and
  the warning stays.
- Test tooling: `tools/drive.ps1 -Full` saves full-size screenshots,
  `tools/shot_diff.ps1` compares two of them pixel by pixel, and
  `tools/menu_test.ps1 -GameArgs` passes a game setting at launch.

## 0.4.3 – 2026-11-12

System menu animation.

- VIDEO OPTIONS and QUIT TO DESKTOP now fade in with the rest of the System
  menu instead of appearing at once. The menu's fade-in is a scenario in the
  layout that lists animated objects by name; the added rows now get a copy of
  their original row's entries.

## 0.4.2 – 2026-11-12

Frame rate only in missions.

- A higher FRAME RATE now applies only during missions. Menus and videos are
  held to 60 frames a second, which also stops videos dropping well below 60
  at high rates. The SDK reads the refresh rate once at start-up, so the game
  runs at the chosen rate and is paced down to 60 outside missions by waiting
  between frames in its swap routine.

## 0.4.1 – 2026-11-12

Frame rate.

- New FRAME RATE row in VIDEO OPTIONS: 60 (the original rate) up to the
  fastest refresh rate the display supports (90, 100, 120, 144, 165, 180, 200,
  240). It sets the SDK's `video_mode_refresh_rate`, which applies at start-up.
  Checked at 120: the game keeps its normal speed, so a higher rate is just
  smoother. Videos play more slowly than the rest of the game at high rates
  (about 45 frames a second at 120).
- VIDEO OPTIONS now has eleven rows; OK and DEFAULT moved down to make room.

## 0.4.0 – 2026-11-12

Graphical enhancements begin: field of view.

- New FIELD OF VIEW row in VIDEO OPTIONS: GAME DEFAULT, 110%, 120%, 130% or
  140% of the game's own vertical field of view, applied during missions only
  (`ac4_fov_percent`). The garage and videos are unchanged.
- The game re-applies a camera's field of view whenever its viewport changes,
  so each camera's original value is remembered and scaled once; lock-on
  markers stay on their targets at every setting.
- Checked: ultrawide gameplay needed no HUD changes. The 3D view widens
  correctly and the HUD and lock-on markers sit where they should.
- VIDEO OPTIONS now has ten rows; OK and DEFAULT moved down to make room.

## 0.3.3 – 2026-11-12

Performance overlay.

- New PERFORMANCE OVERLAY row in VIDEO OPTIONS: OFF, FPS, DETAILED or DEBUG.
  FPS shows the game's own frame rate (counted from its frame swap) in the
  top-left corner; DETAILED adds the display's frame rate and frame time;
  DEBUG shows the SDK's F3 developer panel instead. Only one shows at a time.
  FPS and DETAILED are remembered (`ac4_perf_overlay`); DEBUG starts off.
- VIDEO OPTIONS rows are now packed 38 pixels apart to fit nine rows.

## 0.3.2 – 2026-11-12

Storage device options removed.

- GAME OPTIONS no longer has CHANGE SCHEMATIC DATA STORAGE and CHANGE PAINT
  DATA STORAGE (a PC has one storage device). The buttons, their frames and
  icons are removed from the layout, and OK / DEFAULT wrap to the last sound
  row instead.
- The CHANGE STORAGE key hint on the save and load screens is hidden.
- The menu patcher now handles any menu bundle, including small ones that keep
  their files in the index part.

## 0.3.1 – 2026-11-12

Fuller VIDEO OPTIONS.

- VIDEO OPTIONS now has eight settings: display mode (borderless, fullscreen,
  windowed), resolution (listed from the display), aspect ratio, render scale
  (1X to 4X), anti-aliasing, texture filtering, VSync and variable refresh.
  Automatic choices show what they resolve to, such as `AUTO (3440X1440)`.
  Render scale and anti-aliasing are marked as taking effect after a restart,
  which is what the SDK declares for them.
- One press of left or right now changes a setting once; presses are ignored
  briefly after each change, since a stall was being read as a held direction.
- The 16:9 menu shape is now re-applied continuously, so a resolution change
  no longer leaves the menus stretched.
- Choosing a resolution equal to the display (such as 3440X1440) no longer stretches the menus. The chosen size is saved as `ac4_window_width` / `ac4_window_height` instead of the SDK's window settings, which override the picture shape.
- New developer switch `--ac4_list_settings=true` writes every available
  setting to `settings_list.txt` in the player data folder.

## 0.3.0 – 2026-11-11

Settings and quitting from the game's own System menu.

- New: QUIT TO DESKTOP in the game's own System menu, below QUIT GAME. It is a
  real menu row (the game draws and navigates it); selecting it closes the
  game the same way F10 does. The row is added by patching the System menu
  layout into the cache folder at launch; the game folder is not touched.
- Menus are shown in 16:9 with bars at the sides, like the videos. Only
  gameplay uses the wider picture, and ASPECT RATIO in VIDEO OPTIONS now sets
  the shape for missions only.
- QUIT GAME in the System menu is now labelled QUIT TO TITLE.
- QUIT TO DESKTOP asks for confirmation first, with the game's own yes/no
  prompt, like QUIT TO TITLE. F10 still quits immediately.
- New: VIDEO OPTIONS in the System menu, under GAME OPTIONS. It opens a native
  screen (built from the game's Regulations dialog) with five settings:
  display mode, aspect ratio, render scale, anti-aliasing and vsync. Left and
  right change the focused setting and the change shows straight away; OK
  saves, B puts everything back, DEFAULT restores the standard values.
  Render scale is described as needing a restart; whether it applies live
  has not been tested.
- Saving from VIDEO OPTIONS updates only those five lines of `ac4.toml` and
  leaves the rest of the file, comments included, as it was.

- Fixed (regression in 0.2.3): the controller mapping list has an entry for
  the vJoy virtual joystick, which then took player slot 1 and pushed the real
  pad to player 2, so the game asked for an Xbox Live sign-in and showed no
  saves. vJoy is now ignored.

## 0.2.3 – 2026-11-11

- The community controller mapping list (`gamecontrollerdb.txt`, 575 Windows
  mappings) is downloaded to the Saved Games folder on first launch, alongside
  the regulation check, so less common pads are recognised. It is read when
  input starts, so a fresh copy is used from the next launch. Turn it off with
  `ac4_auto_controller_db`; point at your own file with `hid_mappings_file`.

## 0.2.2 – 2026-11-11

Backlog clean-up.

- A settings file saved with backslash paths (`log_file = "C:\Users\..."`),
  which made the whole file unreadable, is repaired at launch: such paths are
  rewritten with forward slashes before the file is loaded.
- The four `MmAllocatePhysicalMemoryEx: bad protection bits` errors per launch
  are gone. They were the game's own Direct3D command buffers, requested
  without an access bit; the request now succeeds as it does on the console.

- Mission briefing and chapter videos now play in 16:9 with black bars, like
  the opening movie, instead of being stretched across an ultrawide display.
- Confirmed: a selected regulation stays selected after a restart.

## 0.2.1 – 2026-11-11

Launch clean-up.

- The OK-only "Select a storage device to use for gameplay" notice after
  pressing START is skipped; the device is still selected automatically.
- The regulation download no longer holds up the launch. It runs alongside the
  game starting; when it lands, the file is swapped in while the game runs and
  is used the next time the game loads regulations (it does so when the
  Regulations menu opens).
- The download has a hard time limit (`ac4_regulations_timeout`, 5 seconds by
  default, 3 to 120). A stalled or trickling connection now ends in the orange
  notice instead of freezing the window; the game retries on the next launch.
- Only one notice is on screen at a time: the result replaces "Downloading".
- The log records each time the game loads the regulation file and from where.
- New test tools: `tools/stall_server.py`, `tools/stall_test.ps1` and
  `tools/download_timing.ps1`.

## 0.2.0 – 2026-11-11

- Player data now lives in Windows' Saved Games folder, under `Armored Core 4`:
  saves, profile, achievements, shader and title caches, settings (`ac4.toml`)
  and, by default, logs.
- The regulation archive is stored in `regulations\` in that folder and the game
  is redirected to it by swapping that file's entry in the mounted game folder. The game folder is no longer written to;
  `game\param\regulation.bin` stays as shipped on the disc.
- An existing `ac4.toml` beside the executable is copied to the new folder the
  first time. Old saves in `Documents\ac4` are not migrated.
- The log now starts with the player data folder in use.

## 0.1.0 – 2026-11-11

First working build.

- Recompiled `default.xex` with ReXGlue SDK v0.10.1; about 400 missed function
  entry points declared in `ac4_functions.toml`.
- Boots, plays the intro, loads and saves, tutorial and first mission playable.
- Direct3D 12 rendering through the SDK's Xenos GPU plugin.
- Borderless fullscreen with ultrawide support (1720x720 guest mode at 2x).
- 16:9 pillarboxing for full-screen movies.
- `cache:\` device backed by a host folder.
- Regulation files 1.00 – 1.60 downloaded, verified and installed at launch
  when missing, with an on-screen notice.
- Xbox Live regulation prompt at the title screen skipped.
- Quit (F10) and fullscreen toggle (F11) keys.
- Game folder located automatically, so no command-line arguments are needed.
