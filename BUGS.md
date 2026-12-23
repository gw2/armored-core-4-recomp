# Bugs found and not fixed yet

Each one says when it was found, what was run, and what was seen. Fixed ones are removed and named in CHANGELOG.md.

## VIDEO OPTIONS: a DISPLAY MODE change freezes the game for about 25 s

- Found 2026-12-17 by the menu suite's VIDEO OPTIONS group on its own (`tools\run_tests.ps1 -Menus -Mouse -MenuOnly '^SYSTEM: VIDEO OPTIONS$'`,
  one test copy with its own pad and test input).
- After DEFAULT and OK had made the copy BORDERLESS at the screen's size, each later DISPLAY MODE change (BORDERLESS to WINDOWED, then
  WINDOWED to BORDERLESS) left the game not answering for about 25 s ("the game took 25.1 s to answer" on three cases in a row).
- Not fixed (2026-12-17: only to be written down). The menu suite lists it as a SLOW answer in each run.

## Server: a pilot's page by name shows only one of two pilots with the same name

- Fixed in the code 2026-12-23 (branch anti-cheat): the server gives a name once, a second "Heero" becomes "Heero 2", also those already
  there. The server's own tests pass. Not tried in the games or on the NAS yet: `-SameSave` and `-Draw` check it.
- Found 2026-12-15 by `tools\same_save_test.ps1 -Server acmp.duckdns.org` (two copies on one PC on the same save, both registered as
  "Heero", through the real menus and the server on the NAS over HTTPS).
- The leaderboard lists both pilots called "Heero" (rank 6, rating 1012, 1 win; rank 10, rating 988, 1 loss), but
  `GET /v1/pilots/Heero` answers with only one of them (the winner), and its recent match shows the opponent as "Heero" too. The
  other pilot's page cannot be reached. The same holds for For Answer (`game=acfa`).
- Names are not unique on the server (`POST /v1/players` takes any name), so this can happen to any two players who pick one name.
- Left as it is for now (2026-12-15): do not fix it now.
