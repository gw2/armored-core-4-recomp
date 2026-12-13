# What needs testing

The port is tested by scripts and by its author, on one PC. This is what that cannot show.

## Most wanted

1. **ONLINE between two PCs on different networks.** The host forwards UDP port 5003 and chooses CREATE MATCH, the other CUSTOM MATCH
   and the host's address. Does the joiner find the match? Does the whole match run, and do both result screens say the same? How
   does it feel with a real distance in between?
2. **The same through a matchmaking server** ([how to run one](server/README.md)): is the match listed, does QUICK MATCH find it, is
   the result in LEADERBOARDS afterwards?
3. **Three or more players in one room.** What two players who joined have for each other goes through the host. This has only been
   tested without the game.
4. **SYSTEM LINK between two PCs on one network.**
5. **The campaign past the first mission**, with its briefing and chapter videos.
6. **Other hardware**: AMD and Intel graphics, Windows 10, pads that are not Xbox pads, screens wider than 21:9.

Everybody in an ONLINE match needs the same version (0.5.39 and later do not play with earlier ones).

## Not worth reporting

- RANKED MATCH and TRADE in ONLINE say they need Xbox Live. They do.
- Pilots without a name in their data are "Unknown" in the lobby.
- `bad protection bits` and `Resolve region is empty` in the log.

## How to report

Open an issue and say:

- the version (the `VERSION` file, or the title of the latest entry in `CHANGELOG.md`);
- what you did, what you expected, and what happened instead. A screenshot helps;
- for ONLINE: who hosted, by address or by server, and whether a router, a VPN or only a switch was in between. **Leave out IP addresses and
  server names**;
- graphics card, Windows version and pad, if it is about the picture or the controls.

Attach the log of that run: `Saved Games\Armored Core 4\logs`, or where `log_file` in `ac4.toml` points. With `log_level = "debug"` it
says more, and for ONLINE `ac4_log_net = true` says the most. The log of an ONLINE match has the other player's IP address in it: look for
`[tunnel]` and `online:` and blank the addresses before you post it. Never post `online_key.txt`: it is your identity on the
server.

Do not attach files of the game.

## The tests there are

| What | How | Needs |
|---|---|---|
| The server | `python -I server/test_server.py` | Python |
| ONLINE's protocol | `tools\test_tunnel.bat` | Visual Studio with Clang |
| The menus | `tools\menu_suite.ps1` | the game, and nobody at the mouse |
| Two copies on one PC | `tools\mp2.ps1 -Online` | the game, and nobody at the mouse |
