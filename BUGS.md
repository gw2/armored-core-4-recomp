# Bugs found and not fixed yet

Each one says when it was found, what was run, and what was seen. Fixed ones are removed and named in CHANGELOG.md.

## Server: a pilot's page by name shows only one of two pilots with the same name

- Found 2026-12-15 by `tools\same_save_test.ps1 -Server acmp.duckdns.org` (two copies on one PC on the same save, both registered as
  "Heero", through the real menus and the server on the NAS over HTTPS).
- The leaderboard lists both pilots called "Heero" (rank 6, rating 1012, 1 win; rank 10, rating 988, 1 loss), but
  `GET /v1/pilots/Heero` answers with only one of them (the winner), and its recent match shows the opponent as "Heero" too. The
  other pilot's page cannot be reached. The same holds for For Answer (`game=acfa`).
- Names are not unique on the server (`POST /v1/players` takes any name), so this can happen to any two players who pick one name.
- Left as it is for now (2026-12-15): do not fix it now.
