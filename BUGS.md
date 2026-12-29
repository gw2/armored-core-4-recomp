# Bugs found and not fixed yet

Each one says when it was found, what was run, and what was seen. Fixed ones are removed and named in CHANGELOG.md.

## VIDEO OPTIONS: a click on DISPLAY MODE's left arrow did nothing in one test run

- Found 2026-12-17 by the menu suite's VIDEO OPTIONS group on its own (`tools\run_tests.ps1 -Menus -Mouse -MenuOnly '^SYSTEM: VIDEO OPTIONS$'`,
  one test copy with its own pad and test input): the click never showed up in the game's log. Why is not known. Later runs did not show it.
- Correction (2026-12-23): this entry used to say that a DISPLAY MODE change freezes the game for about 25 s. The logs show no freeze. The
  25 s were the menu suite's own: it checks a failed case again for 25 s, and then wrote "the game took 25.1 s to answer". Another of the
  failed cases waited for a log line that could not come. In later runs the change to BORDERLESS took 0.8 s, and the game logged no stall.
  A change to FULLSCREEN is not covered by those logs.
