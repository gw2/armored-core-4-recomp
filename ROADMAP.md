# Roadmap

Where the Armored Core 4 Windows port is going and how far along it is.
Updated whenever a piece of work lands. Detailed history is in
[CHANGELOG.md](CHANGELOG.md).

**Current version: 0.4.0** · Last updated: 2026-11-12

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
| 0.4 | Graphical enhancements | In progress |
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

- [ ] Decide which of these are in scope:
  - Higher internal resolution (already works through `resolution_scale`)
  - Anti-aliasing options beyond FXAA
  - Anisotropic texture filtering
  - ~~Ultrawide HUD and menu placement~~ (checked: fine; menus stay 16:9)
  - ~~Field-of-view control~~ (done in 0.4.0)
  - Frame rate: unlocking or stabilising it, if the game logic allows
  - Better upscaling of the 720p movies
- [ ] Fix or explain the "Resolve region is empty" draw errors
- [ ] Each chosen enhancement gets a setting and a default

Feasibility: mixed. Resolution, filtering and AA are mostly host-side and
cheap. HUD placement, FOV and frame rate mean changing game code and need
research per item.

## 0.5 – Multiplayer over IP

Goal: two or more players on the port can play versus matches by entering an
IP address or joining over LAN, with no Xbox Live.

- [ ] Research: what the game's online mode needs from Xbox Live (sign-in, sessions, matchmaking, NAT, voice) and what the SDK already provides for networking
- [ ] Research: whether the game has any LAN/system-link path, or is Live-only
- [ ] Stand in for the Live services the lobby depends on (profile sign-in, session create/join, the "latest regulations" gate)
- [ ] Direct connection by IP address, then LAN discovery if practical
- [ ] Both players forced onto the same regulation version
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
- [ ] Hide the F-key developer overlays by default (left over from 0.3)
- [x] Remove the storage device options (CHANGE STORAGE hints, CHANGE SCHEMATIC / PAINT DATA STORAGE in GAME OPTIONS); there is only ever one device on PC
- [x] Show menus in 16:9 with bars at the sides, like the movies; only gameplay should fill an ultrawide display (gameplay = the player HUD exists)
- [ ] Investigate the graphics errors logged each session (`Resolve region is empty`, `PM4_DRAW_INDX_2 ... Failed in backend`); no visible effect seen so far
- [ ] Re-test the entries removed from `ac4_functions.toml` if a "missing function" crash appears

## After 1.0

- Chromehounds
