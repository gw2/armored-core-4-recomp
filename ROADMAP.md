# Roadmap

Where the Armored Core 4 Windows port is going and how far along it is.
Updated whenever a piece of work lands. Detailed history is in
[CHANGELOG.md](CHANGELOG.md).

**Current version: 0.5.41** · Last updated: 2026-12-14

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
| 0.3 | In-game graphics and video settings (no F-key overlays) | Done, except hiding the overlays (in the minor backlog) |
| 0.4 | Graphical enhancements | Done |
| 0.5 | Multiplayer over IP | In progress: SYSTEM LINK, ONLINE by IP, matchmaking and leaderboards work between two copies on one PC, the server over plain HTTP only. Untested: two real PCs, the internet, three or more players, the server over HTTPS |
| 0.6 | Modding framework | Not started (stretch) |
| 1.0 | First complete release | — |

Status values: Not started · Researching · In progress · Done · Dropped.

---

## To do (2026-12-14)

1. **HTTPS:** hosts choose either DuckDNS (set up once with a name and token, automatic after that) or their public IP. Both games use HTTPS either way, followed by a real HTTPS test against the NAS.
2. **Retest online features over HTTPS:** every online and server feature in both games, against the NAS.
3. **Tests for everything:** list every feature in both games, write the missing tests including every menu option, run them all on the current versions, and re-fuzz For Answer's final build.
4. **Open bug:** AC4 PAINT layer rows can ignore the mouse.
5. **Anti-cheat:** stop players stealing wins, make same-IP matches unrated, give fewer points for replaying the same opponent, require unique names, and cross-check match length and AP.
6. **Server admin tools:** ban a pilot, remove a result, reset a lost key.
7. **Wider testing:** two separate PCs, and more than two players online.
8. **Release rule:** each day's work is uploaded every night; a version is a release only once it passes all tests. AC4 0.5.40 and For Answer 0.5.28 have not passed all of them yet.
9. **Known gaps:** traffic between players isn't encrypted, and there's no in-match cheat detection.
10. **Server directory (decided 2026-12-15):** every matchmaking server registers with the project's master server, so players get an in-game list of servers without looking any address up. The list shows each server's ping from the player, so they can pick a server with a good connection for them and find matches there.

Status of the list above on 2026-12-15: 1 is done (the server on the NAS over HTTPS since 2026-12-14). 2 was done, but those tests
do not count (see below) and are owed again. 9: the match traffic is encrypted on branch `online-server-only`, which is not on main.

## Development order (decided 2026-12-16)

This is the order the work is done in, for both ports: ![The development order](docs/roadmap_order.png). Every item below is also in "Planned
and owed"; this section says when it is done. Parity work (Armored Core 4 and For Answer catching up with each other) is marked
"parity".

1. **Decisions:** the go for the security re-runs (held since 2026-12-15); the two PCs, who and when.
2. **Prove what is already built**, as a player through acmp.duckdns.org: the security re-runs through the NAS (strangers, a
   hostile client, damage and replay on the way to the server); two PCs: ONLINE over the internet, SYSTEM LINK on one LAN (the real
   broadcast), three or more players. Then **merge to main**: the encryption, ONLINE through the server only, the SYSTEM LINK fixes,
   only once ALL of it passes.
   Beside it, waiting on nothing, from today: parity: For Answer catches up with AC4; parity: AC4 catches up with For Answer, then
   parity, both games: menus and settings.
3. **Anti-cheat on the server**, before anything ranked counts (host vouching, unique pilot names, same-IP matches unrated, fewer
   points for the same opponent, length and AP cross-checks, admin tools), then the security tests again on the new server, and the
   private matches. Beside it, once the merge is done: parity (AC4): TRADE over ONLINE, check SYSTEM LINK pilot names.
4. **What counts, and what is shown:** RANKED MATCH and PLAYER MATCH, then the leaderboard for more than two pilots and the
   statistics. A decision on where the server for everybody runs, then the server directory.
5. **Harder, using what came before:** cheat detection inside the match.
6. **Release at parity:** parity tested in both games, as a player (all parity work from steps 2 and 3); the "in parallel" work done
   (BUGS.md list, campaign testing, controllers and GPUs, documents; shared code stays an idea, not a required step); then the
   whole test list on the release versions, as a player, and **both games 0.6.0 together** (then every release bumps both alike).
