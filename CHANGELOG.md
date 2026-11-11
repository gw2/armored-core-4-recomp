# Changelog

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
