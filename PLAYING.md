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
is whoever presses START on another pad. Each pad (1 to 4) has saves of its own.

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

On PAINT's APPLY DECAL the mouse places the decal: moving it turns the AC, with
Shift held it moves the AC, and the wheel changes the decal's size (with Ctrl its
width only, with Alt its height only). A left click puts the decal on, a second one
asks whether to keep it; a right click goes back.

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

There is no Xbox Live. MULTIPLAYER's online button is **ONLINE**, and every
ONLINE match goes through a matchmaking server.

- Under QUICK MATCH or CUSTOM MATCH the form asks for the **SERVER**. It starts
  with acmp.duckdns.org, the server for everybody, so there is nothing to type.
  For another one, type its name (mygame.duckdns.org) or its IP address, or
  choose it in SERVER LIST: the game keeps it from then on. CREATE MATCH asks for the SERVER and the
  PORT this PC listens on; the match is always listed on the server.
- CUSTOM MATCH's list shows, for each match, the ping of its host to the server
  ("-": the host plays an older version of the port).
- **RANKED MATCH:** choose 1 VS 1, 4 PILOTS or 8 PILOTS, and the server looks for
  opponents of about your rating. Everybody is then taken into the lobby. Only
  these matches count for LEADERBOARDS; for the next one, leave the lobby and
  choose RANKED MATCH again. PLAYER MATCH is unranked.
- **LEADERBOARDS** asks which of the server's two rankings you want: 1 VS 1, or
  matches with more than two pilots. A pilot's page has a second half,
  statistics: shots fired, the parts and schematics used most, and the average AP
  left on a win.
- **SERVER LIST**, on the forms that ask for a server: the servers players run,
  the nearest first, with their ping. The one you choose is yours until you choose
  another. `ac4_online_directory` in `ac4.toml` is the server the list comes from;
  empty, there is no list.
- **Nobody who plays has to forward a port:** the server brings the players
  together, and passes the match on itself where their routers do not let them
  reach each other. Anyone can run a server of their own ([how](server/README.md)); one
  server also does for the Armored Core: For Answer port. The game speaks HTTPS
  with it and nothing else. A server that made its own certificate shows its
  fingerprint the first time: compare it with the one its host gives you, and
  choose TRUST.
- Every match is encrypted between the players: the server passes it on but
  cannot read or change it.
- **TRADE** lists the open trades on the server you give it: join one, or open your
  own and wait for the other pilot. In a match's lobby TRADE is there too, with a
  pilot in the room. The trade itself is the game's own screen.
- All players need the same version of the port.

ONLINE has been tested through the server with two, three and four copies on one
PC. Play between two PCs over the internet has not been tested.

SYSTEM LINK (same local network) and SPLIT-SCREEN are also available. SYSTEM LINK
too has only been tested between copies on one PC, up to four.

## Where your files are

`%USERPROFILE%\Saved Games\Armored Core 4` holds your saves, settings
(`ac4.toml`), downloaded regulations and logs. The game folder is never changed.
Use forward slashes in any path you type into `ac4.toml`.

## If something goes wrong

The log of the last run is in the `logs` folder above (or wherever `log_file`
points). Include it when reporting a problem.