7. **Last:** the flow chart of every menu in both games; after it, 0.7 modding framework (was 0.6); far future: the leaderboard
   name from Steam.

## Planned and owed (checked 2026-12-15)

Everything planned so far, in one place, in both ports' roadmaps. **All multiplayer testing before 2026-12-15 is invalid** (two copies
on one PC, by address or a local server: not as players play). A test counts only through the menus, as a player, against the real
server (acmp.duckdns.org over HTTPS).

### Testing owed

- [ ] Security re-runs through the NAS, as a player: strangers at a host's port (`tests/tunnel/strangers.py`), a hostile client
      against the server (`tests/https/hostile.py`), damaged and replayed match datagrams on the way to the server
      (`tests/tunnel/path_proxy.py`). Held for now (2026-12-15)
- [ ] ONLINE between two PCs on two internet connections, through the server
- [ ] SYSTEM LINK between two real PCs on one LAN (the real broadcast)
- [ ] Three or more players
- [ ] The whole test list again on the versions to be released (every feature, every menu option)

### Work not on main yet

- [ ] Encrypted matches and ONLINE through the server only (branch `online-server-only`): taken off main on 2026-12-15 until all its
      tests pass. Tested so far, as a player through acmp.duckdns.org: a match each way (direct and relayed) in both games, results counted
- [ ] SYSTEM LINK as two PCs on one LAN, pilots' names in SYSTEM LINK lobbies, same-save tests (branch `system-link-broadcast`)

### Ranked and player matches

- [ ] RANKED MATCH: automatic matchmaking only, and only ranked results count on the leaderboard
- [ ] PLAYER MATCH: matchmaking or the room list, unranked

### Leaderboards and statistics

- [ ] A leaderboard of its own for matches with more than two pilots
- [ ] Player statistics: shots fired, parts and schematics used (and how often), wins and losses, kills and deaths, average AP
      left on a win, and more
- [ ] Far future: the leaderboard name taken from the player's Steam account

### Anti-cheat (server)

- [ ] The host vouches for who played: today any registered pilot can join a listed room without playing and report a win in the
      real winner's place
- [ ] Matches between players on the same IP address are not rated
- [ ] Fewer points for playing the same opponent again and again
- [ ] Unique pilot names (also fixes the bug in BUGS.md: a pilot's page shows only one of two pilots with the same name)
- [ ] Reports cross-checked: match length and AP
- [ ] Admin tools: ban a pilot, remove a result, reset a lost key
- [ ] Cheat detection in the match itself

### Servers

- [ ] Server directory (decided 2026-12-15): every matchmaking server registers with the project's master server; the game lists the
      servers with each one's ping, so players find matches on a server with a good connection, without looking anything up
- [ ] Decide where a server for everybody runs, and make its address the game's default (today there is none: a player has to
      type one)

### Private matches (For Answer's PRIVATE setting; decided 2026-12-15)

- [ ] A PRIVATE match is listed on the server like any other, marked with an icon (or similar) so players can tell it apart
- [ ] Creating one makes a one-time password, shown to the creator, who gives it to the player or players they want; a joiner has
      to type it to get in. (Until this is built, a PRIVATE room is not listed, and nobody can join it.)

### Documents

- [ ] A flow chart of every menu in both games, once the multiplayer, security and anti-cheat work is done
- [ ] Known bugs are in [BUGS.md](BUGS.md) (on branch `system-link-broadcast` until it is merged)

### Parity between Armored Core 4 and For Answer (2026-12-15)

Both ports should offer the same things, wherever both games have them. Compared from the code on 2026-12-15 (branch
`system-link-broadcast`, which holds all the latest work), not from older notes; nothing here was tested anew.

For Answer behind Armored Core 4:
- [ ] Mouse in the menus, the rest: the part's roll on APPLY DECAL, DESIGN's scroll bar and the tabs of the second DESIGN screen,
      a mission's and AC TEST's pause menu, dragging sliders and scroll bars
- [ ] SPLIT-SCREEN, the rest: player 2's schematic taken into a match, saving as player 2, PAINT for PLAYER 02, players 3 and 4
- [ ] The menu test suite as wide as AC4's (AC4: 669 cases; For Answer's list ends with what it does not cover)
- [ ] Checks still owed: the keyboard's keys in a mission, the release build past the mission menu

