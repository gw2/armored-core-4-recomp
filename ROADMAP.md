# Roadmap

Where the Armored Core 4 Windows port is going and how far along it is.
Updated whenever a piece of work lands. Detailed history is in
[CHANGELOG.md](CHANGELOG.md).

**Current version: 0.5.42** · Last updated: 2026-12-28

## Version numbers

`RELEASE.MAJOR.MINOR`

| Part | Meaning | Changes when |
|---|---|---|
| RELEASE | `0` while in development. `1` is the first complete release. | Everything under "Road to 1.0" is done |
| MAJOR | One of the major features below is finished | A numbered milestone is complete |
| MINOR | Small features, fixes and adjustments | Any other change worth a version |

During this development phase most work bumps MINOR (0.1.1, 0.1.2, …).
Finishing a milestone bumps MAJOR and resets MINOR (0.2.0). The milestone
numbers below are the planned order, not a promise: if milestones finish in a
different order, the next one done simply takes the next MAJOR number.

## Status at a glance

| Milestone | Feature | Status |
|---|---|---|
| 0.1 | Playable base port | Done |
| 0.2 | Saves and regulations in the user's Saved Games folder | Done |
| 0.3 | In-game graphics and video settings (no F-key overlays) | Done (hiding the overlays: the last item under "Road to 1.0") |
| 0.4 | Graphical enhancements | Done (two more ideas are in the backlog) |
| 0.5 | Multiplayer | In progress: SYSTEM LINK, ONLINE through the matchmaking server over HTTPS (encrypted, no port forwarding) and leaderboards work between copies on one PC, with two, three and four players. Untested: two real PCs, the internet, more than four players |
| 0.7 | Modding framework (0.6.0 is both games' release at parity) | Not started (stretch) |
| 1.0 | First complete release | — |

Status values: Not started · Researching · In progress · Done · Dropped.

**Ticks.** A ticked item has a test in the suite (`tools\run_tests.ps1`) that covers it and passed in its latest run; the test is named
beside it. `menus: X` is group X of the menu suite. An unticked item that says "built" is in the game but has no such test.
Results used here: each test's latest run up to 2026-12-28, all passed. The match tests last ran on 2026-12-27, the whole menu suite with mouse and
keyboard on 2026-12-23.
Online tests go through acmp.duckdns.org over HTTPS, two to four copies on one PC.
**Mouse and keyboard tests** (`-Mouse`, `-Keyboard`) run only when a feature that depends on the mouse or the keyboard is tested.

---

## To do (2026-12-14)

What is not here any more has one entry each in "Planned and owed" below: anti-cheat, admin tools, two PCs and more players, the server
directory, cheat detection.

1. **HTTPS: done.** Hosts choose either DuckDNS (set up once with a name and token, automatic after that) or their public IP; both games use HTTPS either way. The server on the NAS runs over HTTPS since 2026-12-14, and every online test goes through it (`online`).
2. **Retest online features over HTTPS:** every online and server feature in both games, against the NAS. The tests of before 2026-12-15 do not count (see below); what has been tested since is ticked below, with its test.
3. **Tests for everything:** list every feature in both games, write the missing tests including every menu option, and run them all on the current versions. (The damaged-data tests were run again on both games' builds on 2026-12-20: `fuzz`, 15 of 15 in each.)
4. **Release rule:** work is pushed to the project's own Git server (Forgejo), which mirrors it to GitHub; a version is a release only once it passes all tests. Main has AC4 0.5.42 and For Answer 0.5.30; neither is a release yet.

## Development order (decided 2026-12-16)

This is the order the work is done in, for both ports: ![The development order](docs/roadmap_order.png). Every item below is also in "Planned
and owed", of this roadmap or the other game's; this section says when it is done. Parity work (Armored Core 4 and For Answer catching up with each other) is marked
"parity".

1. **Decisions:** the two PCs, who and when. (The go for the security re-runs is no longer open: they ran, see "Testing owed".)
2. **Prove what is already built**, as a player through acmp.duckdns.org: two PCs: ONLINE over the internet, SYSTEM LINK on one LAN (the real broadcast), more than four players (three and four are tested, on one PC). The **merge to main** (the
   encryption, ONLINE through the server only, the SYSTEM LINK fixes) is done.
   Beside it, waiting on nothing: parity: For Answer catches up with AC4; parity: AC4 catches up with For Answer, then
   parity, both games: menus and settings.
3. **Done: anti-cheat on the server**, before anything ranked counts (host vouching, unique pilot names, same-IP matches unrated, fewer
   points for the same opponent, length and AP cross-checks, admin tools), then the security tests again on the new server, and the
   private matches. Beside it: parity (AC4): TRADE over ONLINE, check SYSTEM LINK pilot names.
4. **Done: what counts, and what is shown:** RANKED MATCH and PLAYER MATCH, then the leaderboard for more than two pilots and the
   statistics. The server for everybody is acmp.duckdns.org (decided 2026-12-24); the server directory.
5. **Done: harder, using what came before:** cheat detection inside the match.
6. **Release at parity:** parity tested in both games, as a player (all parity work from steps 2 and 3); the "in parallel" work done
   (BUGS.md list, campaign testing, controllers and GPUs, documents); then the
   whole test list on the release versions, as a player, and **both games 0.6.0 together** (then every release bumps both alike).
7. **Last:** the flow chart of every menu in both games; after it, 0.7 modding framework; far future: the leaderboard
   name from Steam.
8. **The very last thing before 1.0:** hide the F-key developer overlays by default, in both games.

## Planned and owed (checked 2026-12-28)

Everything planned so far: what concerns both games is in both ports' roadmaps, what concerns one game only in that game's. **All multiplayer testing before 2026-12-15 is invalid** (two copies
on one PC, by address or a local server: not as players play). A test counts only through the menus, as a player, against the real
server (acmp.duckdns.org over HTTPS).

### Testing owed

- [x] Security through the NAS, as a player: strangers at a host's port, damaged and replayed match datagrams on the way to the server,
      a match through the server only. Test: `security-strangers`, `security-damage`, `security-replay`, `security-relay`
- [x] A hostile client against the server, through the NAS: old TLS and plain HTTP, other pilots' matches, malformed requests, floods, mass
      sign-ups. Test: `server-hostile` (2026-12-21, 36 of 36)
- [x] Damaged data inside a match (the "fuzz" test), two copies through the server. Test: `fuzz` (2026-12-20, 15 of 15 in each game)
- [x] The server refuses damaged and impossible data: a report may say no more than its game allows (AC4: 1 destroyed, 53,660 AP;
      For Answer: 99, 59,178 AP), and a pilot's name must be text. Test: `server-baddata` (2026-12-20, 15 of 15, on the NAS)
- [ ] ONLINE between two PCs on two internet connections, through the server; nobody forwards a port or uses a VPN
- [ ] SYSTEM LINK between two real PCs on one LAN (the real broadcast), a full match
- [x] Three and four players ONLINE, through the server: a match has the places its RULES are for (2, 4 or 8). Test: `online-3`, `online-4`,
      `online-4of8` (2026-12-21, 16 of 16 each)
- [ ] More than four players: a TEAM MATCH 8 with eight (this PC has room for four copies)
- [x] Three and four players over SYSTEM LINK on the test LAN: TEAM MATCH 4 to its end, also begun with one player missing. Test: `team-3`, `team-4`
- [ ] The whole test list again on the versions to be released (every feature, every menu option)
- [ ] Automated test runs on the PC the ports are made on
- [ ] Testing with controllers other than Xbox pads, and with AMD or Intel graphics

### Merged to main (2026-12-17 and 2026-12-18)

- [x] Encrypted matches and ONLINE through the server only (was branch `online-server-only`): directly and passed on by the server.
      Test: `online`, `security-relay`, `security-damage`, `security-replay`, `tunnel`
- [x] SYSTEM LINK as two PCs on one LAN, same-save tests (was branch `system-link-broadcast`). Test: `lan`, `samesave-lan`,
      `samesave-online`
- [x] Pilots' names in SYSTEM LINK lobbies (same branch): each player's lobby names both pilots, read from the game's own list of members. Test: `lan`, `online`, `quick`

### Ranked and player matches

- [x] With a server set, a host whose port is taken goes on a free one by itself (without a server the form says the port is in use). Test: `trade` (Armored
      Core 4), `private-room` (For Answer): the port is taken first, and the other copy still comes in through the NAS
- [x] RANKED MATCH: automatic matchmaking only, and only ranked results count on the leaderboard: 1 VS 1, or a match of 4 or 8 pilots.
      Test: `ranked`, `ranked-4`, `menus: Title menu and MULTIPLAYER` (8 PILOTS chosen in the menu only: this PC has room for four copies)
- [x] PLAYER MATCH: matchmaking or the room list, unranked. Test: `quick` (matchmaking), `online` (the list)

### Leaderboards and statistics

- [x] A leaderboard of its own for matches with more than two pilots. Test: `ranked-4`
- [x] Player statistics: shots fired, parts and schematics used (and how often), wins and losses, kills and deaths, average AP
      left on a win, and more. Test: `ranked`, `board`, `own-board`
- [ ] Far future: the leaderboard name taken from the player's Steam account

### Anti-cheat (server)

- [x] The host vouches for who played: today any registered pilot can join a listed room without playing and report a win in the
      real winner's place. Test: `ranked`, `ranked-4`, `online-3`, `online-4` (every match in both games), `server` (a pilot who did
      not play is refused)
- [x] Matches between players on the same IP address are not rated. Test: `ranked-address`
- [x] Fewer points for playing the same opponent again and again. Test: `ranked-points` (four matches: the points of each)
- [x] Unique pilot names (this also fixed a pilot's page showing only one of two pilots with the same name).
      Test: `samesave-online`
- [x] Reports cross-checked: match length and AP. Test: `ranked`, `online-4` (reports that agree count), `server` (others do not)
- [x] Admin tools: ban a pilot, remove a result, reset a lost key. Test: `server`; each used on the running server 2026-12-23
- [x] Cheat detection in the match itself: the others' games notice a cheat, the match does not count, and the server writes it down.
      Test: `cheats` (seven cheats, a match for each), `watch` (the judging alone); the honest matches of `online`, `online-3`,
      `online-4`, `ranked` and `ranked-4` accuse nobody

### Servers

- [x] Server directory (decided 2026-12-15): every matchmaking server registers with the project's master server, so players get an
      in-game list of servers without looking any address up. The list shows each server's ping from the player, so they can pick a
      server with a good connection for them and find matches there. The list is kept at acmp.duckdns.org (the settings file can
      name another). Test: `menus: Title menu and MULTIPLAYER`, with the one server there is; several servers only in `server`
- [x] The server for everybody is acmp.duckdns.org (decided 2026-12-24): every ONLINE form and LEADERBOARDS start with it, and a
      player who types another, or picks one from SERVER LIST, keeps that one. Test: `default-server`
- [x] The list of matches shows, for each match, its host's ping to the server (decided 2026-12-25). Tests: `match-list` in
      Armored Core 4; `online`, `private-room` and `messages-partner` in For Answer

### Documents

- [ ] A flow chart of every menu in both games, once the multiplayer, security and anti-cheat work is done
- [ ] Finish the Facebook post
- [ ] Known bugs are in [BUGS.md](BUGS.md)
### Parity between Armored Core 4 and For Answer (2026-12-15)

Both ports should offer the same things, wherever both games have them. Compared from the code on 2026-12-15 (branch
`system-link-broadcast`, on main since), not from older notes; nothing here was tested anew.

Armored Core 4 behind For Answer:
- [x] A setting to start straight at the title screen, with no logos and no opening movie (For Answer: `acfa_skip_intro`):
      `ac4_skip_intro = true` in the settings file. AC4 already skips the logos with a click (`ac4_skip_logos`) and has FRAME RATE above 60 (VIDEO OPTIONS, up to the display's
      rate): those two are not gaps (checked in the code, 2026-12-16). Test: `skipintro`, `skipintro-off`
- [x] TRADE over ONLINE, through the matchmaking server: from the ONLINE menu (a list of open trades: join one or open your own) and in a match's lobby with a
      pilot in it. Test: `trade` (schematics both ways, through the NAS; an image has not been traded: the test saves hold none)
- [x] Pilots' names in SYSTEM LINK lobbies, as For Answer shows them: the names in the players' own saves. Test: `lan`
- [x] For Answer's frame profiler (`--ac4_log_fps`, for whoever tests). Test: `fps`
- [ ] Maybe For Answer's settings page (not decided)

Both, so that the two stay alike from then on:
- [x] The logos and the opening movie play by default (decided 2026-12-28). A click skips the logos (`ac4_skip_logos` / `acfa_skip_logos`,
      on); only a player who sets `ac4_skip_intro` / `acfa_skip_intro` starts at the title screen without them (off). Test: `skipintro-off`
      (the movie plays and nothing is skipped by itself; not the click)

How to get there: the gaps in both ports' roadmaps, For Answer's mouse and SPLIT-SCREEN first (the most player-visible), each closed with a test
in both games, as a player.

**Version numbers once parity is reached (decided 2026-12-15):** today main has AC4 0.5.42 and For Answer 0.5.30. At parity, both
ports take the same version, 0.6.0, on the same day, and from then on every release bumps both to the same number and ships them
together. The modding framework is 0.7.

---

## 0.1 – Playable base port (done)

- [x] Recompile `default.xex`, boot, intro, title, save and load. Test: `skipintro-off`, `menus: player paths: save, delete, load`
- [x] Tutorial and first mission playable. Test: `menus: ACSIS menu: TUTORIAL`, `menus: player paths: a mission started`
- [x] Borderless fullscreen with ultrawide support, chosen in VIDEO OPTIONS (DISPLAY MODE, ASPECT RATIO) and kept for the next start. Test: `display`
- [x] 16:9 pillarboxing for full-screen movies, on the shape VIDEO OPTIONS set. Test: `display`
- [x] `cache:\` device, quit and fullscreen keys. Test: `display`
- [x] Regulation files 1.00 – 1.60 fetched at launch, with on-screen notice. Test: `menus: SYSTEM: REGULATIONS: lowest and highest values` (the versions; not the notice)
- [x] Xbox Live regulation prompt skipped. Test: `skipintro` (START goes straight to the title menu)
- [x] Local git repository and version number. Test: `version`

## 0.2 – Saves and regulations in the Saved Games folder (done)

Goal: everything the player owns lives under one folder named
`Armored Core 4`, and the game folder is never modified.

- Note, the exact location (decided): Windows' own Saved Games folder,
      `C:\Users\<name>\Saved Games\Armored Core 4` (the `FOLDERID_SavedGames`
      known folder, so it follows the user if they relocate it)
- [x] Point the user data root (saves, profile, achievements, shader cache) at the new folder: Windows' own Saved Games, as the game asks Windows for it. Test: `startup`
- Note: old data in `Documents\ac4` is not migrated, by decision. The old folder was deleted (sent to the Recycle Bin) and saves start fresh
- [x] Keep the downloaded regulation file in the new folder (`regulations\regulation.bin`), leaving `game\param\regulation.bin` as shipped on the disc. Test: `startup`
- [x] Confirmed in game: all regulations appear with the disc file back to 1.00 (the redirect swaps the file's entry in the mounted game folder). Test: `menus: SYSTEM: REGULATIONS: lowest and highest values`
- [x] Move `ac4.toml` there, and default logs to `logs\` in the same folder (a `log_file` setting still overrides the log location) Test: `startup`

Feasibility: straightforward. The SDK already lets the app choose these paths;
the regulation redirect needs a small file-path hook.

## 0.3 – In-game graphics and video settings (done)

Goal: resolution, display mode and graphics options are changed from the
game's own menus. The F3/F4/F7/backtick overlays are no longer needed by a
player (they can stay available behind a developer switch).

- Note: how the game builds its System/Options menus has been looked into; the findings are below

Research findings (2026-11-11):

- Menu text is in `lang/us/text/menu/menu.fmg` (`tools/fmg_dump.py` dumps it).
  The System menu is ids 1110-1116: SAVE GAME, LOAD GAME, DELETE GAME, CONTROL
  OPTIONS, GAME OPTIONS, REGULATIONS, QUIT GAME. GAME OPTIONS (1801-1836) has
  SOUND, MUSIC, SOUND EFFECTS, VOICE, VOICE CHAT and BRIGHTNESS only.
- Screen layouts are binary `.drb` files in `menu/` (`systemsetting.drb` for
  the System screens) with `.tpf`/`.xpr` textures. No scripts are involved;
  the `.lua` files are all mission/AI scripts.
- Each screen is a compiled C++ scene class. A scene's id is the message id of
  its menu entry (GAME OPTIONS = 0x45A, built by `sub_824C08B8`; REGULATIONS =
  0x45B, built by `sub_824C06E0`); the System menu hands the chosen id to a
  scene factory (`sub_822F3FD8`).
- So the menus are not data-driven enough to add a screen by editing files: a
  new native screen means new layout data plus a hand-written scene class
  driving the game's widget classes.
- Correction to the above: the layouts are more editable than first thought.
  The System menu's rows (background, button with an id, label) are plain
  entries in the layout file, and a patched bundle placed in the cache folder
  (`cache:\bind\us\lang\us\menu\systemsetting.00x`) is loaded in preference to
  the game folder's. A prototype adds a working, selectable VIDEO OPTIONS row
  (`tools/drb_patch.py`); it has no handler yet.
- Layout format notes: sections are padded to 16 bytes and the size field
  counts the padding; SHAP/CTRL/SHPR/CTPR run in parallel with DLG/DLGO order.
  `drb_patch.py --check` rebuilds all 47 shipped layouts byte for byte.
- Button presses go through an MFC-style message map at 0x82A91690 (entry =
  message 0x8036, dialog id, button id range, handler). The dispatcher that
  walks it is not yet found.
- Testing: `tools/drive.ps1` drives the game through the SDK's keyboard pad
  emulation (`--mnk_mode=true`; Enter = START, Space = A, WASD = left stick)
  and `tools/menu_test.ps1` boots to the System menu with a given bundle.
- The SDK has the settings we want as cvars: `fullscreen`, `vsync`,
  `resolution_scale`, `swap_post_effect`, `present_effect` (sharpening /
  upscaling), `present_letterbox`, `anisotropic_override`,
  `video_mode_width/height`. Which apply without a restart is not yet tested.
- [x] Proof of the native route: a QUIT TO DESKTOP row in the System menu, added by `ac4_menu_patch.cpp` at launch and answered in `ac4_hooks.cpp` (button presses arrive at `sub_824DBE60(this, control id, code)`; code high half 0x8036 = pressed). It asks for confirmation the same way QUIT TO TITLE does. Test: `menus: SYSTEM menu`
- [x] Add a video settings page (`ac4_video_menu.cpp`): display mode, resolution (listed from the system), aspect ratio, render scale, anti-aliasing, texture filtering, vsync, variable refresh, performance overlay (frame rate, detailed, SDK debug panel). No rendering engine choice: the SDK only has Direct3D 12. Monitor selection left out for now. Test: `menus: SYSTEM: VIDEO OPTIONS`
- [x] Apply and save changes from the menu (display mode and aspect ratio confirmed live; render scale assumed to need a restart, not yet checked). Test: `menus: SYSTEM: VIDEO OPTIONS`
- [x] Controller-navigable, in the game's own visual style (it is the game's own dialog system). Test: `menus: SYSTEM: VIDEO OPTIONS: the D-pad round the rows`

Feasibility: unknown until researched, and the hardest part of the roadmap
after multiplayer. It depends on how much of the menu system is data-driven.
If adding entries to the game's menus proves impractical, the fallback is a
purpose-built settings screen in the game's style, opened from one button.

## 0.4 – Graphical enhancements (done)

Goal: the game looks better than the original where that can be done safely.
The list is a menu of candidates, to be narrowed once 0.3 shows what can be
exposed as settings. The two still open are in the backlog, under "Graphics".

- Note: which of these are in scope is decided:
  - Higher internal resolution (already works through `resolution_scale`)
  - Anisotropic texture filtering
  - ~~Ultrawide HUD and menu placement~~ (checked: fine; menus stay 16:9)
  - ~~Field-of-view control~~ (done in 0.4.0)
  - ~~Frame rate: unlocking or stabilising it~~ (done in 0.4.1: FRAME RATE row; 0.4.2: menus and videos held to 60, high rate only in missions)
- Note: the "Resolve region is empty" draw errors are explained under "Graphics" in the backlog
- [x] Each chosen enhancement gets a setting and a default. Test: `menus: SYSTEM: VIDEO OPTIONS`

Feasibility: mixed. Resolution, filtering and AA are mostly host-side and
cheap. HUD placement, FOV and frame rate mean changing game code and need
research per item.

## 0.5 – Multiplayer

Goal: two or more players on the port can play versus matches without Xbox Live.
Plan (decided 2026-11-14):

- **0.4.99: mouse-navigable menus** (done; the leftovers are in the minor backlog).
- **0.5.0: SYSTEM LINK working between two copies of the game** (done: a match starts and runs) running on the same PC or on a LAN. The
  game already has a SYSTEM LINK path (the console version found another console over Ethernet): its
  screen opens since 0.4.98 (ENTER MATCH finds no sessions, CREATE MATCH opens the rules screen), so the
  work is to make a created match visible to a second copy and to run a match.
- **0.5.1: connect by IP address** (done, and removed again in 0.5.42: ONLINE connects through the matchmaking server only), **and
  peer-to-peer matchmaking** (a way to find matches without typing an address; done in 0.5.41 with the server: see the CHANGELOG 0.5.1 notes).

SYSTEM LINK:

- [x] Research: whether the game has any LAN/system-link path, or is Live-only (it has one: MULTIPLAYER > SYSTEM LINK > ENTER MATCH / CREATE MATCH; split-screen also exists). Test: `lan`
- [x] SYSTEM LINK freezes the game (fixed in 0.4.98: the SDK's WSAEventSelect stub left sockets blocking; see CHANGELOG). Test: `lan`
- [x] 0.5.0: two copies on one PC see each other's created match (system link discovery: the SDK's sockets, broadcast, XNet key/address calls) (done in 0.4.99a: ENTER MATCH finds a created match, see the CHANGELOG). Test: `lan`
- [x] 0.5.0: join the match and reach the lobby (two copies on one PC, 0.4.99a; tools\mp2.ps1). Test: `lan`
- [x] 0.5.0: READY, START and the mission loads on both copies (0.4.99b). Test: `lan`
- [x] Checked on one PC: the other AC on screen during a fight (Test: `online`, `quick`, `lan` and the other match tests). (For two real PCs: `ac4_net_ip` / `ac4_net_peers` are for two copies on one PC; with nothing set the PC's LAN address is used)
- [x] 0.5.4: the SYSTEM LINK title picture is no longer shown while ONLINE searches or hosts: the screen has the title of the menu the player came from, PLAYER MATCH, RANKED MATCH or TRADE; SYSTEM LINK keeps its own. Test: `online`, `quick`, `ranked`, `trade`, `lan`, `startup` (the pictures), `menus: pad: the titles of SYSTEM LINK and ONLINE`

ONLINE:

- [x] 0.5.1: the "Xbox Live" button of the MULTIPLAYER menu is ONLINE: lit, with its own help text; it goes on to the SYSTEM LINK screen, and the lobby calls the match ONLINE MATCH. Until 0.5.41 it could also connect directly to a host's IP address or DNS name (empty = host). Test: `menus: Title menu and MULTIPLAYER`, `online`
- [x] 0.5.42: direct connection by IP address or DNS name is removed: the form asks for the SERVER only, and the network code refuses any copy the server did not bring. Test: `tunnel`, `security-strangers`
- [x] 0.5.4: the ONLINE menu's title strip reads ONLINE (the picture in match.xpr is rebuilt at install time); RANKED MATCH and TRADE say they are not available, and so did LEADERBOARDS until 0.5.9. Test: `startup` (the strip), `menus: Title menu and MULTIPLAYER`, `menus: pad: LEADERBOARDS` (the notices)
- [x] 0.5.0: a full match between two copies on one PC (first on 2026-12-05, ONLINE, PARABOLIC GROVE): damage crosses, YOU LOSE / MATCH RESULTS agree on both copies, OK returns to the lobby (mouse fixed in 0.5.30). "Copy B draws its AC black" is not a bug: the black AC is copy A's YODA, whose paint is black in the garage too. Test: `online` (the match and its result; not the way back to the lobby)
- [x] 0.5.37: ONLINE through one UDP port (`tunnel.h`). Test: `online`, `tunnel`
- [x] 0.5.37: players who joined reach each other through the host: the matches of three and four fight to their end with the same result on every copy. Test: `online-3`, `online-4`
- [x] 0.5.41: the matchmaking server over HTTPS, with three kinds of certificate: runs on the project's NAS; a whole match through it. Test: `online`, `https`, `server-https`
- [x] 0.5.41: peer-to-peer matchmaking without port forwarding (finding matches over the internet, NAT traversal; `relay_core.h`, `server/ac4_relay.py`): on simulated routers, and whole matches through the NAS, direct and passed on by the server. Test: `tunnel`, `server-relay`, `online`, `security-relay`
- [x] 0.5.5: matchmaking + leaderboard server (`server/ac4_server.py`): listings with heartbeat, results counted when both players agree. Test: `online`, `samesave-online` (through the NAS), `server` (the rules, on this PC)
- [x] 0.5.6: the game's side of matchmaking: server address in the form, QUICK / CUSTOM MATCH join the server's first match, the host lists its match and heartbeats, joining registers (the MATCHMAKING row went in 0.5.42: a match is always listed). Test: `online` (CUSTOM MATCH), `quick` (QUICK MATCH), through the NAS
- [x] 0.5.7: a list of matches to choose from (CUSTOM MATCH): JOIN / REFRESH / BACK, mouse, pad and keyboard; the server typed on an empty form with the pad. Test: `match-list`
- [x] 0.5.8: a join fills the listing on the server (2 / 2, off the list). Test: `online-4` (4 / 4), through the NAS
- [x] A player who leaves the lobby gives the place back on the server's list, and a match that has begun is offered to nobody. Test: `online-3`, `online-4` (through the NAS)
- [x] 0.5.9: LEADERBOARDS screen from the server; the server keeps win / loss / draw and the result screen's numbers (kills, deaths, time, AP). Test: `board`, `samesave-online` (a result counted), through the NAS
- [x] 0.5.10: the game reports win / loss (draw guessed) from the MATCH RESULTS screen; a real match was counted on the server. Test: `samesave-online`
- [x] 0.5.11: match time and AP sent (own values at +1252 / +1440 of the result screen object). Test: `samesave-online`
- [x] 0.5.12: wheel scrolls the match list and LEADERBOARDS. Test: `match-list`, `board` (through the NAS)
- [x] 0.5.13: kills / deaths from the result screen's AP 0 (1 VS 1); PARABOLIC GROVE is a map where two copies fight (hold_pad.ps1). Test: `online`
- [x] 0.5.14: per-pilot history (GET /v1/pilots/<name>) and a pilot page in the game: A, Enter or a click on a row of the game's own LEADERBOARDS opens it, with the server's numbers. Test: `board` (through the NAS)
- [x] 0.5.15: a draw seen in the game: two copies, 3 MIN, both pilots alive, DRAW on both result screens, reported as a draw. Test: `draw` (through the NAS)
- [x] Watch a draw COUNTED on the server, both copies joined through the server; the pilot page shows it. Test: `draw` (counted), `board` (a pilot's draws on the game's own LEADERBOARDS)
- [x] Team matches are reported by every copy and counted once, on the leaderboard for more than two pilots. Test: `ranked-4` (not the number of kills)
- [x] A rematch in the same lobby is reported too. Test: `rematch`
- [ ] The game's own result screen (vsresult) fed by the server's data
- [x] 0.5.16: the game's own LEADERBOARDS screen shows the server's ranking (now the default; `--ac4_native_board=false` gives the ImGui list with the pilot page): the game's RankingBoard opens through its container scene, and the Xbox Live statistics calls are taken over: the board's queued requests are run by our tick (the request NODE's update, not the request), the stats enumerators by rank / by player (sub_8258B160 / sub_8258B1C0) and XamEnumerate (sub_829B2C78) answer from /v1/leaderboard in the XUSER_STATS_READ_RESULTS layout, the reader is told each request finished (message 0x20 to sub_824CAFB8), and the first page is asked for with sub_824C8910. Watched: PilotB 1052, Raven 1024, Stinger 1000, Nightfall 976, PilotA 948 in the game's font. Test: `menus: pad: LEADERBOARDS`
- [x] Native board (the default LEADERBOARDS): the pad's up and down, scrolling past the eight rows shown, B back to MULTIPLAYER; the mouse wheel scrolls it and the pointer chooses; A, Enter or a click opens the pilot's page with the server's numbers, B, Esc or BACK closes it. Test: `board`, `menus: pad: LEADERBOARDS` (through the NAS)
- [x] Native board, left over: X (SHOW GAMER CARD, an Xbox Live page) leaves the ranking as it is, and the pad goes on in it. Test: `board`
- [x] 0.5.17: the on-screen keyboard, the connect and host forms, the match list, the leaderboard list and the pilot page (our overlay) are drawn with the game's own font : ac4_e1 from bind\us\app.000/.001 (tools/app_extract.py lists / extracts those files; the glyph table is the .ccm, the atlas a DXT5 texture), read from the game folder at run time (nothing of it in the repository), made a texture through the SDK's immediate drawer. If the font cannot be loaded the overlay falls back to ImGui's font. Test: `match-list`, `own-board`, `menus: Title menu and MULTIPLAYER` Test: `match-list`, `board` (the pilot page on the game's own LEADERBOARDS)
- Note: what the game's online mode needs from Xbox Live (sign-in, sessions, matchmaking, NAT, voice) and what the SDK already provides for networking has been looked into; voice chat is not in this port
- [x] Both players on the same regulation version: the one the host sets in the lobby; who does not have it is taken out of the lobby and told (Test: `regulation`, `regulation-old`, `regulation-lan`)
- [x] Stand in for the Live services the lobby depends on (profile sign-in, "latest regulations" gate). Test: `online`
- [x] The two-copy test script (`tools/mp2.ps1`): CUSTOM MATCH through a server takes the match from the list. Test: `online`
- [ ] Windows Firewall has two Block rules on the AC4 test build, which will likely stop another PC from joining a match: settle this before the test with two PCs
- [x] A guide for whoever runs a server, for the choice between DuckDNS, the public IP address and a self-signed certificate (server/README.md). Tests: `server-guide` (without Docker), `server-docker`, `server-game` (the game connects), with a self-signed certificate; the project's own server runs with DuckDNS, and the public IP address kind is not covered

SPLIT-SCREEN:

- [x] Player 2's own data loads (done in 0.4.98x to 0.4.98ze). Checked 2026-12-05 on 0.5.29: player 2's panel and SYSTEM screen show their own AC and cash; with a copy of a schematics file put in their profile for the test, their SCHEMATICS list shows those ACs (without one, only the default AC). Also checked with the two profiles swapped (player 1 without a schematics file, player 2 with the YODA save): player 2's list shows YODA and their other schematics, player 1's only the default AC. Run these cases alone with tools\menu_suite.ps1 -Split. A match started after player 2 picked another schematic (Wingzero) shows that AC; pause and quit return to the setup page. Test: `menus: SPLIT-SCREEN`
- [x] Players on controllers 2 to 4 (sign-in and own save folders work and are on by default since 0.4.96): SPLIT-SCREEN loads each player's save by the controller they play with, the network has a name and an ID for each of them (`sub_8258AFD0`, `sub_8258B220`), the ONLINE forms listen to the first player's controller, and a new pilot starts with the same settings on every controller (`sub_82968E88`; a player's own vibration, inversion and buttons are in their save). (`sub_82968EF0`, named here before, is not an ID call: it writes profile settings, and the game never uses it.) Pads stay on their own players (decided). Test: `slots-3and4`, `slots-2and1`, `slots-online`, `slots-lan`, `slots-lan-3`
- [x] Players 3 and 4: find out whether the game uses them at all. It does, as controllers, not as more players: it reads all four, whoever presses START at PRESS START is the first player, and any other can be the second in SPLIT-SCREEN, which has two places. (Read in the game's code, 2026-12-26: `sub_821FA170`, `sub_8235F2C8`.) Test: `slots-3and4`

Feasibility: this was the riskiest milestone, because the game's netcode was
written for Xbox Live peer-to-peer sessions. It works between two to four copies
on one PC; two real PCs and more than four players are what is left to show.

## 0.7 – Modding framework (stretch)

Goal: players can change the game without touching the original files.

- [ ] A `mods` folder whose files override the game's files at load time
- [ ] Load order and an enable/disable list
- [ ] Document the formats worth modding (regulation archives, part parameters, text)
- [ ] Custom regulation files selectable from the Regulations menu
- [ ] Possibly: script or code hooks for mods

Feasibility: the file-override part is realistic and shares its mechanism with
the regulation redirect in 0.2. Anything beyond that is open-ended.

## Road to 1.0

Besides the milestones above, 1.0 needs:

- [ ] The whole campaign played through on the port without a blocking bug
- [ ] All videos checked (briefings, chapters, ending, videos inside menus)
- [x] A build that runs from a clean folder with only the player's own game files (not tried on a second PC). Test: `cleanbuild` (2026-12-25)
- [x] Build scripts with no machine-specific paths. Test: `selftest` (no file of the repository names a folder of this PC), `cleanbuild`
- [x] Release build configuration verified: past the title menu, a save loaded, SYSTEM, a mission. Test: `cleanbuild`
- [x] Player-facing instructions: PLAYING.md. Test: `playing` (every setting, key and menu name in it is in the game)
- Note, licensing: AC4 downloads a regulation file from archive.org by default, from an upload by a third party: it stays that way (decided 2026-12-28). Test of the download itself: `startup`
- [x] No file of the repository contains a personal folder path (three lines of the changelog did). Test: `selftest`
- [ ] The very last thing before 1.0: hide the F-key developer overlays by default (left over from 0.3)

## Minor backlog

Small items that become 0.x.y releases as they are done.

Graphics:

- [ ] Anti-aliasing options beyond FXAA (what it takes: the prebuilt SDK only has FXAA and the game's MSAA; FidelityFX CAS/FSR is compiled out, and a custom pass would mean patching the presenter)
- [ ] Better upscaling of the 720p movies (what it takes: small gain, and the scaler is inside the prebuilt SDK)
- [ ] Investigate enemies disappearing at a distance (shelved, see "Notes: distant enemies disappearing" below)
- [x] Check briefing and chapter videos pillarbox correctly (they didn't; fixed) Test: `display` (the opening movie and a mission's briefing; no chapter video is played in it)
- [x] Show menus in 16:9 with bars at the sides, like the movies; only gameplay fills an ultrawide display. Test: `display`
- Note, the graphics errors (`Resolve region is empty`, `PM4_DRAW_INDX_2 ... Failed in backend`): they are rare, not logged every session. The only record is two pairs 84 ms apart in one session on 2026-11-11 (a 3-vertex rectangle-list draw in an EDRAM copy mode with an empty resolve region), during a mission, before the picture-shape changes of 0.3. None in the logs I could check since (several sessions on 2026-11-12, including missions). No visible effect was ever seen. If they come back, compare the log time with `[ac4] picture:` lines: the picture width changes when a mission starts or ends, which is the likely trigger

Settings, saves and start:

- [x] Timeout on the regulation download so a bad connection can't stall the launch (5 s, runs in parallel with the launch) Test: `startup` (2026-12-21: a server that never answered held it 8 s; fixed)
- [x] Confirm a selected regulation stays selected after a restart: the choice is part of the save, SAVE GAME writes it (until 2026-12-21 this was confirmed with 1.60 only, which every start has) Test: `menus: player paths: the regulation version kept after a restart`
- [x] Stop the settings overlay writing backslash paths that break `ac4.toml` (repaired at launch) Test: `startup`
- [x] Remove the storage device options (CHANGE STORAGE hints, CHANGE SCHEMATIC / PAINT DATA STORAGE in GAME OPTIONS); there is only ever one device on PC. Test: `menus: SYSTEM: no storage device options`
- [x] Investigate `MmAllocatePhysicalMemoryEx: bad protection bits` at startup (fixed) Test: `startup`, `menus: player paths: a mission started`
- [ ] Re-test the entries removed from `ac4_functions.toml` if a "missing function" crash appears

Controllers:

- [x] Controller mapping for pads SDL doesn't recognise (mapping list downloaded on first launch): a pad of another maker, unusable without the list, works in the menus with it. Test: `controller` (a virtual gamepad in Windows, not a real one of that maker), `startup` (the download)
- [ ] Controller kept in the background for non-Xbox pads (needs a custom input driver; the SDL driver clears its pads when the window loses focus)

Mouse and keyboard (their tests run only when a feature that depends on the mouse or the keyboard is tested):

- [x] Mouse-navigable menus (0.4.99; slot lists and slider dragging still to do): move the highlight with the mouse, click to press, wheel or click on arrows to change values, drag sliders. Probably possible. The menus are driven by pad messages and every control has a rectangle in the layout (the same rectangles our patch edits), the game already has a call that puts the focus on a control by its id (`sub_824A6C08`) and a command for a button press (0x8036), and the SDK window reports mouse position and clicks. The work: turn the window position into layout coordinates (the menus are a 1280x720 area centred in the window, so ultrawide and resolution changes matter), find the control under the mouse on each screen (needs each dialog's list of buttons and their rects, including ours), and send focus, press and left/right messages. Sliders and selectors need a message for each step or a direct value set. Needs a decision on the cursor (show the system one over the menus only). Do after 0.4.9x settles. Test: `menus` with `-Mouse`
- [x] The simulated key presses are removed (0.5.33). The mouse writes no pad state: its keys go to the game's own once-a-frame key route (sub_8235E078), and PRESS START (title screen, movies, side button 2) runs the title scene's own steps. The pad's A is the message 0x5801 and B 0x5800. The keyboard's control mapping (keys read as a pad) is unchanged. Test: `menus` with `-Mouse`
- [x] The mission list grid's wheel now scrolls the view and leaves the selection alone (after 0.4.98w). Test: `menus: Mission menu`
- [x] PAINT's COLOR SET grid: the wheel turns the page (after 0.4.98w). Test: `menus: PAINT COLOR: COLOR SET grid`
- [x] The wheel as Up / Down on the remaining screens: tune rows, STABILIZER rows, GAME OPTIONS; buttons with nothing to scroll are fine as they are. Test: `menus: ACSIS assembly: tuning`, `STABILIZER manual rows`, `SYSTEM: GAME OPTIONS`
- [x] ACSIS part picker arrows no longer send a pad press (0.4.98zj): the pad's Left / Right reach the menu root as {0x180, key} through sub_82386490(root, msg, 0, 0x10, 0x20). Method for the other pad-press items: log every function entry in the menu code during a real pad press (hook them all, compare with a quiet window) and read the call chain. Test: `menus: ACSIS assembly: every row and picker`
- [x] Re-test after 0.4.98zk (menu keys now sent as {0x180, key} to the menu root): mission list tile click, PAINT COLOR SET grid, EDIT COLOR sliders, the X-menu part window arrows, the X / Y / middle / X1 mouse buttons, split-screen menus. Test: `menus: Mission menu`, `PAINT COLOR: COLOR SET grid`, `PAINT COLOR: EDIT COLOR`, `ACSIS assembly: part window`, `Mouse buttons on the mission menu`, `SPLIT-SCREEN`
- [x] ACSIS: the picture click equips on BASE, BOOSTER and WEAPON (Test: `menus: ACSIS assembly`). The TUNE page has no part picture: AUTO, MANUAL and the rows are all it has, and the mouse works them (Test: `menus: ACSIS assembly: tuning`)
- [x] PAINT image editor: its layer rows ignored the mouse at times. The mouse code searched the memory for the list and could take one that was gone; it follows the game's own pointer now. Test: `menus: ACSIS PAINT: EMBLEM and EDIT IMAGE`
- [x] 0.5.24: a crash when the pointer hovers the OK of "Terminate battle simulation?" and one on RESTART in the TEST pause menu were seen once and not reproduced (stress cases are in the suite; 0.5.27 fixed the cause of the suite's other crashes and no run has crashed since, but these two were never reproduced to confirm they had the same cause); the pause-menu cases are timing-sensitive (the suite reruns a failed group once). Not seen again: the full suite of 2026-12-21, 993 cases with the stress cases, passed with no retry. Test: `menus` (full, with mouse and keyboard)
- [x] DECAL with the mouse: on APPLY DECAL moving the mouse turns the AC (with Shift it moves it), the wheel changes the decal's size, and the buttons put it on; MOVE, LEVEL UP / DOWN and REMOVE act on the layer chosen, read back from the game's own list of layers. FINISH answers YES, NO and CANCEL. A click while COPY's "name is identical" message is up closes the message. Test: `menus: PAINT: DECAL, asserted`, `ACSIS PAINT`, `SCHEMATICS from the ACSIS menu: COPY`, `KEYBOARD: APPLY DECAL with the mouse`
- ~~Mouse aims the camera directly (not through the stick)~~ (decided against: how fast the AC turns depends on its parts, so a mouse that sets the camera itself would skip that limit and out-turn a controller on the same build, which is unfair, most of all in versus. The mouse therefore stays a stick: full stick is the fastest turn the build allows. Done as far as it goes in 0.4.93: true angle, separate vertical speed, dead zone fix, MAX step)
- [x] On-screen keyboard (ac4_keyboard.cpp): checked with the pad, mouse and PC keyboard (SHIFT, Esc cancel, Enter accept, mouse OK); the game has one call site for it (sub_821A23D8), so AC NAME is the only caller seen. The player on controller 2 types with it, and controller 1 does nothing there (Test: `slots-name`).

Tests and tools:

- [x] Menu test suite, begun in 0.5.20 (tools\menu_suite.ps1, cases in tests\menu_cases.ps1), run through `tools\run_tests.ps1 -Menus`. The tutorial pause menu and split-screen cases pass in a full run too (since 0.5.29, then 662 cases). Test: `menus` (last run whole, mouse and keyboard included, on 2026-12-23)
- [x] Menu suite gaps (0.5.25): the image editor's canvas is read back, and every key of the on-screen keyboards is typed (Test: `menus: ACSIS PAINT: the image editor's canvas`, `menus: ON-SCREEN KEYBOARD: every key, on AC NAME`). (DECAL's placement and its MOVE, LEVEL UP / DOWN and REMOVE are read back now.)
- ~~Decide whether the nightly job fixes clashes that are only in the changelog~~ (no longer needed: the nightly job was removed on 2026-12-15)

## Notes: distant enemies disappearing

Reported on 2026-11-12 in the first mission (FIRST STRIKE, mission id `m160`,
objective "Defeat Main Enemy", destroy 2 enemy Normals): enemy helicopters pop
out of view (they do not fade) as the player backs away, sooner than expected.
Investigated and shelved. Not yet known whether the original console does the
same.

Ruled out:

- Far clip plane: multiplying every camera's far plane by 4 (log confirmed it
  applied to the main camera and the others) changed nothing.
