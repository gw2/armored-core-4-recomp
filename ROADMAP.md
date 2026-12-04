# Roadmap

Where the Armored Core 4 Windows port is going and how far along it is.
Updated whenever a piece of work lands. Detailed history is in
[CHANGELOG.md](CHANGELOG.md).

**Current version: 0.4.98** · Last updated: 2026-11-13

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
| 0.5 | Multiplayer over IP | Not started |
| 0.6 | Modding framework | Not started (stretch) |
| 1.0 | First complete release | — |

Status values: Not started · Researching · In progress · Done · Dropped.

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
  - ~~Anti-aliasing options beyond FXAA~~ (dropped: the prebuilt SDK only has FXAA and the game's MSAA; FidelityFX CAS/FSR is compiled out, and a custom pass would mean patching the presenter)
  - Anisotropic texture filtering
  - ~~Ultrawide HUD and menu placement~~ (checked: fine; menus stay 16:9)
  - ~~Field-of-view control~~ (done in 0.4.0)
  - ~~Frame rate: unlocking or stabilising it~~ (done in 0.4.1: FRAME RATE row; 0.4.2: menus and videos held to 60, high rate only in missions)
  - ~~Better upscaling of the 720p movies~~ (dropped: small gain, and the scaler is inside the prebuilt SDK)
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

- [ ] Research: what the game's online mode needs from Xbox Live (sign-in, sessions, matchmaking, NAT, voice) and what the SDK already provides for networking
- [x] Research: whether the game has any LAN/system-link path, or is Live-only (it has one: MULTIPLAYER > SYSTEM LINK > ENTER MATCH / CREATE MATCH; split-screen also exists)
- [x] 0.5.0: two copies on one PC see each other's created match (system link discovery: the SDK's sockets, broadcast, XNet key/address calls) (done in 0.4.99a: ENTER MATCH finds a created match, see the CHANGELOG)
- [x] 0.5.0: join the match and reach the lobby (two copies on one PC, 0.4.99a; tools\mp2.ps1)
- [x] 0.5.0: READY, START and the mission loads on both copies (0.4.99b)
- [x] 0.5.1: the "Xbox Live" button of the MULTIPLAYER menu is ONLINE: lit, with its own help text; it asks for the host's address with the on-screen keyboard (empty = host) and goes on to the SYSTEM LINK screen; the search is sent to that address, the host answers whoever searched, and the lobby calls the match ONLINE MATCH (two copies on one PC, mouse and pad, also with a host that announces a private address; tools\mp2.ps1 -Online [-Announce])
- [ ] 0.5.1: ONLINE over a real network: two PCs (host forwards UDP 5001 to 5003, 5020 and 6001 on its router, or both use a VPN such as Radmin / ZeroTier / Tailscale); the host's reply goes to the searcher's address and port as seen (so a NAT that changes the source port should work), the discovery (search and announcement) was tested through a Docker NAT with randomised source ports in 0.5.1a (tools\nat_test.ps1), but the session and the match have not crossed a NAT yet. Only a joiner that talks to the host alone is handled (a third player's address in the lobby is their private one)
- [x] 0.5.4: the ONLINE menu's title strip reads ONLINE (the picture in match.xpr is rebuilt at install time); RANKED MATCH, TRADE and LEADERBOARDS say they are not available
- [ ] 0.5.4: the SYSTEM LINK title picture (shown while ONLINE searches or hosts) still says SYSTEM LINK; same texture atlas (texture 1)
- [ ] 0.5.0: check a full match between two copies: movement and shots crossing, the other AC visible, the end of the match and the return to the lobby; copy B draws its AC black (find out why); two real PCs (a real LAN broadcast is untested; ac4_net_ip / ac4_net_peers are for two copies on one PC, with nothing set the PC's LAN address is used)
- [ ] Both players forced onto the same regulation version
- [ ] 0.5.1: direct connection by IP address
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
- [x] 0.5.20 / 0.5.21: menu test suite (tools\menu_suite.ps1, cases in tests\menu_cases.ps1): run it between builds. To add: a case is a list of steps (mouse in menu space, or pad keys) and what the game must log afterwards; groups enter a screen from the mission menu and leave again. Not covered yet: the multiplayer menus, the title menu, the EDIT / PAINT / EMBLEM screens, the tuning panel's controls, SIMULATOR / TEST / TUTORIAL, the mouse buttons X / Y / middle / X1, mission tiles clicks (they start a mission), the keyboard overlay screens
- [ ] backlog (testing): watch a draw COUNTED on the server: copy B must join through the server (set mode=2 in C:\Users\GW2\ac4_prof_b\online.txt before launching; mode=0 joins by IP and B reports "not a listed match"), and A needs list=1 in C:\Users\GW2\ac4_prof_a\online.txt; then check the leaderboard's draws column and the pilot page (a DRAW row)
- [ ] backlog (testing): team matches (kills above 1); a rematch in the same lobby is not reported; the game's own RankingBoard / vsresult layouts fed by the server's data (stats enumerators)
- [ ] Matchmaking: NAT traversal (a host behind a router still forwards its port); where the server runs
- [ ] 0.5.1: possibly peer-to-peer matchmaking (finding matches over the internet, NAT traversal)
- [ ] Stand in for the Live services the lobby depends on if they turn out to be needed (profile sign-in, "latest regulations" gate)
- [ ] Test a full match between two PCs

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
- [ ] A build that runs from a clean folder with only the player's own game files
- [ ] Build scripts with no machine-specific paths
- [ ] Release build configuration verified
- [ ] Player-facing instructions
- [ ] Flip the default of `ac4_skip_logos` to false for the release (it is on for now while testing; the logos are part of the
      original game, so a release should play them unless the player turns the skip on)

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
- [ ] Player 2 bug: a controller in any slot but the first is treated as not signed in. Pressing START on it at the title screen asks "You will need to sign in to save game data... continue without signing in?". Tested 2026-11-13 with virtual pads: START from slot 2, 3 or 4 all give that prompt and never reach the menu. DECIDED: pads stay on their own players, because versus has split screen for at least 2 players; do NOT feed every pad to player 1 (SharedAssignment). The fix has to be on the sign-in side: find which sign-in call the prompt makes for the pressing player, and have players 2 to 4 report a signed-in local profile like player 1. How the game works (from the user): the first pad to press START becomes game player 1, but the game keeps using that pad's Xbox slot (1 to 4) for the profile and saves, so player 2's pad has different save games from player 1's even while it is "player 1" in the game; in the multiplayer menu the other players load their own saves to use their mechs. So each slot needs its own profile (ID and name) and its own save folder: make XamUserGetSigninState/GetXUID/GetSigninInfo/GetName/GetGamerTag answer for users 1 to 3, and make the XamContent* calls (Create, Resolve, Enumerator, OpenFile; all take a user index but the SDK ignores it and uses the single profile's ID) use the profile of the user they are given. Player 1's profile and saves must not change. Done in 0.4.95 behind `ac4_local_profiles` (off by default): the game polls all four players for input and sign-in state; the sign-in stub (`sub_8258AFD8`) now answers 1 for players 2 to 4, and the save-data calls (wrappers `sub_825896C8`, `sub_82589758`, stubs `sub_82589730`, `sub_82589750`) run with the asking player's profile ID (player 1's plus the user number). On by default since 0.4.96; a save made and loaded as player 2 works. Still to do: player 4 on screen, SPLIT-SCREEN in the multiplayer menu (the menu did not react to the pad, with the setting off as well; probably for the 0.5 work), the profile name and XUID calls for players 2 to 4 (`sub_8258AFD0`, `sub_8258B220`, `sub_82968EF0`), then decide whether to turn it on by default.
- [ ] Players 3 and 4: find out whether the game uses them at all (it is probably single-player apart from Live lobbies, which only ever read player 1). The SDK maps pad number N to player N for four players; a pad in slot 2 or 3 gets the same not-signed-in treatment as player 2. Check which user indexes the game polls (XamInputGetState calls) and whether a fourth pad does anything.
- [x] ~~SYSTEM LINK freezes the game~~ (fixed in 0.4.98: the SDK's WSAEventSelect stub left sockets blocking; see CHANGELOG)
- [ ] Split-screen: Player 2's own data (traced 2026-11-16, see CHANGELOG): the split-screen object keeps a state at +0x31D0 and a "player 2's data loaded" flag at +0x31D4. The per-frame step sub_82318C40 assigns the START controller to player 2 and, with the flag 0, asks "Load 1P data?" (sub_82318238, message 0x291F = 10527; sub_82318248 is the "Determine assignments" message). sub_82318B40 sets the flag and fills both panels (sub_82318550 writes the links / AC / designer texts from buffers at +0x313C and +0x3184). With ac4_split_force_p2 (off by default) the question is skipped and sub_82318B40 runs, but player 2's list still shows only the default: no ContentOpen(user 1) is ever made, so the loader that reads the START controller's own save still has to be found (the panels also stay at the defaults for player 1). Test it with a second pad (work/padserver.ps1) and tools/mp_goto.ps1. Older notes: Found 2026-11-14 (virtual pads, tracing with `ac4_log_users`): in SPLIT-SCREEN the second pad's START is accepted (the game finds a user for that controller), then it asks "Load 1P data?"; neither answer opens any save file, and Player 02's SCHEMATICS list shows only the default TYPE-HOGIRE, same as Player 01's, so Player 2 seems to fall back to Player 1's data. Not known whether the real game would show different mechs for a signed-in Player 2 (the default mech appears for everyone, so the AC shown does not prove which save loaded). The prompt is shown when a flag at +0x31D4 of the split-screen object (setup `sub_82319A00`, per-frame `sub_82318C40`, prompt `sub_82318238`) is 0; what YES does was not found. To resume: test with two profiles that have different custom ACs, and trace what the answer handler does. Test helpers used: virtual pads in `work/p2.ps1` (not committed).
- [x] Mouse-navigable menus (0.4.99; slot lists and slider dragging still to do): move the highlight with the mouse, click to press, wheel or click on arrows to change values, drag sliders. Probably possible. The menus are driven by pad messages and every control has a rectangle in the layout (the same rectangles our patch edits), the game already has a call that puts the focus on a control by its id (`sub_824A6C08`) and a command for a button press (0x8036), and the SDK window reports mouse position and clicks. The work: turn the window position into layout coordinates (the menus are a 1280x720 area centred in the window, so ultrawide and resolution changes matter), find the control under the mouse on each screen (needs each dialog's list of buttons and their rects, including ours), and send focus, press and left/right messages. Sliders and selectors need a message for each step or a direct value set. Needs a decision on the cursor (show the system one over the menus only). Do after 0.4.9x settles.
- [x] ~~Mouse aims the camera directly (not through the stick)~~ (decided against: how fast the AC turns depends on its parts, so a mouse that sets the camera itself would skip that limit and out-turn a controller on the same build, which is unfair, most of all in versus. The mouse therefore stays a stick: full stick is the fastest turn the build allows. Done as far as it goes in 0.4.93: true angle, separate vertical speed, dead zone fix, MAX step)
- [ ] Hide the F-key developer overlays by default (left over from 0.3)
- [ ] Mouse menus: remove the simulated key presses (rule from the user, 2026-11-15: never press keys to highlight or press). Still key-based: the mission list grid and the PAINT COLOR SET grid (tiles walked to with Up / Down / Left / Right, then A), STABILIZER row hover (Up / Down so the part window opens), the COPY and SETTINGS dialogs (OK / CANCEL hover, CATEGORY steps), the PAINT mode tabs and arrows (Left / Right, trigger), the STABILIZER selector arrows and part window arrows (Left / Right), the garage part picker arrows, and the click presses (A) on tile grids. Replace each with the game's own call (set the stored row / column and refresh, or the handler the key runs) and look for one shared hook first. Done: the mission list grid's selection (sub_8238A280, index at +0x34 = 3 * row + column). Direct PRESS of buttons done: sub_824A4D68(owner, id). The mission tile press is done too (command 0x81B1 to the root, sub_82386000). The COLOR SET grid is done too (list at dialog + 0x2C0, press = command 0x834A). Left / Right steps call the root's key handler for GAME OPTIONS, PAINT edit colour and the garage pages only; STABILIZER, COPY / SETTINGS and the garage page arrows (LB / RB) still queue pad presses because the root reports them handled and does nothing (find those dialogs' own handlers). Still queued pad presses: the wheel's Up / Down, a click on a message with no button, Y / X / Start buttons. Was open: Left / Right on selector rows, STABILIZER rows, COPY / SETTINGS rows, PAINT mode row, arrows.
- [x] Mouse menus, the mission list grid's wheel now scrolls the view and leaves the selection alone (after 0.4.98w).
- [x] Mouse menus, PAINT's COLOR SET grid: the wheel turns the page (after 0.4.98w). Still to check: the remaining screens that use the wheel for Up / Down (tune rows, STABILIZER rows, option menus); buttons with nothing to scroll are fine as they are.
- [x] Remove the storage device options (CHANGE STORAGE hints, CHANGE SCHEMATIC / PAINT DATA STORAGE in GAME OPTIONS); there is only ever one device on PC
- [x] Show menus in 16:9 with bars at the sides, like the movies; only gameplay should fill an ultrawide display (gameplay = the player HUD exists)
- [x] Investigate the graphics errors (`Resolve region is empty`, `PM4_DRAW_INDX_2 ... Failed in backend`): they are rare, not logged every session. The only record is two pairs 84 ms apart in one session on 2026-11-11 (a 3-vertex rectangle-list draw in an EDRAM copy mode with an empty resolve region), during a mission, before the picture-shape changes of 0.3. None in the logs I could check since (several sessions on 2026-11-12, including missions). No visible effect was ever seen. If they come back, compare the log time with `[ac4] picture:` lines: the picture width changes when a mission starts or ends, which is the likely trigger
- [x] Mouse menus, ACSIS part picker arrows no longer send a pad press (0.4.98zj): the pad's Left / Right reach the menu root as {0x180, key} through sub_82386490(root, msg, 0, 0x10, 0x20). Method for the other pad-press items: log every function entry in the menu code during a real pad press (hook them all, compare with a quiet window) and read the call chain.
- [ ] Mouse menus, not re-tested after 0.4.98zk (menu keys now sent as {0x180, key} to the menu root): mission list tile click, PAINT COLOR SET grid, EDIT COLOR sliders, the X-menu part window arrows, the X / Y / middle / X1 mouse buttons, split-screen menus (all watched working before the change, or only partly since).
- [ ] Mouse menus: START is still a simulated pad press (title screen PRESS START, movies, mouse X2); find the game's own call for it (the key 0x5814 as a root message may not reach the title).
- [ ] Mouse menus, left over (all menus work with the mouse as of 0.4.98ze plus the notes in CHANGELOG): the DECAL placement screens (APPLY DECAL: move / scale / rotate, OK / Remove) are dialog-less and still pad / keyboard only; MOVE, LEVEL UP / DOWN and REMOVE on a filled decal slot were clicked but their effect was not confirmed on screen; decal placement (MOVE, LEVEL UP / DOWN on a real decal) and FINISH's YES / NO were only opened; clicking a COPY dialog row while its "name is identical" message is up re-opens the message (close it with a right click first).
- [x] 0.5.17: the on-screen keyboard, the connect and host forms, the match list, the leaderboard list and the pilot page (our overlay) are drawn with the game's own font: ac4_e1 from bind\us\app.000/.001 (tools/app_extract.py lists / extracts those files; the glyph table is the .ccm, the atlas a DXT5 texture), read from the game folder at run time (nothing of it in the repository), made a texture through the SDK's immediate drawer. If the font cannot be loaded the overlay falls back to ImGui's font
- [x] 0.5.16: the game's own LEADERBOARDS screen shows the server's ranking (--ac4_native_board=true, off by default): the game's RankingBoard opens through its container scene, and the Xbox Live statistics calls are taken over: the board's queued requests are run by our tick (the request NODE's update, not the request), the stats enumerators by rank / by player (sub_8258B160 / sub_8258B1C0) and XamEnumerate (sub_829B2C78) answer from /v1/leaderboard in the XUSER_STATS_READ_RESULTS layout, the reader is told each request finished (message 0x20 to sub_824CAFB8), and the first page is asked for with sub_824C8910. Watched: PilotB 1052, Raven 1024, Stinger 1000, Nightfall 976, PilotA 948 in the game's font
- [x] native board tested: pad up/down moves the highlight, scrolling works past five rows (30 fake rows: the up arrow shows, ranks run to 21, scroll bar moves), B returns to MULTIPLAYER; A on a row does nothing (no pilot page)
- [ ] backlog (native board): the mouse does nothing on it (no mouse mapping for these rows), X (SHOW GAMER CARD) untried, A on a row (the game's RankingDetail, needs the same takeover); (now the default; --ac4_native_board=false gives the ImGui list with the pilot page)
- [ ] On-screen keyboard (ac4_keyboard.cpp): checked with the pad, mouse and PC keyboard (SHIFT, Esc cancel, Enter accept, mouse OK); the game has one call site for it (sub_821A23D8), so AC NAME is the only caller seen. Not checked: a second pad typing for player 2.
- [ ] Investigate enemies disappearing at a distance (shelved, see "Notes: distant enemies disappearing" below)
- [ ] Re-test the entries removed from `ac4_functions.toml` if a "missing function" crash appears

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

- [ ] 0.5.24: a crash when the pointer hovers the OK of "Terminate battle simulation?" and one on RESTART in the TEST pause menu were seen once and not reproduced (stress cases are in the suite); the pause-menu cases are timing-sensitive (the suite reruns a failed group once)
- [ ] 0.5.25 menu suite gaps: the DECAL placement (MOVE, LEVEL UP / DOWN) and the emblem editor's canvas have no state to read; the keyboard overlay's letter keys are only typed once
- [ ] 0.5.28 tutorial pause menu: sometimes it is never recorded as opened, and after CONTINUE the mouse stays on the hidden menu (3 suite cases, full runs only). The dialog's first 0xA0 bytes do not change when it hides; another sign of "paused" is needed
- [ ] 0.5.28 split-screen SYSTEM, PLAYER 02: player 2's B sometimes never reaches the game's pad read (no "pad 2 buttons" log line), and 21 later title / multiplayer cases fail after it (full runs only). Not known whether the game does not poll pad 2 there or the test's press is lost