Armored Core 4 behind For Answer:
- [x] A setting to start straight at the title screen, with no logos and no opening movie (For Answer: `acfa_skip_intro`):
      `ac4_skip_intro = true` in the settings file (branch `ac4-skip-intro`, `tools\skip_intro_test.ps1`). AC4 already skips the logos with a click (`ac4_skip_logos`) and has FRAME RATE above 60 (VIDEO OPTIONS, up to the display's
      rate): those two are not gaps (checked in the code, 2026-12-16).
- [ ] TRADE over ONLINE (For Answer trades through the matchmaking server; AC4 still says it needs Xbox Live)
- [ ] To check: pilots' names in SYSTEM LINK lobbies, as For Answer shows them since branch `system-link-broadcast`

Both, so that the two stay alike from then on:
- [ ] An idea, not a required step: one shared core for both ports (input, performance overlay, relaunch, user data, crash log
      and notices), like the network code, which is already the same files in both; it can work, with a module of its own in each
      game for that game's differences
- [ ] Hide the F-key overlays; decide the default of the logo/intro skip for the release

How to get there: the gaps above, For Answer's mouse and SPLIT-SCREEN first (the most player-visible), each closed with a test
in both games, as a player.

**Version numbers once parity is reached (decided 2026-12-15):** today main has AC4 0.5.41 and For Answer 0.5.29 (the branches have
0.5.42 and 0.5.30). At parity, both ports take the same version, 0.6.0, on the same day, and from then on every release bumps both
to the same number and ships them together. AC4's milestone 0.6 (modding framework) would move to 0.7.

---

## 0.1 – Playable base port (done)