- Fog or haze: they pop, they do not blend into the sky.
- Mission script (`m160.lua`, in `bind/us/world/m160_event.000`): it only
  watches the helicopter group so it can say "helicopters destroyed"; nothing
  hides or removes enemies by distance.
- Helicopter AI (`airesource/script/m160/160_heri.lua`): targeting radius 700,
  attacks within 300, keeps about 500 from the target, has a "return region".
  Nothing despawns it.
- Graphics errors: no failed draws in the log that session. The enemy-model
  `.xml` files the log reports as missing are optional and expected.
- General AI / radar / mission parameter files: no draw-distance value found.

Observed with a call-count trace (about 2,360 functions in the entity, enemy,
behaviour and model code, counted per second, with an F6 marker):

- The three helicopters were created about 11 to 14 seconds into the mission.
  No entity destructor ran afterwards, so they are probably hidden or
  deactivated, not deleted.
- A per-enemy parameter-lookup function fell from 2 calls per frame to 1 at
  about the time a helicopter vanished, which fits one enemy no longer being
  processed. The F6 presses and the trace events did not line up well enough
  to name the function that decides it.
- The hooks on the mission scripts' `SetEventProperty` calls logged nothing.

Useful facts for next time:

- Mission ids are not in story order. Mission titles and their order are in
  `lang/us/param/missioninfo.bin`; the mission text for an id is in
  `lang/us/text/mission/mNNN.fmg`. `m000` is a transport-vehicle mission,
  `m010` the fleet-landing one, `m020` the sniper one.
