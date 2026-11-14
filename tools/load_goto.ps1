# Boots the game to the LOAD GAME screen on the keyboard emulation: Enter until the title passes (the log says so),
# then A on LOAD GAME. Used for testing the mouse in the save-slot list. Needs no virtual pad.
param([string]$GameArgs = "--ac4_log_mouse_menu=true")
. "$PSScriptRoot\nav.ps1"
$log = "$(Split-Path $PSScriptRoot -Parent)\ac4\run.log"
Nav-Launch @($GameArgs)
Start-Sleep -Seconds 12
$e = (Get-Date).AddSeconds(60)
while ((Get-Date) -lt $e -and -not (Select-String -Path $log -Pattern 'skipping the Xbox Live regulation check' -SimpleMatch -Quiet -ErrorAction SilentlyContinue)) {
    Nav-Keys "enter,wait:1"
}
Start-Sleep -Seconds 4     # the title menu fades in
Nav-Keys "space,wait:2.5"  # LOAD GAME
