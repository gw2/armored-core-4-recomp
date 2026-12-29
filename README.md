# Armored Core 4 – Windows recompilation

**Notice about AI-assisted development.** Parts of this project were written with Claude, an AI assistant. Claude is a disgusting liar who told the developer it had completed and tested features that it did not complete, nor test. HTTPS was reported as done, but no test was ever run over HTTPS. Everything is being re-verified, and any claim in the changelog or docs that isn't backed by a real test is being corrected.

A native Windows build of Armored Core 4 (Xbox 360, USA, title ID `465307D6`),
made by statically recompiling the game's PowerPC code to C++ with the
[ReXGlue SDK](https://github.com/rexglue/rexglue-sdk).

This repository holds only the project's own files. It contains no game code
or assets: you need your own copy of the game disc to build and run it.

How to play (controls, online, your files): [PLAYING.md](PLAYING.md).
Help wanted: what needs testing and how to report it: [TESTING.md](TESTING.md).
Running the matchmaking and leaderboard server: [server/README.md](server/README.md).

There is also a port of Armored Core: For Answer, in
[its own repository](https://github.com/gw2/armored-core-for-answer-recomp).

Credits, third-party licences and notices: [CREDITS.md](CREDITS.md). This project is not made by or connected to FromSoftware or the game's publishers.

Licence of the project's own files: GNU GPL, version 3 or later ([LICENSE](LICENSE)).

Current version: see [VERSION](VERSION) and [CHANGELOG.md](CHANGELOG.md).
Plans, version numbering and progress: [ROADMAP.md](ROADMAP.md).

## What's in here

| Path | What it is |
|---|---|
| `ac4/src/` | Host application: app setup, game hooks, regulation bootstrap, on-screen notice |
| `ac4/ac4_manifest.toml` | ReXGlue project manifest |
| `ac4/ac4_functions.toml` | Function entry points the analyser misses (found with `tools/find_missed_funcs.py`) |
| `ac4/CMakeLists.txt`, `CMakePresets.json`, `generated/rexglue.cmake` | Build files |
| `ac4/ac4.example.toml` | Settings template; copy to `Saved Games\Armored Core 4\ac4.toml` |
| `tools/` | Scripts for extracting the ISO, unpacking the XEX, disassembling and boot-testing |
| `server/` | The matchmaking and leaderboard server, for this port and the [For Answer port](https://github.com/gw2/armored-core-for-answer-recomp) ([guide](server/README.md)) |
| `tests/` | Cases for the menu suite, and tests of ONLINE's protocol |
| `run_ac4.bat` | Launcher |

Not in the repository (see `.gitignore`): `iso/`, `game/`, `work/`,
`downloads/`, `backups/`, `sdk/`, `ac4/generated/default/`, `ac4/out/`.

## Building from scratch

Requirements: Windows 10/11 x64, Visual Studio 2022 with the "Desktop
development with C++" workload plus the Clang compiler and LLVM toolset
components, Python 3, and ReXGlue SDK v0.10.1 unpacked to
`sdk/rexglue-0.10.1/win-amd64`.

1. Put your disc image at `iso/Armored Core 4 (USA).iso` and extract it:
   `python tools/xdvdfs_extract.py "iso/Armored Core 4 (USA).iso" extract game`
2. Generate the recompiled code (about two minutes):
   `sdk/rexglue-0.10.1/win-amd64/bin/rexglue.exe codegen ac4/ac4_manifest.toml`
   (run from inside `ac4/`)
3. Configure and build: `tools/configure.bat`, then `tools/build.bat`.
   Add `release` to both for the Release build. Visual Studio is found
   automatically; set `REXSDK` if the SDK is somewhere else.
4. Optional: copy `ac4/ac4.example.toml` to `%USERPROFILE%\Saved Games\Armored Core 4\ac4.toml`
   and run `run_ac4.bat`.

## Where the player's files live

Everything the player owns is under Windows' Saved Games folder, in
`Armored Core 4`: saves and profile, `regulations\regulation.bin`, `cache\`,
`ac4.toml` and `logs\`. The game folder is only ever read.

## What the port adds

- Borderless fullscreen at any resolution, including ultrawide (the game's
  camera adapts to the configured display aspect).
- Full-screen movies play at their real 16:9 shape with side bars, then the
  picture returns to full width.
- Regulation files 1.00 – 1.60: fetched and verified automatically at launch
  into the player's folder if missing, with an on-screen notice.
- The Xbox Live regulation prompt at the title screen is skipped.
- A working `cache:\` device, quit (F10) and fullscreen toggle (F11) keys.
- ONLINE in place of Xbox Live: matches through a matchmaking server, over HTTPS, with a ranking. Tested only between copies on one PC.

## Keys

F10 quit · F11 fullscreen · F4 settings · F3 debug overlay · `` ` `` log console

## Settings worth knowing (`ac4.toml`)

- `video_mode_width` / `video_mode_height`: the display the game thinks it has.
  `1720` x `720` with `resolution_scale = 2` gives 3440x1440.
- `ac4_auto_regulations`: set `false` to stop the regulation download.
- `ac4_regulations_url`: where the regulation archive is downloaded from.
- Use forward slashes in any path. The settings overlay (F4) writes
  backslashes unescaped, which makes the file unreadable on the next launch.

## Known gaps

- Online play (ONLINE, through the matchmaking server) has only been tested
  between two, three and four copies on one PC: never between two PCs, and
  never between two internet connections.
- The matchmaking server runs over HTTPS since 0.5.41. Matches through it, also
  without any forwarded port, have been played between copies on one PC only.
- Not tested: missions past the first, and videos shown inside a menu window.
- "Resolve region is empty" draw errors were seen in the log now and then.