- Mission event scripts are in the `mNNN_event.000` bundles (extract with
  `tools/menu_bundle.py extract game/bind/us/world mNNN_event <dir>`); they are
  Shift-JIS Lua.
- The camera is set up by `sub_82205200` (field of view in f1, far plane in f3).
- Likely places to look: entity activation or draw gating in the entity manager
  (`World/Entity/EntityManager.cpp`, code near `0x82290000`-`0x822A4000`) and
  per-model draw culling (`Model/AcModel.cpp`, `HgModel.cpp`, code near
  `0x82454000`). A better trace would record which entities are drawn each
  frame, not just call counts.

## Notes: the storage device request (X on SAVE / LOAD / DELETE)

On the console, X on those screens ("CHANGE STORAGE") picks another storage
device. As of 0.4.7 the hint is blanked in the layout and the X button is
hidden from the game while one of those screens is on top. The request path
itself is untouched; `ac4_block_change_storage = false` (or the command line
`--ac4_block_change_storage=false`) lets X through again, and the request then
runs as before: `XamShowDeviceSelectorUI` (an SDK stand-in) completes it at
once with success and no window.

How the mask works (`ac4_hooks.cpp`):

- The three screens are one dialog class (vtable `0x82041F10`) opened with
  `sub_823800E0(list, dialog, ...)` and closed with `sub_82380180(list, ...)`.
  Those two are hooked to keep a stack of open dialogs per list; a count of
  open SaveLoad dialogs says whether one is on top. The stacks are cleared
  when the System screen is torn down (`sub_82348940`).
