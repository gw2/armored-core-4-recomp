# Changelog

## 0.4.98t

- The garage's part window (X: SELL and DISPLAY) works with the mouse. 0.4.98s sent the mouse to the assembly page underneath
  whenever a window sat on top of it, so a click on this window went to the page behind. And even on the right window the
  hover did nothing: the game's focus-by-id takes the first control with that id, and this window holds several controls
  with the same id, the first one not the visible button, so the focus never moved (a click then pressed SELL, which only
  got as far as the game's own "Sell this part?" question; nothing was sold). Now the mouse hands the game the exact control
  under the pointer (the dialogs' own set-focus function, which the pad's direction keys end in too), and a window with
  buttons of its own keeps the mouse to itself. Watched: hovering DISPLAY lit DISPLAY, clicking it gave the game's own
  "Currently equipped parts cannot be hidden" message, hovering SELL lit SELL again, a right click closed the window.
  The part window's two arrows (previous / next part) are clickable too (the log shows them; only one part is owned here,
  so the picture did not change).
- A left click on a message with no button of its own ("Cannot change settings on Company standard AC schematics.") now closes
  it, as A does (it used to need a right click). A prompt that has buttons ignores clicks on empty space, as before.
  Watched: the "Open tutorial?" prompt stayed up when I clicked next to its buttons; the SETTINGS message closed on a click.
  Still open: hovering the SCHEMATICS list's row selects a row below it.
- tools/mouse_test.ps1: `-Click x1` (the first side button, X).

## 0.4.98s

