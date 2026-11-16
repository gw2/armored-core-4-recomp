# Mouse-drives from the boot to the MULTIPLAYER menu (title > MULTIPLAYER > "Load game progress data?" YES > No. 1 > OK > OK),
# leaving the game running at SYSTEM LINK / SPLIT-SCREEN / SYSTEM. Uses the real mouse (tools\mouse_test.ps1).
param([string]$GameArgs = "--ac4_log_mouse_menu=true")
$root = Split-Path $PSScriptRoot -Parent
& powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\title_goto.ps1" -GameArgs $GameArgs | Out-Null
$T = "$PSScriptRoot\mouse_test.ps1"
function Step($x, $y, $wait) {
    & powershell -NoProfile -ExecutionPolicy Bypass -File $T -Moves "$x,$y" -Pause 700 | Out-Null
    & powershell -NoProfile -ExecutionPolicy Bypass -File $T -Moves "$x,$y" -Click left -Pause $wait | Out-Null
}
Step 642 585 6500     # MULTIPLAYER (the screen fades in)
Step 546 382 2500     # "Load game progress data?" YES
Step 640 230 2500     # No. 1
Step 546 382 6500     # "Load game data?" OK
Step 638 382 3000     # "Game data loaded." OK
