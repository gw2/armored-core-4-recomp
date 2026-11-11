@echo off
rem Launches the recompiled Armored Core 4 build.
rem Settings live in ac4.toml next to the executable (edit there or press F4 in game).
rem The game folder is found automatically (the "game" folder beside this file).
rem Keys: F10 quit, F11 toggle fullscreen, F4 settings, F3 debug overlay.
set ROOT=%~dp0
start "" /D "%ROOT%ac4\out\build\win-amd64-relwithdebinfo" "%ROOT%ac4\out\build\win-amd64-relwithdebinfo\ac4.exe" %*
