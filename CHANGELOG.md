# Changelog

## Unreleased (towards 0.2.1)

Launch clean-up.

- The OK-only "Select a storage device to use for gameplay" notice after
  pressing START is skipped; the device is still selected automatically.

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