- [x] Recompile `default.xex`, boot, intro, title, save and load
- [x] Tutorial and first mission playable
- [x] Borderless fullscreen with ultrawide support
- [x] 16:9 pillarboxing for full-screen movies
- [x] `cache:\` device, quit and fullscreen keys
- [x] Regulation files 1.00 – 1.60 fetched at launch, with on-screen notice
- [x] Xbox Live regulation prompt skipped
- [x] Local git repository and version number

## 0.2 – Saves and regulations in the Saved Games folder (done)

Goal: everything the player owns lives under one folder named
`Armored Core 4`, and the game folder is never modified.

- [x] Decide the exact location: Windows' own Saved Games folder,
      `C:\Users\<name>\Saved Games\Armored Core 4` (the `FOLDERID_SavedGames`
      known folder, so it follows the user if they relocate it)
- [x] Point the user data root (saves, profile, achievements, shader cache) at the new folder
- [x] Old data in `Documents\ac4`: not migrated, by decision. The old folder was deleted (sent to the Recycle Bin) and saves start fresh
- [x] Keep the downloaded regulation file in the new folder (`regulations\regulation.bin`), leaving `game\param\regulation.bin` as shipped on the disc
- [x] Confirmed in game: all regulations appear with the disc file back to 1.00 (the redirect swaps the file's entry in the mounted game folder)
- [x] Move `ac4.toml` there, and default logs to `logs\` in the same folder (a `log_file` setting still overrides the log location)

Feasibility: straightforward. The SDK already lets the app choose these paths;
the regulation redirect needs a small file-path hook.

## 0.3 – In-game graphics and video settings (done)

Goal: resolution, display mode and graphics options are changed from the
game's own menus. The F3/F4/F7/backtick overlays are no longer needed by a
player (they can stay available behind a developer switch).

- [x] Research: how the game builds its System/Options menus (findings below)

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
- [x] Proof of the native route: a QUIT TO DESKTOP row in the System menu, added by `ac4_menu_patch.cpp` at launch and answered in `ac4_hooks.cpp` (button presses arrive at `sub_824DBE60(this, control id, code)`; code high half 0x8036 = pressed)
- [x] Add a video settings page: display mode, aspect ratio, render scale, anti-aliasing, vsync (`ac4_video_menu.cpp`)
- [x] Apply and save changes from the menu (display mode and aspect ratio confirmed live; render scale assumed to need a restart, not yet checked)
- [x] Controller-navigable, in the game's own visual style (it is the game's own dialog system; tested with the keyboard pad emulation, not yet with a real pad)
- [ ] Hide the developer overlays by default (carried over to the minor backlog)

Feasibility: unknown until researched, and the hardest part of the roadmap
after multiplayer. It depends on how much of the menu system is data-driven.
If adding entries to the game's menus proves impractical, the fallback is a
purpose-built settings screen in the game's style, opened from one button.

## 0.4 – Graphical enhancements

Goal: the game looks better than the original where that can be done safely.
The list is a menu of candidates, to be narrowed once 0.3 shows what can be
exposed as settings.

- [x] Decide which of these are in scope:
  - Higher internal resolution (already works through `resolution_scale`)
  - [ ] Anti-aliasing options beyond FXAA (what it takes: the prebuilt SDK only has FXAA and the game's MSAA; FidelityFX CAS/FSR is compiled out, and a custom pass would mean patching the presenter)
  - Anisotropic texture filtering
  - ~~Ultrawide HUD and menu placement~~ (checked: fine; menus stay 16:9)
  - ~~Field-of-view control~~ (done in 0.4.0)
  - ~~Frame rate: unlocking or stabilising it~~ (done in 0.4.1: FRAME RATE row; 0.4.2: menus and videos held to 60, high rate only in missions)
  - [ ] Better upscaling of the 720p movies (what it takes: small gain, and the scaler is inside the prebuilt SDK)
- [x] Fix or explain the "Resolve region is empty" draw errors (explained, see the backlog entry)
- [x] Each chosen enhancement gets a setting and a default

Feasibility: mixed. Resolution, filtering and AA are mostly host-side and
cheap. HUD placement, FOV and frame rate mean changing game code and need
research per item.

## 0.5 – Multiplayer over IP

Goal: two or more players on the port can play versus matches without Xbox Live.
Plan (decided 2026-11-14):

- **0.4.99: mouse-navigable menus** (done; the leftovers are in the minor backlog).
- **0.5.0: SYSTEM LINK working between two copies of the game** (done: a match starts and runs; the in-match checks are open below) running on the same PC or on a LAN. The
  game already has a SYSTEM LINK path (the console version found another console over Ethernet): its
  screen opens since 0.4.98 (ENTER MATCH finds no sessions, CREATE MATCH opens the rules screen), so the
  work is to make a created match visible to a second copy and to run a match.
- **0.5.1: connect by IP address** (done: the "Xbox Live" button is ONLINE; two copies on one PC tested), **and possibly
  peer-to-peer matchmaking** (a way to find matches without typing an address; needs a small server: see the CHANGELOG 0.5.1 notes).

- [ ] Open bug: the PAINT image editor's layer rows ignored the mouse once (one full run, 0.5.31); cause unproven, not reproduced; on the next failure read the "layer list" / "past the" lines in work/fail_ACSIS_PAINT__EMBLEM_and_EDIT_IMAGE.log
- [ ] Research: what the game's online mode needs from Xbox Live (sign-in, sessions, matchmaking, NAT, voice) and what the SDK already provides for networking
- [x] Research: whether the game has any LAN/system-link path, or is Live-only (it has one: MULTIPLAYER > SYSTEM LINK > ENTER MATCH / CREATE MATCH; split-screen also exists)
- [x] 0.5.0: two copies on one PC see each other's created match (system link discovery: the SDK's sockets, broadcast, XNet key/address calls) (done in 0.4.99a: ENTER MATCH finds a created match, see the CHANGELOG)
- [x] 0.5.0: join the match and reach the lobby (two copies on one PC, 0.4.99a; tools\mp2.ps1)
- [x] 0.5.0: READY, START and the mission loads on both copies (0.4.99b)
- [x] 0.5.1: the "Xbox Live" button of the MULTIPLAYER menu is ONLINE: lit, with its own help text; it asks for the host's address with the on-screen keyboard (empty = host) and goes on to the SYSTEM LINK screen; the search is sent to that address, the host answers whoever searched, and the lobby calls the match ONLINE MATCH (two copies on one PC, mouse and pad, also with a host that announces a private address; tools\mp2.ps1 -Online [-Announce])
- [x] 0.5.37: ONLINE through one UDP port (`tunnel.h`), tried with two copies on one PC
- [ ] 0.5.37: players who joined reach each other through the host: written, but in this game never tried with three players; and the host's one forwarded port was never tried on a router
- [x] 0.5.41: the matchmaking server over HTTPS, with three kinds of certificate: runs on the project's NAS; a whole match through it (two copies on one PC)
- [ ] ONLINE over a real network: two PCs with a router between them (the host forwards UDP 5003, or both use a VPN such as Radmin / ZeroTier / Tailscale), and three or more players
- [x] 0.5.4: the ONLINE menu's title strip reads ONLINE (the picture in match.xpr is rebuilt at install time); RANKED MATCH, TRADE and LEADERBOARDS say they are not available
- [ ] 0.5.4: the SYSTEM LINK title picture (shown while ONLINE searches or hosts) still says SYSTEM LINK; same texture atlas (texture 1)
- [x] 0.5.0: a full match between two copies on one PC (2026-12-05, ONLINE, PARABOLIC GROVE): damage crosses, YOU LOSE / MATCH RESULTS agree on both copies, OK returns to the lobby (mouse fixed in 0.5.30). "Copy B draws its AC black" is not a bug: the black AC is copy A's YODA, whose paint is black in the garage too
- [ ] Both players forced onto the same regulation version
- [x] 0.5.1: direct connection by IP address (the ONLINE button; tested with two copies on one PC)
- [x] 0.5.5: matchmaking + leaderboard server (serverc4_server.py, tested): listings with heartbeat, results counted when both players agree
- [x] 0.5.6: the game's side of matchmaking: server address in the form, MATCHMAKING row, QUICK / CUSTOM MATCH join the server's first match, the host lists its match and heartbeats, joining registers (watched with the server on the TrueNAS)
- [x] 0.5.7: a list of matches to choose from (CUSTOM MATCH with MATCHMAKING): JOIN / REFRESH / BACK, mouse, pad and keyboard (watched with the mouse)
- [x] 0.5.8: a join fills the listing on the server (2 / 2, off the list); open: a joiner who leaves does not reopen the slot, and the host's match start is not reported
- [x] 0.5.9: LEADERBOARDS screen from the server; the server keeps win / loss / draw and the result screen's numbers (kills, deaths, time, AP)
- [x] 0.5.10: the game reports win / loss (draw guessed) from the MATCH RESULTS screen; a real match was counted on the server
- [x] 0.5.11: match time and AP sent (own values at +1252 / +1440 of the result screen object)
- [x] 0.5.12: wheel scrolls the match list and LEADERBOARDS (watched with 12 pilots)
- [x] 0.5.14: per-pilot history (GET /v1/pilots/<name>) and a pilot page in the game: choose a LEADERBOARDS row (watched with the mouse and the pad); deployed
- [x] 0.5.13: kills / deaths from the result screen's AP 0 (1 VS 1); PARABOLIC GROVE is a map where two copies fight (hold_pad.ps1)
- [x] 0.5.15: a draw seen in the game: two copies on a default profile (same preset AC, 45670 AP each, 3 MIN, pad idle) ended 3:00 with DRAW on both result screens (both records carry the 0x37 flag); the hook now reports "draw" (it said "loss" before); A's draw report reached the server ("waiting for the other player")
- [x] 0.5.20 to 0.5.29: menu test suite (tools\menu_suite.ps1, cases in tests\menu_cases.ps1; -Only, -Split, -NoRetry): run it between builds. 669 cases; what it cannot check is listed at the end of the minor backlog
- [ ] backlog (testing): watch a draw COUNTED on the server: copy B must join through the server (set mode=2 in C:\Users\GW2\ac4_prof_b\online.txt before launching; mode=0 joins by IP and B reports "not a listed match"), and A needs list=1 in C:\Users\GW2\ac4_prof_a\online.txt; then check the leaderboard's draws column and the pilot page (a DRAW row)
- [ ] backlog (testing): team matches (kills above 1); a rematch in the same lobby is not reported; the game's own RankingBoard / vsresult layouts fed by the server's data (stats enumerators)
- [x] 0.5.41: matchmaking without port forwarding (`relay_core.h`, `server/ac4_relay.py`): tests pass on simulated routers; whole matches through the NAS, direct and passed on by the server (two copies on one PC)
- [ ] The same between two internet connections
- [ ] Decide where a server for everybody runs
- [ ] 0.5.1: possibly peer-to-peer matchmaking (finding matches over the internet, NAT traversal)
- [ ] Stand in for the Live services the lobby depends on if they turn out to be needed (profile sign-in, "latest regulations" gate)
- [ ] Two real PCs: a full match (a real LAN broadcast is untested; ac4_net_ip / ac4_net_peers are for two copies on one PC, with nothing set the PC's LAN address is used). Also not watched on one PC: the other AC on screen during a fight

Open, added 2026-12-14. Connection and its tests:

- [ ] Both ports: run the strangers connection test (`tests/tunnel/strangers.py`) again; there is no result for the current code
- [ ] The two-copy test script (`tools/mp2.ps1`): CUSTOM MATCH through a server still stops at the match list
- [ ] Windows Firewall has two Block rules on the AC4 test build, which will likely stop another PC from joining a match: settle this before the test with two PCs

The server:

- [x] A guide for whoever runs a server, for the choice between DuckDNS, the public IP address and a self-signed certificate (server/README.md)

Feasibility: the riskiest milestone. The game's netcode was written for Xbox
Live peer-to-peer sessions, and none of that is tested in this port. Treat it
as a research project first; it may turn out to be impractical.

## 0.6 – Modding framework (stretch)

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
- [x] A build that runs from a clean folder with only the player's own game files (0.5.31: a fresh clone on this PC, up to the title menu; not tried on a second PC)
- [x] Build scripts with no machine-specific paths (configure.bat, build.bat; some test tools still name this PC's folders)
- [ ] Release build configuration verified (0.5.31: builds and reaches the title menu; nothing past it, and the menu suite has not been run on it)
- [x] Player-facing instructions (PLAYING.md; the online router step is untested)
- [ ] Flip the default of `ac4_skip_logos` to false for the release (it is on for now while testing; the logos are part of the
      original game, so a release should play them unless the player turns the skip on)

Added 2026-12-14. Testing:

- [ ] Both ports: automated test runs on the PC the ports are made on
- [ ] Both ports: testing with controllers other than Xbox pads, and with AMD or Intel graphics

Release:

- [ ] Licensing: AC4 downloads a regulation file from archive.org by default, from an upload by a third party; not decided yet
- [ ] Four lines in the changelog and this roadmap still contain a personal folder path
- [ ] Both ports: finish the Facebook post

## Minor backlog

Small items that become 0.x.y releases as they are done.

- [x] Timeout on the regulation download so a bad connection can't stall the launch (5 s, runs in parallel with the launch)
- [x] Confirm a selected regulation stays selected after a restart (confirmed with 1.60)
- [x] Stop the settings overlay writing backslash paths that break `ac4.toml` (repaired at launch)
- [x] Check briefing and chapter videos pillarbox correctly (they didn't; fixed)
- [x] Controller mapping for pads SDL doesn't recognise (mapping list downloaded on first launch)
- [x] Investigate `MmAllocatePhysicalMemoryEx: bad protection bits` at startup (fixed; needs a mission played to confirm)
- [x] QUIT TO DESKTOP should ask for confirmation the same way QUIT TO TITLE does
- [x] Fuller VIDEO OPTIONS: resolution (listed from the system), display mode, texture filtering, variable refresh. No rendering engine choice: the SDK only has Direct3D 12. Monitor selection left out for now
- [x] Performance overlay (frame rate, detailed, SDK debug panel) selectable in VIDEO OPTIONS
- [ ] Controller kept in the background for non-Xbox pads (needs a custom input driver; the SDL driver clears its pads when the window loses focus)
- [ ] Players 2 to 4, what is left (sign-in and own save folders work and are on by default since 0.4.96, split-screen loads player 2's data): player 4 on screen not watched; the profile name and XUID calls still answer only for player 1 (`sub_8258AFD0`, `sub_8258B220`, `sub_82968EF0`). Pads stay on their own players (decided)
- [ ] Players 3 and 4: find out whether the game uses them at all (it is probably single-player apart from Live lobbies, which only ever read player 1). The SDK maps pad number N to player N for four players; a pad in slot 2 or 3 gets the same not-signed-in treatment as player 2. Check which user indexes the game polls (XamInputGetState calls) and whether a fourth pad does anything.
- [x] ~~SYSTEM LINK freezes the game~~ (fixed in 0.4.98: the SDK's WSAEventSelect stub left sockets blocking; see CHANGELOG)
- [x] Split-screen: player 2's own data loads (done in 0.4.98x to 0.4.98ze). Checked 2026-12-05 on 0.5.29: player 2's panel and SYSTEM screen show their own AC and cash; with a copy of a schematics file put in their profile for the test, their SCHEMATICS list shows those ACs (without one, only the default AC). Also checked with the two profiles swapped (player 1 without a schematics file, player 2 with the YODA save): player 2's list shows YODA and their other schematics, player 1's only the default AC. Run these cases alone with tools\menu_suite.ps1 -Split. A match started after player 2 picked another schematic (Wingzero) shows that AC; pause and quit return to the setup page
- [x] Mouse-navigable menus (0.4.99; slot lists and slider dragging still to do): move the highlight with the mouse, click to press, wheel or click on arrows to change values, drag sliders. Probably possible. The menus are driven by pad messages and every control has a rectangle in the layout (the same rectangles our patch edits), the game already has a call that puts the focus on a control by its id (`sub_824A6C08`) and a command for a button press (0x8036), and the SDK window reports mouse position and clicks. The work: turn the window position into layout coordinates (the menus are a 1280x720 area centred in the window, so ultrawide and resolution changes matter), find the control under the mouse on each screen (needs each dialog's list of buttons and their rects, including ours), and send focus, press and left/right messages. Sliders and selectors need a message for each step or a direct value set. Needs a decision on the cursor (show the system one over the menus only). Do after 0.4.9x settles.
- [x] ~~Mouse aims the camera directly (not through the stick)~~ (decided against: how fast the AC turns depends on its parts, so a mouse that sets the camera itself would skip that limit and out-turn a controller on the same build, which is unfair, most of all in versus. The mouse therefore stays a stick: full stick is the fastest turn the build allows. Done as far as it goes in 0.4.93: true angle, separate vertical speed, dead zone fix, MAX step)
- [ ] Hide the F-key developer overlays by default (left over from 0.3)
- [x] Mouse menus: remove the simulated key presses (0.5.33). The mouse writes no pad state: its keys go to the game's own once-a-frame key route (sub_8235E078) and PRESS START runs the title scene's own steps. The pad's A is the message 0x5801 and B 0x5800. Full suite 669 of 669. The keyboard's control mapping (keys read as a pad) is unchanged.
- [x] Mouse menus, the mission list grid's wheel now scrolls the view and leaves the selection alone (after 0.4.98w).
- [x] Mouse menus, PAINT's COLOR SET grid: the wheel turns the page (after 0.4.98w). Still to check: the remaining screens that use the wheel for Up / Down (tune rows, STABILIZER rows, option menus); buttons with nothing to scroll are fine as they are.
- [x] Remove the storage device options (CHANGE STORAGE hints, CHANGE SCHEMATIC / PAINT DATA STORAGE in GAME OPTIONS); there is only ever one device on PC
- [x] Show menus in 16:9 with bars at the sides, like the movies; only gameplay should fill an ultrawide display (gameplay = the player HUD exists)
- [x] Investigate the graphics errors (`Resolve region is empty`, `PM4_DRAW_INDX_2 ... Failed in backend`): they are rare, not logged every session. The only record is two pairs 84 ms apart in one session on 2026-11-11 (a 3-vertex rectangle-list draw in an EDRAM copy mode with an empty resolve region), during a mission, before the picture-shape changes of 0.3. None in the logs I could check since (several sessions on 2026-11-12, including missions). No visible effect was ever seen. If they come back, compare the log time with `[ac4] picture:` lines: the picture width changes when a mission starts or ends, which is the likely trigger
- [x] Mouse menus, ACSIS part picker arrows no longer send a pad press (0.4.98zj): the pad's Left / Right reach the menu root as {0x180, key} through sub_82386490(root, msg, 0, 0x10, 0x20). Method for the other pad-press items: log every function entry in the menu code during a real pad press (hook them all, compare with a quiet window) and read the call chain.
- [ ] Mouse menus, not re-tested after 0.4.98zk (menu keys now sent as {0x180, key} to the menu root): mission list tile click, PAINT COLOR SET grid, EDIT COLOR sliders, the X-menu part window arrows, the X / Y / middle / X1 mouse buttons, split-screen menus (all watched working before the change, or only partly since).
- [x] Mouse menus: START is no longer a simulated pad press (0.5.33): title screen, movies and side button 2.
- [ ] Mouse menus, left over: the DECAL placement screens (APPLY DECAL: move / scale / rotate, OK / Remove) are dialog-less and still pad / keyboard only; MOVE, LEVEL UP / DOWN and REMOVE on a filled decal slot were clicked but their effect was not confirmed on screen; decal placement (MOVE, LEVEL UP / DOWN on a real decal) and FINISH's YES / NO were only opened; clicking a COPY dialog row while its "name is identical" message is up re-opens the message (close it with a right click first).
- [x] 0.5.17: the on-screen keyboard, the connect and host forms, the match list, the leaderboard list and the pilot page (our overlay) are drawn with the game's own font: ac4_e1 from bind\us\app.000/.001 (tools/app_extract.py lists / extracts those files; the glyph table is the .ccm, the atlas a DXT5 texture), read from the game folder at run time (nothing of it in the repository), made a texture through the SDK's immediate drawer. If the font cannot be loaded the overlay falls back to ImGui's font
- [x] 0.5.16: the game's own LEADERBOARDS screen shows the server's ranking (--ac4_native_board=true, off by default): the game's RankingBoard opens through its container scene, and the Xbox Live statistics calls are taken over: the board's queued requests are run by our tick (the request NODE's update, not the request), the stats enumerators by rank / by player (sub_8258B160 / sub_8258B1C0) and XamEnumerate (sub_829B2C78) answer from /v1/leaderboard in the XUSER_STATS_READ_RESULTS layout, the reader is told each request finished (message 0x20 to sub_824CAFB8), and the first page is asked for with sub_824C8910. Watched: PilotB 1052, Raven 1024, Stinger 1000, Nightfall 976, PilotA 948 in the game's font
- [x] native board tested: pad up/down moves the highlight, scrolling works past five rows (30 fake rows: the up arrow shows, ranks run to 21, scroll bar moves), B returns to MULTIPLAYER; A on a row does nothing (no pilot page)
- [ ] backlog (native board): the mouse does nothing on it (no mouse mapping for these rows), X (SHOW GAMER CARD) untried, A on a row (the game's RankingDetail, needs the same takeover); (now the default; --ac4_native_board=false gives the ImGui list with the pilot page)
- [ ] On-screen keyboard (ac4_keyboard.cpp): checked with the pad, mouse and PC keyboard (SHIFT, Esc cancel, Enter accept, mouse OK); the game has one call site for it (sub_821A23D8), so AC NAME is the only caller seen. Not checked: a second pad typing for player 2.
- [ ] Investigate enemies disappearing at a distance (shelved, see "Notes: distant enemies disappearing" below)
- [ ] Re-test the entries removed from `ac4_functions.toml` if a "missing function" crash appears

Added 2026-12-14. Shared code and tools:

- [ ] Both ports: one shared core (input, performance overlay, relaunch, user data, crash log and notices), with a module of its own
      in each game for that game's differences
- [ ] Bring For Answer's frame profiler, and maybe its settings page, to AC4
- [ ] Both ports: decide whether the nightly job fixes clashes that are only in the changelog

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
- [ ] backlog (ACSIS mouse): the picture click equips on BASE and BOOSTER (watched) and WEAPON (pressed, but the test save had no weapon to switch to); the TUNE page not checked. The mouse menu items listed as not re-tested after 0.4.98zk are still unchecked except the part picker arrows (checked 2026-11-22)

- [ ] 0.5.24: a crash when the pointer hovers the OK of "Terminate battle simulation?" and one on RESTART in the TEST pause menu were seen once and not reproduced (stress cases are in the suite; 0.5.27 fixed the cause of the suite's other crashes and no run has crashed since, but these two were never reproduced to confirm they had the same cause); the pause-menu cases are timing-sensitive (the suite reruns a failed group once)
- [ ] 0.5.25 menu suite gaps: the DECAL placement (MOVE, LEVEL UP / DOWN) and the emblem editor's canvas have no state to read; the keyboard overlay's letter keys are only typed once
- [x] 0.5.29 full suite run: 662 of 662 without retries; the tutorial pause menu and split-screen cases pass in a full run
