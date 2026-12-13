# Credits and notices

## The games

Armored Core 4 is the work of FromSoftware; its name, its code and everything in it belong
to its owners. This project is not made by, approved by or connected to them. This repository
holds none of the game's code or files (see `.gitignore`): you build it from your own copy
of the disc. The recompiled code is made on your PC and never leaves it.

## What the port is built on

- **[ReXGlue SDK](https://github.com/rexglue/rexglue-sdk)** (v0.10.1), copyright (c) 2026
  Tom Clay, BSD 3-clause licence. It is the recompiler (`rexglue codegen`) and the runtime
  this port links against. Its licence says portions are derived from the
  **[Xenia](https://xenia.jp)** project, copyright (c) 2022 Ben Vanik and Xenia project
  contributors. The SDK is not part of this repository: you download it yourself. What it
  brings along has its own licences, kept in the SDK's `licenses` folder and in its source
  tree. Among them: SDL3 (zlib), Dear ImGui (MIT), {fmt} (MIT), FFmpeg's libavcodec and
  libavutil (LGPL), Tracy, mspack, utf8cpp and the DirectX Shader Compiler.
- The host application in `ac4/src` uses the SDK's headers and classes
  (the app, hooks, ImGui drawer and logging).

## Tools and test scripts

- **[ViGEmBus](https://github.com/nefarius/ViGEmBus)** (BSD 3-clause, copyright (c)
  Nefarius Software Solutions e.U.) and its .NET client library
  **[Nefarius.ViGEm.Client](https://github.com/nefarius/ViGEm.NET)** (MIT, copyright (c)
  Nefarius Software Solutions e.U.): the virtual Xbox pads the test scripts use so the real
  keyboard and pad stay free. Not included.
- **[vJoy](https://github.com/shauleiz/vJoy)** (MIT, copyright (c) 2017 Shaul Eizikovich):
  the controller code recognises this virtual joystick so that it does not take a player's
  slot. Not included.
- **[Capstone](https://www.capstone-engine.org/)** (BSD 3-clause, copyright (c) 2013
  COSEINC): `tools/disasm.py` uses it to disassemble PowerPC. Not included
  (`pip install capstone`).
- File formats read by the tools in `tools/` (XDVDFS and STFS packages, the XEX2
  executable, XPR2 textures, BND3 archives, DRB layouts and others) were worked out from the
  community's public documentation and from the files themselves. The tools are written
  for this project.
- `tools/xtex.py` (texture untiling) uses the Xbox 360 GPU's 2D tiled address layout, long known from the XDK's
  `XGAddress2DTiledOffset`. It is published in the public-domain
  **[crunch](https://github.com/BinomialLLC/crunch)** library (`inc/crn_decomp.h`) and is also used by
  **[Xenia](https://github.com/xenia-project/xenia)** (BSD licence, copyright (c) 2015 Ben Vanik).
- `tools/xex_unpack.ps1` needs the Xbox 360 retail XEX key, which this repository does not
  contain; you pass it in yourself.

- The matchmaking server in `server/` runs on Python's standard library only (the official `python:3.13-slim` Docker image,
  Python Software Foundation licence).
- The server's HTTPS setup runs **[Caddy](https://caddyserver.com/)** (the official `caddy:2-alpine` Docker image, Apache
  licence 2.0), which gets its certificates from [Let's Encrypt](https://letsencrypt.org/). Not included.
- The secrets of ONLINE's connection (`tunnel_core.cpp`) rest on
  **[SipHash](https://www.aumasson.jp/siphash/siphash.pdf)** by Jean-Philippe Aumasson and Daniel J. Bernstein; the code
  is written for this project from their paper.

## Licences and what is shared

Nothing from the projects above is copied into this repository, except where a line above says so; they are used
from your own copies. If you give out a build of the port, the licences of what is inside it apply to that build: the
ReXGlue SDK's BSD 3-clause licence and its Xenia notice, and the licences of the libraries the SDK links (see the SDK's
`licenses` folder), including FFmpeg's LGPL.

## Downloaded when the game runs

- The controller mapping list, `gamecontrollerdb.txt`, from the community's
  **[SDL_GameControllerDB](https://github.com/mdqinc/SDL_GameControllerDB)** (zlib licence), fetched into the player's own
  folder when it is missing (`ac4_auto_controller_db`, `ac4_controller_db_url`).
- The regulation files 1.00 to 1.60 are not in this repository. The game fetches them at
  launch from a public archive.org item (`AC4REG1.60`, put there by a third party) into the
  player's own folder, and checks their size and hash. The files belong to their owners.

## This project

Written by GW2 with the help of Claude (Anthropic). Copyright (C) 2026 GW2.

The project's own files are free software: you can redistribute them and change them under
the terms of the GNU General Public License as published by the Free Software Foundation,
version 3 or (at your option) any later version. They come without any warranty. The text
of the licence is in [LICENSE](LICENSE).

The licence is for the project's own files only. It gives no rights to the game, nor to the
code that is recompiled from it on your PC.
