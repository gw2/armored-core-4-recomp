# Bugs found and not fixed yet

Each one says when it was found, what was run, and what was seen. Fixed ones are removed and named in CHANGELOG.md.

## VIDEO OPTIONS: a click on DISPLAY MODE's left arrow did nothing in one test run

- Found 2026-12-17 by the menu suite's VIDEO OPTIONS group on its own (`tools\run_tests.ps1 -Menus -Mouse -MenuOnly '^SYSTEM: VIDEO OPTIONS$'`,
  one test copy with its own pad and test input): the click never showed up in the game's log. Why is not known. Later runs did not show it.
- Correction (2026-12-23): this entry used to say that a DISPLAY MODE change freezes the game for about 25 s. The logs show no freeze. The
  25 s were the menu suite's own: it checks a failed case again for 25 s, and then wrote "the game took 25.1 s to answer". Another of the
  failed cases waited for a log line that could not come. In later runs the change to BORDERLESS took 0.8 s, and the game logged no stall.
  A change to FULLSCREEN is not covered by those logs.

## Server: a pilot's page by name shows only one of two pilots with the same name

- Fixed 2026-12-23 (branch anti-cheat): the server gives a name once, a second "Heero" becomes "Heero 2", also those already
  there. Checked in the games through the server on the NAS by `samesave-online` and `draw`.
- Found 2026-12-15 by `tools\same_save_test.ps1 -Server acmp.duckdns.org` (two copies on one PC on the same save, both registered as
  "Heero", through the real menus and the server on the NAS over HTTPS).
- The leaderboard lists both pilots called "Heero" (rank 6, rating 1012, 1 win; rank 10, rating 988, 1 loss), but
  `GET /v1/pilots/Heero` answers with only one of them (the winner), and its recent match shows the opponent as "Heero" too. The
  other pilot's page cannot be reached. The same holds for For Answer (`game=acfa`).
- Names are not unique on the server (`POST /v1/players` takes any name), so this can happen to any two players who pick one name.
- Left as it is for now (2026-12-15): do not fix it now.
