# Mouse-drives from the boot to the MULTIPLAYER menu in one process (logos skipped by clicks, every step waits for the game's log):
# title > MULTIPLAYER > "Load game progress data?" YES > No. 1 > OK > OK. Leaves the game running at SYSTEM LINK / SPLIT-SCREEN / SYSTEM.
# Several game arguments are separated with | :   mp_goto.ps1 "--ac4_log_mouse_menu=true|--ac4_log_users=true"
param([string]$GameArgs = "--ac4_log_mouse_menu=true")
& powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\seq.ps1" -GameArgs $GameArgs -Steps "title; go 642,585 300; until top dialog is now 5s; wait 700; go 546,382 300; until hiding the CHANGE STORAGE 15s; wait 500; go 640,230 400; wait 900; go 546,382 300; lit 638,382 30s; go 638,382 500"