- The assembly screen's mouse control works on the BOOSTER and WEAPON pages too, not only BASE, and the selection now follows
  the pointer at once instead of pressing Up and Down to catch up. The slot rows of the BASE, BOOSTER and WEAPON pages are
  real buttons (ids 1000 and up, and the ">>NEXT PAGE" row 1050) in a dialog of their own (one per page, reached through
  the garage scene's page table: the scene object has the current page number at +0xAA0 and the page objects after it, and
  each page object points to its dialog at +4). The mouse works on that dialog, so hover uses the game's own focus call,
  as on every other screen, and a click presses A. (Found by watching which function writes the screen's selected slot
  when Down is pressed: the game moves the focus by direction, and the screen's command handler follows the focus.)
  Before that, the code needed the screen's two selection numbers to be equal, which is only true on BASE, which is why
  only BASE worked. The arrows beside the page's name turn the page like LB and RB, and the part picker's arrows work
  while the picker has the focus. Watched on all three pages with half a second between pointer moves: R BACK, L BACK,
  L HANGAR, the >>STABILIZER row and R ARM on WEAPON, SIDE and the >>WEAPON row on BOOSTER, and GENERATOR, CORE and the
  >>BOOSTER row on BASE each lit up, with the part picker and the stats following (R BACK showed the Plasma Cannon);
  the picker arrow changed R ARM's preview from the Laser Blade to the Machine Gun; clicking a slot pressed it (on R ARM
  the game's own "This part is currently equipped" prompt).
  Not covered yet: the STABILIZER, TUNE and FINISH pages, and the page dots in the header.
- tools/mouse_test.ps1: `-Click middle` (the Y button).

## 0.4.98r

- The wheel over a scrolling list (the save slots, the schematics) only scrolls the view now: the highlighted row stays
  where it is (it can scroll out of sight), and only the mouse or the pad select. The list stops at the first and last
  rows instead of wrapping round, and the row under a resting pointer is no longer picked when the wheel stops. Watched
  on the 30-slot load screen: 10 notches moved the view to No. 11 with nothing lit, the bottom stopped at No. 28 to 30,
  and back at the top No. 2 was still the lit row.
  The scroll bar's thumb follows the view while the wheel scrolls (the game puts it by the selected row, and eases it there
  every frame, so the wheel writes the thumb's place and corrects for what the game leaves, frame by frame). Watched: the
  thumb is at the top, partway down, and at the very bottom to match the view, and hovering No. 28, No. 30 and (after
  scrolling back up) No. 20 selected each of them.

## 0.4.98q

- The logo skip is a setting in the settings file only (nothing in the menus): `ac4_skip_logos = false` turns it off.
  On by default for now (the final release is to default to off, see the ROADMAP). Checked by watching screenshots of a
  real run: with it off a click during the first logo (the rating one) did nothing; with it on the logo was gone within
  half a second.

## 0.4.98p

- Fix: the logos before the intro movie really skip now. 0.4.98o only told each logo to start its normal fade-out, so a
  click gained next to nothing (the timings it quoted were wrong: a run with no clicks also reaches the movie at about
  9 s). Now, while the logos are being skipped, the game's scene switcher (sub_822F30C8) is given no fade-out and no
  fade-in, so the logo goes at once. Checked by watching screenshots of a real run: a click at 3.0 s while the rating logo
  was showing, the logo was gone by 3.5 s and the intro movie was fading in by 4.0 s (about 9 s with no click).

## 0.4.98o

- Fix: 0.4.98n claimed the logos before the intro movie could be skipped with a click, but they were not (the intro only came
  a little sooner). The logos (FROM, SEGA, the publisher's, the rating's) are scenes whose message handler takes START only
  after the logo has faded in, and START as a pad bit was not what it listens to in time. Now a click during the logos hands
  START straight to the current logo scene's own handler (from its per-frame method, sub_8234A4E0), and keeps doing so for
  each following logo, so one click skips all of them. Tested on a fresh launch: one click at 3.2 s opened the intro movie at
  8.6 s (13.7 s with no input); a click for the movie and one for PRESS START got to the title menu. What is left (about
  1 to 2 s per logo) is the game loading and fading in each one.

## 0.4.98n – 2026-11-14

- The logos before the intro movie (SEGA, ...) are skippable with a click too. They are game scenes, not movies, and START
  skips each of them; a click now sends START until the title scene has first been created (so only the logos and the
  intro movie are affected, never gameplay). A run of clicks went from the logos through the intro movie to PRESS START.

## 0.4.98m – 2026-11-14

- Fix: the mission menu's pane switch (0.4.98l) did not work on a fresh launch: the scene object was looked up only near the
  dialog, but it lives much further away in the heap, so the mouse never found it, the focus stayed in the mission list,
  and a click on SCHEMATICS/ACSIS/SYSTEM opened the mission prompt instead. The whole heap is searched (16-byte steps, once
  per dialog, until found), and a stale scene (the menu was left and re-entered) is looked up again.
- tools/menu_test.ps1 -StopAtMission stops on the mission menu straight after loading the save.

## 0.4.98l – 2026-11-14

- Mission menu: moving between the buttons and the mission list no longer uses pad presses. The menu's scene object keeps
  which pane has the input (+0x11C: 1 the buttons, 0 the list) and switches it with sub_823A6240(scene, 0 = list / 1 =
  buttons), which is what the game runs for Left and Right; the mouse calls that directly. The transition is now instant
  (before: Up, Up, Left with half-second pauses). The scene is found as the object whose +0x110 is the mission dialog.

## 0.4.98k – 2026-11-14

- Fix: a click on the PRESS START screen did nothing on a fresh boot (it only worked after backing out of a menu; 0.4.98i and
  0.4.98j shipped with that). The screen is now recognised from the title scene's state (0), not from a dialog.
- Mission menu: hovering the FIRST STRIKE row (the mission list) moves the focus into the list, and a click does that and
  presses A (the game's "Accept the mission?" prompt, which has OK/CANCEL buttons that already took the mouse). The list is
  not made of controls, so its row is a hotspot (x 703 to 993, y 190 to 255); the focus gets into it with the pad's own
  presses: from SCHEMATICS Left, from ACSIS Up then Left, from SYSTEM Up, Up, Left, with pauses so the focus animation can
  finish. Only one mission row is available in the test save, so rows below it and the wheel are not done.

## 0.4.98j – 2026-11-14

- A mouse click skips a full-screen movie (the intro, cutscenes), as START does. Tested on the intro: the click closed
  opening.wmv and the title movie started.

## 0.4.98i – 2026-11-14

- Title menu: hover highlights NEW GAME / LOAD GAME / MULTIPLAYER, a click presses it, the wheel steps through it, and a
  click on the PRESS START BUTTON screen presses START. (The title menu is a dialog of three buttons, ids 1F4 to 1F6,
  with an id-less highlight frame that is skipped when hit-testing; the buttons keep no rectangle, so one is made from
  the frame's size: x 547 to 737, 50 tall from y 460 + 50 per entry.)
- tools/title_goto.ps1 boots to the title menu.

## 0.4.98h – 2026-11-14

- When the wheel has stopped (0.3 s, presses done), the mouse position is checked again and whatever the pointer rests on
  is selected (lists and ordinary menu buttons), so the highlight follows the pointer after scrolling.

## 0.4.98g – 2026-11-14

- Lists: hover works after scrolling a long way (it died after about three rows scrolled, because the list's first-cell
  rectangle stops being a usable row position). The pointer now uses the row grid remembered from when the list is
  unscrolled.
- After a wheel turn, the next pointer movement (even a few pixels) selects the row under the pointer; the row under a
  resting pointer still is not selected just because the wheel moved the selection.

## 0.4.98f – 2026-11-14

- Scrolling lists (save slots, schematics, ...) now scroll only when the selection moves past the rows shown, for
  the pad, the wheel and the mouse (the game kept the selected row centred, so every press scrolled). A hook on the
  game's "which row should be first" calculation (sub_823891A8) does this.
- With that, the mouse just sets the selected row: hover and click select any shown row with no scrolling, and
  sweeping the pointer across the rows no longer moves the list. The earlier pinning and rectangle snapping are gone.
- The pointer maps to the rows as drawn in a scrolled list (the list's first cell is row 0 of the whole list, so the
  first row shown is taken off).

## 0.4.98e – 2026-11-14

- Save-slot lists (LOAD/SAVE/DELETE GAME): the wheel scrolls them and stops when you stop (no backlog of presses).
  Hovering or clicking any of the three visible rows selects it without scrolling the list: the pointer sets the
  selected row directly, holds the list's scroll words, and snaps the row rectangles to the row grid so the game's
  edge-row shift does not move the list. Hover only selects after a real pointer move (not when rows slide under
  a resting pointer).
- tools/load_goto.ps1 boots to the LOAD GAME screen without the virtual pad.
- Known: a faint ghost of the next row can show beyond the panel when an edge row is selected (the game's own fade).

## 0.4.98d – 2026-11-14

- Garage (ASSEMBLY) screen: hovering a slot (HEAD, CORE, ARMS, LEGS, FCS, GENERATOR) selects it, a click presses it,
  and the part picker's left and right arrows change the part. Not done: the BOOSTER sub-rows, and the arrows
  could not be seen changing a part because the test save owns one part per slot.
- tools/garage_goto.ps1 drives the mouse from boot to the assembly screen in about 23 s (one process, waits on the
  log, not fixed sleeps).

## 0.4.98c – 2026-11-14

- The SCHEMATICS category selector ("< ALL >") works with the mouse: left half is LB, right half RB.
- A big id-less panel could be taken for a slider; panels and frames are now ignored.
- Still not done: the mission list on the mission menu (its selection is not in the menu's dialog, so the mouse
  cannot tell which row is current), the title menu, and the garage part lists.

## 0.4.98b – 2026-11-14 (toward 0.4.99, the mouse menus)

- Sliders: press on the bar and the slider goes to the pointer (drag to keep it following). The game's own
  slider-fill call is hooked to read the slider's value, so the steering checks each step against the result.
  The arrows at the ends still step once.
- Lists (save slots, schematics): hovering a row selects it, a click presses it, the wheel moves and scrolls.
- The mission menu (SCHEMATICS, ACSIS, SYSTEM), the ACSIS menu and the prompts (OK/CANCEL, YES/NO) work with the
  mouse. Stale entries in the dialog lists no longer capture the mouse.
- Middle click is Y, the mouse's back button is X and its forward button is START. On the keyboard screen the
  group selector steps with a click on its left or right half.
- Not done: the title screen's menu (NEW GAME / LOAD GAME / MULTIPLAYER is not a dialog, and its selection is
  not readable), the SCHEMATICS category tabs, and screens not yet checked (garage part lists, mission briefing,
  results, multiplayer lobby screens).

## 0.4.98a – 2026-11-14

(First part of the mouse menus; 0.4.99 is for when they are complete.)

The menus can be used with the mouse.

- Hover a button or row to select it, left click to press it (on a selector or slider row the right half steps up
  and the left half steps down), the wheel moves up and down, right click goes back. It works in the game's own
  menus, the yes/no prompts, and the screens added in this port. Turn it off with `ac4_mouse_menus=false`.
- How: the game's dialogs keep each control's rectangle, so the mouse position is converted to the menu's
  1280 x 720 space and the game's own focus call is used for hover. Clicks are fed to the game as pad button
  presses on player 1's pad (the game builds its own messages), which is what makes repeated clicks safe. An
  earlier attempt that called the dialog's message handler directly crashed on the second click.
- While a menu is open the mouse pointer is free (not locked for looking around).
- Not covered: the save-slot lists (DELETE/LOAD/SAVE GAME) do not react to hover or click on a slot; the wheel,
  right click and keys still work there. Sliders can be stepped, not dragged.

## 0.4.98 – 2026-11-14

SYSTEM LINK no longer freezes the game.

- Choosing SYSTEM LINK in the multiplayer menu hung the whole game (0 FPS). A stack dump of the hung
  process showed the cause: the game's network thread was blocked in `recvfrom` (a socket with nothing to read)
  while holding the network lock the main thread needed. On the console `WSAEventSelect` also puts the socket
  in non-blocking mode; the SDK's `WSAEventSelect` is an empty stub, so the sockets stayed blocking. The game's
  `WSAEventSelect` wrapper (`sub_82960678`) now sets non-blocking mode (and reports success), and the network
  thread's zero-timeout polling sleeps 2 ms instead of spinning.
- Now SYSTEM LINK opens (ENTER MATCH, CREATE MATCH). ENTER MATCH answers "No sessions found" (there is no other
  console), CREATE MATCH opens its rules screen, B goes back. About a quarter of a core is used on that screen.
- New `tools\stack_dump.ps1` prints the call stack of every thread of a hung ac4.exe (the game's recompiled
  functions show up as sub_XXXXXXXX) using dbghelp and the build's PDB. New `tools\mp_test.ps1` boots with two
  virtual pads and drives the multiplayer menus; `mp` gets from the title screen to the multiplayer menu in about
  12 seconds by pressing each button only when it is shown highlighted.

## 0.4.97 – 2026-11-14

Split-screen tracing (no behaviour change).

- `ac4_log_users` now logs every save-file open (name, type, flags, result) and the split-screen's own
  decisions (which controller has a user, whether the "Load 1P data?" flag is set), and `ac4_signin_state`
  (default 1) can report state 2 for players 2 to 4 for experiments. Findings and what is still open are
  in the ROADMAP (Player 2's own data in split-screen; SYSTEM LINK freezing the game).

## 0.4.96 – 2026-11-13

Players 2 to 4 on by default.

- `ac4_local_profiles` is now on by default: START from a pad in any slot starts the game, and
  each slot has its own save profile (player 1's folder is unchanged; the others use
  `B13EBABEBABEBABF`, `...BAC0`, `...BAC1` next to it). Set `ac4_local_profiles = false` in
  `ac4.toml` to go back to one profile.
- Tested with virtual pads: player 2 started a new game from the title screen (first-run
  settings, pilot name, schematic choice, opening movie, first mission load, mission menu),
  saved to No. 1, and LOAD GAME then shows that save for player 2 and your save for player 1.
  Player 1's folder was not touched. The multiplayer menu opens and loads a player's own save.
- Not yet tested: player 4 on screen, and SPLIT-SCREEN (the multiplayer menu did not react to
  the pad, with the setting off as well).

## 0.4.95 – 2026-11-13

Players 2 to 4: sign-in and separate save profiles (off by default, `ac4_local_profiles`).

- The game treats the first pad to press START as player 1 but keeps using that pad's Xbox
  slot (1 to 4) for the profile and saves. The SDK only has a profile for player 1, so START
  from a pad in any other slot asked to sign in and never reached the menu (tested with
  virtual pads in slots 2, 3 and 4).
- New setting `ac4_local_profiles` (default off while it is tested): players 2 to 4 count as
  signed in, so START from any pad starts the game, and each of them gets their own save
  profile. The save-data calls (create, enumerate, delete, get creator) see the asking
  player's profile ID for the length of the call: player 1 keeps the SDK's
  (`B13EBABEBABEBABE`), the others get the next numbers, so their saves live in their own
  folders next to player 1's under `Saved Games\Armored Core 4`.
- Checked: with it on, player 1 still sees its save on LOAD GAME and players 2 and 3 see
  none (the game's first-run "Select game settings" screen). Not yet tested: creating and
  loading a save as player 2, player 4 on screen, and the multiplayer menu.
- New `ac4_log_users` logs which player numbers the game asks the sign-in, save-data and
  input calls about (testing).

## 0.4.94 – 2026-11-13

A keyboard layout made for this game, and Mouse Look off by default.

- **New standard keys**, named after the game's own action on each pad button (CUSTOM A):
  WASD move; F lock on (L3); V or middle mouse reset view (R3); right mouse right weapon
  (A, also Enter); left mouse left weapon (X); R or Backspace shoulder weapon (B); X over
  boost (Y); Space boost (LT); C quick boost (RT); Q and E switch left and right weapon
  (LB, RB); arrow keys D-pad; Esc or P pause (Start); Tab Back. A key still on the SDK's
  own default gets the new standard at start-up; one you changed is left alone. DEFAULT on
  the keyboard screen restores them.
- Enter counts as Start until the title screen has been passed, then is Confirm.
- The key column lists every key bound to an input ("RMB / ENTER") instead of "RMB +1".
- Rows are labelled with the game's action ("A: Right Weapon").
- **Mouse Look is off by default** (`ac4_mouse_look`); the arrow keys aim until it is turned on.

## 0.4.93 – 2026-11-13

Mouse look done properly, and the keyboard screen shows the keyboard's own keys.

- **Our own mouse device** (`ac4_mouse_look.cpp`). The SDK turned the mouse into the right
  stick with one formula (movement x sensitivity x 200, each axis cut off on its own).
  Three things were wrong with that: the movement per poll depends on the frame rate;
  small movements fell inside the game's stick dead zone and did nothing, which is why
  even the top speed felt very slow; and a fast flick lost its angle. The new device
  measures the movement against time (the same speed at 60 and 120 fps), adds the dead
  zone back onto any movement, and cuts the stick vector off as a circle, so the angle
  survives a hard flick. The SDK still handles the keys, the mouse capture and the
  cursor; its own mouse stick is switched off (`mnk_sensitivity` is forced to 0).
  Verified by injecting mouse movement and logging the stick values (`ac4_log_mouse`).
- **MOUSE SPEED** (CONTROL OPTIONS) is now the horizontal speed, saved as
  `ac4_mouse_speed` (default 12x): 1x to 60x, and a new MAX step, where any movement
  turns at full speed at the angle the mouse moved. The old `mnk_sensitivity` setting is
  no longer used.
- **MOUSE group** on KEYBOARD CONFIGURATION: VERTICAL SPEED (0.5X to 3X of horizontal,
  `ac4_mouse_vertical`) and DEAD ZONE FIX (OFF, LOW, MEDIUM, HIGH, `ac4_mouse_deadzone`;
  MEDIUM is 0.27 of the stick range, a guess at the game's dead zone to be tuned).
- **MOUSE LOOK** (CAMERA group, new first row): turns mouse aiming on or off. While on,
  the four right stick direction rows show MOUSE and cannot be changed, and OK saves them
  as unassigned; Right Stick Press stays mappable. Turning it off gives back the
  standard keys. The mouse only aims when INPUT DEVICE is KEYBOARD or KEY + CON and
  MOUSE LOOK is on (`ac4_mouse_look`, default on). MOUSE SPEED does nothing while it is off.
- The right panel of KEYBOARD CONFIGURATION lists the keyboard keys that do each thing
  (ENTER, ESC, the two group keys, the two navigation keys, the A key), read from your
  current bindings, instead of controller buttons.
- Fixed: pressing X on the keyboard screen began a key change. X is bound to Start by
  default; while the screen is open Enter is now the only Start key (restored on leaving,
  and OK no longer undoes a Start key you changed).
- `tools\screen_test.ps1` now sets INPUT DEVICE to CONTROLLER itself before it starts.
- Decision (ROADMAP): the mouse stays a stick. Setting the camera directly would skip the
  turn limit that depends on the AC's parts, which is unfair.

## 0.4.92 – 2026-11-13

CONTROL OPTIONS no longer goes dead after a trip into CONTROLLER CONFIGURATION.

- Fixed: after opening the game's own CONTROLLER CONFIGURATION screen and backing
  out, INPUT DEVICE and MOUSE SPEED could no longer be saved. The game sends a back
  command (and several repeats of it) with nothing to say which screen it belongs to,
  and CONTROL OPTIONS took the other screen's back command as its own and shut itself
  off. A trip into that screen is now tracked, so its back command, its OK or DEFAULT,
  and the repeats are not taken for CONTROL OPTIONS' own. (0.4.91 had fixed the same
  thing for the KEYBOARD CONFIGURATION screen only.)
- New test `tools\screen_test.ps1`: goes into each screen we added items to and back
  out, then checks that the keyboard screen still opens and that CONTROL OPTIONS still
  saves a change to INPUT DEVICE (read from the game log and `ac4.toml`, not by eye).
  Covers the keyboard and controller configuration screens, the key guide popup,
  GAME OPTIONS, REGULATIONS, SAVE, LOAD, DELETE, VIDEO OPTIONS (back, abandon, OK)
  and the two quit prompts. All 17 trips pass. The settings file is put back
  afterwards. Needs the virtual pad (see 0.4.91), so a real controller in slot 0
  must be switched off.

## 0.4.91 – 2026-11-13

Keyboard and mouse in CONTROL OPTIONS, and a KEYBOARD CONFIGURATION screen.

- **INPUT DEVICE** (new row on CONTROL OPTIONS): CONTROLLER, KEYBOARD or
  KEY + CON. KEYBOARD uses the keyboard and mouse only and ignores pads, live
  and with no restart (a device assignment that feeds player 1 from the
  keyboard emulation alone, switched by `ac4_keyboard_only`). KEY + CON uses
  everything together. The mouse aims whenever the keyboard is on.
- **MOUSE SPEED** (new slider): 0.25x to 5x; it only changes while the keyboard
  is on. OK saves `mnk_mode`, `mnk_mouse`, `mnk_sensitivity` and
  `ac4_keyboard_only` to `ac4.toml`; B drops the changes and DEFAULT goes back to
  CONTROLLER.
- **KEYBOARD CONFIGURATION** (new button beside CONTROLLER CONFIGURATION): a
  screen built on the game's own KEY CONFIGURATION layout, for the keyboard keys
  of the emulated pad. Groups MOVE, CAMERA, BUTTONS, TRIGGERS, D-PAD and
  SYSTEM, changed with LB and RB; each group shows only the rows it has. Enter
  (Start) changes the key under the cursor (press the new key, Esc cancels),
  OK saves the `keybind_*` settings, DEFAULT restores the standard keys and B
  leaves without keeping changes. The keyboard works inside this screen even
  when INPUT DEVICE is CONTROLLER, and goes back to the setting when it closes.
- KEY CONFIGURATION is now called CONTROLLER CONFIGURATION, on the button and in
  the game's own screen title.
- Fixed: leaving the keyboard screen no longer switches CONTROL OPTIONS off (the
  game repeats a command, and the repeats of the back command reached the
  screen underneath).
- Test tools: the scripts now drive the game with a virtual Xbox pad
  (ViGEmBus, installed with `winget install ViGEm.ViGEmBus`, plus the
  Nefarius.ViGEm.Client DLL in `work\vigem`), so they no longer take the keyboard
  focus. They navigate by a measured map of the menus (`tools\menu_map.ps1`,
  measured with `tools\menu_crawl.ps1`) and wait for log lines instead of fixed
  times. A real controller in slot 0 has to be switched off while they run.

## 0.4.8 – 2026-11-12

Controller kept when the window loses focus.

- The SDK stops reading the controller whenever the game window is not the
  active window. It now keeps reading it (`ac4_background_input`, on by
  default), so the pad still works after you click another window.
- This only works with the XInput backend, for Xbox-style pads: set
  `input_backend = "xinput"` in `ac4.toml`. The default SDL backend also
  clears its pads in its own focus handler, which cannot be reached from the
  game's code, so pads on it still stop when the window loses focus. Tested
  with an Xbox pad. The default backend is unchanged because XInput does not
  see other kinds of pad.

## 0.4.7 – 2026-11-12

CHANGE STORAGE removed from SAVE, LOAD and DELETE.

- The CHANGE STORAGE key hint is gone from the top right of the SAVE GAME,
  LOAD GAME and DELETE GAME screens (the 0.3.2 fix only covered one place the
  game draws it). The two hint texts are blanked in the shared layout.
- The X button is hidden from the game while one of those screens is on top,
  so it no longer sends the storage request. The path to the device selector is
  untouched; `ac4_block_change_storage = false` turns the mask off.
- New developer switch `--ac4_log_commands=true` logs the menu commands the game
  receives. Findings about the storage request are in the roadmap notes.

## 0.4.6 – 2026-11-12

Warn before abandoning changes.

- Pressing B on VIDEO OPTIONS after changing a setting now asks "You have
  changed some settings. Leaving now will abandon those changes. Leave
  anyway?" in the game's own prompt style. OK puts every setting back and
  leaves; CANCEL stays on the screen with the changes in place. With nothing
  changed (or changes put back), B leaves at once.

## 0.4.5 – 2026-11-12

Restart prompt.

- Pressing OK in VIDEO OPTIONS after changing RENDER SCALE, ANTI-ALIASING or
  FRAME RATE (the settings the game only reads at start-up) now asks "Some of
  these changes need the game to restart to take effect. Any unsaved game data
  will be lost. Restart now?" in the game's own prompt style. OK closes the
  game and starts it again a few seconds later with the same arguments;
  CANCEL keeps the saved settings for the next launch.
- The settings are compared with what the game started with, so cancelling
  and pressing OK again asks again, and changing a live setting never asks.

## 0.4.4 – 2026-11-12

VIDEO OPTIONS text fixes.

- The RENDER SCALE and FRAME RATE descriptions are shortened to two lines;
  their third line ran over the OK and DEFAULT buttons. FRAME RATE no longer
  says videos may run slower (they have been held to 60 since 0.4.2).
- Checked by comparing screenshots: ANTI-ALIASING does not take effect until
  the game is restarted. RENDER SCALE is marked restart-only by the SDK and
  the warning stays.
- Test tooling: `tools/drive.ps1 -Full` saves full-size screenshots,
  `tools/shot_diff.ps1` compares two of them pixel by pixel, and
  `tools/menu_test.ps1 -GameArgs` passes a game setting at launch.

## 0.4.3 – 2026-11-12

System menu animation.

- VIDEO OPTIONS and QUIT TO DESKTOP now fade in with the rest of the System
  menu instead of appearing at once. The menu's fade-in is a scenario in the
  layout that lists animated objects by name; the added rows now get a copy of
  their original row's entries.

## 0.4.2 – 2026-11-12

Frame rate only in missions.

- A higher FRAME RATE now applies only during missions. Menus and videos are
  held to 60 frames a second, which also stops videos dropping well below 60
  at high rates. The SDK reads the refresh rate once at start-up, so the game
  runs at the chosen rate and is paced down to 60 outside missions by waiting
  between frames in its swap routine.

## 0.4.1 – 2026-11-12

Frame rate.

- New FRAME RATE row in VIDEO OPTIONS: 60 (the original rate) up to the
  fastest refresh rate the display supports (90, 100, 120, 144, 165, 180, 200,
  240). It sets the SDK's `video_mode_refresh_rate`, which applies at start-up.
  Checked at 120: the game keeps its normal speed, so a higher rate is just
  smoother. Videos play more slowly than the rest of the game at high rates
  (about 45 frames a second at 120).
- VIDEO OPTIONS now has eleven rows; OK and DEFAULT moved down to make room.

## 0.4.0 – 2026-11-12

Graphical enhancements begin: field of view.

- New FIELD OF VIEW row in VIDEO OPTIONS: GAME DEFAULT, 110%, 120%, 130% or
  140% of the game's own vertical field of view, applied during missions only
  (`ac4_fov_percent`). The garage and videos are unchanged.
- The game re-applies a camera's field of view whenever its viewport changes,
  so each camera's original value is remembered and scaled once; lock-on
  markers stay on their targets at every setting.
- Checked: ultrawide gameplay needed no HUD changes. The 3D view widens
  correctly and the HUD and lock-on markers sit where they should.
- VIDEO OPTIONS now has ten rows; OK and DEFAULT moved down to make room.

## 0.3.3 – 2026-11-12

Performance overlay.

- New PERFORMANCE OVERLAY row in VIDEO OPTIONS: OFF, FPS, DETAILED or DEBUG.
  FPS shows the game's own frame rate (counted from its frame swap) in the
  top-left corner; DETAILED adds the display's frame rate and frame time;
  DEBUG shows the SDK's F3 developer panel instead. Only one shows at a time.
  FPS and DETAILED are remembered (`ac4_perf_overlay`); DEBUG starts off.
- VIDEO OPTIONS rows are now packed 38 pixels apart to fit nine rows.

## 0.3.2 – 2026-11-12

Storage device options removed.

- GAME OPTIONS no longer has CHANGE SCHEMATIC DATA STORAGE and CHANGE PAINT
  DATA STORAGE (a PC has one storage device). The buttons, their frames and
  icons are removed from the layout, and OK / DEFAULT wrap to the last sound
  row instead.
- The CHANGE STORAGE key hint on the save and load screens is hidden.
- The menu patcher now handles any menu bundle, including small ones that keep
  their files in the index part.

## 0.3.1 – 2026-11-12

Fuller VIDEO OPTIONS.

- VIDEO OPTIONS now has eight settings: display mode (borderless, fullscreen,
  windowed), resolution (listed from the display), aspect ratio, render scale
  (1X to 4X), anti-aliasing, texture filtering, VSync and variable refresh.
  Automatic choices show what they resolve to, such as `AUTO (3440X1440)`.
  Render scale and anti-aliasing are marked as taking effect after a restart,
  which is what the SDK declares for them.
- One press of left or right now changes a setting once; presses are ignored
  briefly after each change, since a stall was being read as a held direction.
- The 16:9 menu shape is now re-applied continuously, so a resolution change
  no longer leaves the menus stretched.
- Choosing a resolution equal to the display (such as 3440X1440) no longer stretches the menus. The chosen size is saved as `ac4_window_width` / `ac4_window_height` instead of the SDK's window settings, which override the picture shape.
- New developer switch `--ac4_list_settings=true` writes every available
  setting to `settings_list.txt` in the player data folder.

## 0.3.0 – 2026-11-11

Settings and quitting from the game's own System menu.

- New: QUIT TO DESKTOP in the game's own System menu, below QUIT GAME. It is a
  real menu row (the game draws and navigates it); selecting it closes the
  game the same way F10 does. The row is added by patching the System menu
  layout into the cache folder at launch; the game folder is not touched.
- Menus are shown in 16:9 with bars at the sides, like the videos. Only
  gameplay uses the wider picture, and ASPECT RATIO in VIDEO OPTIONS now sets
  the shape for missions only.
- QUIT GAME in the System menu is now labelled QUIT TO TITLE.
- QUIT TO DESKTOP asks for confirmation first, with the game's own yes/no
  prompt, like QUIT TO TITLE. F10 still quits immediately.
- New: VIDEO OPTIONS in the System menu, under GAME OPTIONS. It opens a native
  screen (built from the game's Regulations dialog) with five settings:
  display mode, aspect ratio, render scale, anti-aliasing and vsync. Left and
  right change the focused setting and the change shows straight away; OK
  saves, B puts everything back, DEFAULT restores the standard values.
  Render scale is described as needing a restart; whether it applies live
  has not been tested.
- Saving from VIDEO OPTIONS updates only those five lines of `ac4.toml` and
  leaves the rest of the file, comments included, as it was.

- Fixed (regression in 0.2.3): the controller mapping list has an entry for
  the vJoy virtual joystick, which then took player slot 1 and pushed the real
  pad to player 2, so the game asked for an Xbox Live sign-in and showed no
  saves. vJoy is now ignored.

## 0.2.3 – 2026-11-11

- The community controller mapping list (`gamecontrollerdb.txt`, 575 Windows
  mappings) is downloaded to the Saved Games folder on first launch, alongside
  the regulation check, so less common pads are recognised. It is read when
  input starts, so a fresh copy is used from the next launch. Turn it off with
  `ac4_auto_controller_db`; point at your own file with `hid_mappings_file`.

## 0.2.2 – 2026-11-11

Backlog clean-up.

- A settings file saved with backslash paths (`log_file = "C:\Users\..."`),
  which made the whole file unreadable, is repaired at launch: such paths are
  rewritten with forward slashes before the file is loaded.
- The four `MmAllocatePhysicalMemoryEx: bad protection bits` errors per launch
  are gone. They were the game's own Direct3D command buffers, requested
  without an access bit; the request now succeeds as it does on the console.

- Mission briefing and chapter videos now play in 16:9 with black bars, like
  the opening movie, instead of being stretched across an ultrawide display.
- Confirmed: a selected regulation stays selected after a restart.

## 0.2.1 – 2026-11-11

Launch clean-up.

- The OK-only "Select a storage device to use for gameplay" notice after
  pressing START is skipped; the device is still selected automatically.
- The regulation download no longer holds up the launch. It runs alongside the
  game starting; when it lands, the file is swapped in while the game runs and
  is used the next time the game loads regulations (it does so when the
  Regulations menu opens).
- The download has a hard time limit (`ac4_regulations_timeout`, 5 seconds by
  default, 3 to 120). A stalled or trickling connection now ends in the orange
  notice instead of freezing the window; the game retries on the next launch.
- Only one notice is on screen at a time: the result replaces "Downloading".
- The log records each time the game loads the regulation file and from where.
- New test tools: `tools/stall_server.py`, `tools/stall_test.ps1` and
  `tools/download_timing.ps1`.

## 0.2.0 – 2026-11-11

- Player data now lives in Windows' Saved Games folder, under `Armored Core 4`:
  saves, profile, achievements, shader and title caches, settings (`ac4.toml`)
  and, by default, logs.
- The regulation archive is stored in `regulations\` in that folder and the game
  is redirected to it by swapping that file's entry in the mounted game folder. The game folder is no longer written to;
  `game\param\regulation.bin` stays as shipped on the disc.
- An existing `ac4.toml` beside the executable is copied to the new folder the
  first time. Old saves in `Documents\ac4` are not migrated.
- The log now starts with the player data folder in use.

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
