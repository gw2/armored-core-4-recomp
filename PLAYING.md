# Playing Armored Core 4 on Windows

This port needs your own copy of the game (Xbox 360, USA). It ships with no game
code or game files: you build it once from your disc image (see
[README.md](README.md)).

## First start

1. Optional: to set the picture size for your display, copy `ac4/ac4.example.toml`
   to `%USERPROFILE%\Saved Games\Armored Core 4\ac4.toml` and edit it (create the
   folder if it is not there).
2. Run `run_ac4.bat` (for a Release build, run `ac4.exe` in
   `ac4/out/build/win-amd64-release`).
3. The first start downloads the regulation updates (1.00 to 1.60) into your own
   folder. Without an internet connection the game runs with the disc's rules.
4. A click skips the logos and the intro movie (`ac4_skip_intro = true` in the settings file
   starts at the title screen without them). Press START (Esc or P with the
   keyboard) on the title screen.

## Controller

An Xbox-compatible pad works as it did on the console. In SPLIT-SCREEN, player 2
uses the second pad.

## Mouse in the menus

| Mouse | Does |
|---|---|
| Point | Selects |
| Left click | Presses; on a left/right selector, the side you click steps that way |
| Right click | Back (B) |
| Wheel | Scrolls lists |
| Middle button | Y |
| Side button, back | X |
| Side button, forward | START |

## Keyboard

Turn it on in SYSTEM, CONTROL OPTIONS, INPUT DEVICE (KEYBOARD or KEY + CON).
Keys can be changed on KEYBOARD CONFIGURATION. The standard layout:

| Action | Key |
|---|---|
| Move | W A S D |
| Lock on | F |
| Aim | Arrow keys (or the mouse, with MOUSE LOOK on) |
| Reset view | V or middle button |
| Right weapon | Right button or Enter |
| Left weapon | Left button |
| Shoulder weapon | R or Backspace |
| Over Boost | X |
| Boost | Space |
| Quick Boost | C |
| Switch left / right weapon | Q / E |
| Pause | Esc or P |
| Back | Tab |

Mouse Look is off until you turn it on. It acts like a very precise right stick,
so how fast you can turn still depends on your AC's parts.

## Window keys

F10 quits. F11 switches between fullscreen and a window.

## Playing online

There is no Xbox Live. MULTIPLAYER's online button is **ONLINE** and connects
players directly.

- **By address:** one player chooses CREATE MATCH, the other CUSTOM MATCH and
  types the host's address. Both must use the same PORT (5003 by default).
- **By matchmaking server:** set CONNECT BY to MATCHMAKING and enter the server's
  address, a name (mygame.duckdns.org) or an IP address. **Nobody who plays has to forward
  a port:** the server brings the players together, and passes the match on itself where
  their routers do not let them reach each other. Someone has to run the
  server ([how](server/README.md)); one server also
  does for the Armored Core: For Answer port. The game speaks HTTPS with it and
  nothing else. A server that made its own certificate shows its fingerprint the
  first time: compare it with the one its host gives you, and choose TRUST.
- By address only: the host's router has to pass one UDP port on to the host's PC, the PORT of the
  form, 5003 by default. Players who join do not have to set up anything.
- All players need the same version of the port.

ONLINE has been tested between two copies on one PC only. Play between two PCs
over the internet has not been tested yet, so treat the router step as a
starting point.

SYSTEM LINK (same local network) and SPLIT-SCREEN are also available. SYSTEM LINK
too has only been tested between two copies on one PC.

## Where your files are

`%USERPROFILE%\Saved Games\Armored Core 4` holds your saves, settings
(`ac4.toml`), downloaded regulations and logs. The game folder is never changed.
Use forward slashes in any path you type into `ac4.toml`.

## If something goes wrong

The log of the last run is in the `logs` folder above (or wherever `log_file`
points). Include it when reporting a problem.