- While the count is above zero, X is cleared from the pad state the game
  reads: bit `0x4000` of the big-endian `wButtons` word at offset 4 of the
  state filled in by `sub_8258A5F8` (XamInputGetState), and keystroke `0x5802`
  from `sub_8258A620` (XamInputGetKeystrokeEx).
- Not hidden: the title screen's own LOAD GAME if its dialog is never closed
  through `sub_82380180`; X is not masked on any other screen.

Tried and rejected: skipping the request. Hooking `sub_821E7C18` (the
save/load library's synchronous "select device", result stored at this+0xC) to
return 0 without calling the original left the System menu dimmed and
unresponsive. The screen starts a wait when X is pressed and ends it from the
completion events that follow the real request (a system-UI notification and
menu messages `0x800E` with tag `0x2FAA` and `0x8036` id 2 code `0x2AF8`), so
the request has to run if X gets through.

The path from X to the selector, for anyone who wants to hook it later:

- `sub_821E7C18` select device (mode 3) -> `sub_821E9570` request issuer ->
  `sub_821E3230` -> virtual `sub_821E6708` (device checker) ->
  `sub_8258AC60` -> `XamShowDeviceSelectorUI`.
- The first request is the game choosing its device after START on the title
  screen (a different `this`, same call chain). Other request modes from
  `sub_821E9570`: 1 and 0 are the normal save and load operations.
- `--ac4_log_commands=true` logs every routed menu command (id, code, caller),
  which is how the button handling was traced.

## After 1.0

- Chromehounds
