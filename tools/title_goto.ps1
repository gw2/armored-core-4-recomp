# Boots the game to the title menu with the logos skipped by clicks (see tools\seq.ps1).
param([string]$GameArgs = "--ac4_log_mouse_menu=true")
& powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\seq.ps1" -GameArgs $GameArgs -Steps "title"
