# Help wanted: testing

The port has been built and tested on one PC, mostly by test tools that drive
the game with a virtual pad. The things below have not been tried by a person,
or not on a second PC. If you can try any of them, please tell us how it went,
whether it worked or not.

How to play and set things up: [PLAYING.md](PLAYING.md). What is done and what
is left: [ROADMAP.md](ROADMAP.md).

## How to report

Open an issue: <https://github.com/gw2/armored-core-4-recomp/issues/new>.
Please include:

- what you tried and what happened (a screenshot helps)
- the version (the `VERSION` file) or the commit you built from
- your Windows version, graphics card and controller
- the log of that run, from `%USERPROFILE%\Saved Games\Armored Core 4\logs`

A report that something works is just as useful as a bug report.

For ONLINE, say who hosted, which server, and whether a router, a VPN or only a switch was in between.
`ac4_log_net = true` in `ac4.toml` makes the log say the most.

The log of an ONLINE match has the other player's IP address in it: look for `[tunnel]` and `online:` and
blank the addresses before you post it. Never post `online_key.txt`: it is your identity on the matchmaking
server. Do not attach files of the game.

## Most wanted

- **ONLINE between two PCs over the internet**, through a matchmaking server (the only way ONLINE connects). Nobody forwards a
  port: please say what kind of internet connection each player has (home router, mobile, company), and what the log's
  `[tunnel]` lines say ("reached directly" or only "through the server"). No earlier ONLINE test counts: they ran on one PC,
  not as players play (marked invalid on 2026-12-15). To run a server of your own, see [server/README.md](server/README.md).
- **Running a server of your own**, with each of the three kinds of certificate ([server/README.md](server/README.md)), on other
  machines and networks than the one it was tried on.
- **SYSTEM LINK between two PCs on the same local network.** Finding the
  match, the lobby and a full match.
- **Three or more players in one room.** What two players who joined have for
  each other goes through the host. This has only been tested without the game.
- Everybody in an ONLINE match needs the same version, 0.5.42 or later: earlier
  ones do not find it.

## Also wanted

- **The campaign.** Missions past the first ones, through to the ending.
  Anything that stops you finishing a mission.
- **Videos.** Briefings, chapter movies, the ending and videos shown inside a
  menu window: do they play, with sound, in the right shape?
- **Controllers other than Xbox pads.** PS4 (DualShock 4), PS5 (DualSense),
  Switch Pro and others. They should work through SDL but have not been tried.
- **Displays and graphics cards.** FULLSCREEN, WINDOWED, resolution and render
  scale changes from VIDEO OPTIONS, ultrawide and high refresh displays, and
  AMD or Intel graphics (only an NVIDIA card has been used).
- **Keyboard and mouse in missions.** The key layout and MOUSE LOOK.
- **SPLIT-SCREEN.** A whole match with two pads, each player's own AC and
  saves.
- **The Release build.** It reaches the title menu; nothing past that has been
  checked.

## Not worth reporting

- RANKED MATCH and TRADE in ONLINE say they need Xbox Live. They do.
- Pilots without a name in their data are "Unknown" in the lobby.
- `Resolve region is empty` in the log.

## The tests there are

| What | How | Needs |
|---|---|---|
| The server itself, on the same PC (directly, without HTTPS) | `python -I server/test_server.py`, `server/test_relay.py`, `server/test_https_keeper.py` | Python, openssl |
| The three kinds of certificate, on the same PC | `python -I server/test_https_live.py <folder>` | [Caddy](https://caddyserver.com/) and [Pebble](https://github.com/letsencrypt/pebble) in that folder |
| The game's HTTPS | `tools\test_https.bat` | Visual Studio with Clang, Python, openssl |
| A running server against a hostile client | `python -I tests/https/hostile.py <address>` | a server for tests |
| ONLINE's protocol | `tools\test_tunnel.bat` | Visual Studio with Clang |
| The menus | `tools\menu_suite.ps1` | the game, and nobody at the mouse |
| Two copies on one PC | `tools\mp2.ps1 -Online -NoForm -Ready` | the game, and the [ViGEmBus](https://github.com/nefarius/ViGEmBus) driver for its virtual controllers (the mouse stays yours) |
| Damaged data between them | `tests/tunnel/fuzz_proxy.py`, with `-JoinPort` above | the same, and Python |
| SYSTEM LINK as two PCs on one LAN (the game's own broadcast, no peer list) | `tools\test_lan.ps1` once (adds Windows' test network adapter; asks for administrator rights), then `tools\mp2.ps1 -Lan -Ready -Fight` | the same |
| Two identical pilots (both copies on the same save): lobby, match, results, and ONLINE's leaderboard | `tools\same_save_test.ps1 -Lan` and `tools\same_save_test.ps1 -Server acmp.duckdns.org` | the same |
