# Puts a System menu bundle (systemsetting.000/.001/.002) from <BundleDir> in
# the game's cache folder, boots to the System screen (title -> START ->
# LOAD GAME), optionally presses more keys, screenshots, and reports how far it
# got. Each step is confirmed from the game's log rather than assumed:
#   START accepted      -> "[ac4] title: skipping the Xbox Live regulation check"
# Whether the System screen came up is read from the screenshot.
# With -Restore the cache copy is removed afterwards; with -KeepCache the copy
# already in the cache is left alone (to test the game's own installer).
param([string]$BundleDir = '', [string]$Tag = 'menu', [string]$Keys = '', [switch]$Restore,
      [switch]$KeepRunning, [switch]$KeepCache, [string[]]$GameArgs = @())

$root = Split-Path $PSScriptRoot -Parent
$log = "$root\ac4\run.log"
$cache = Join-Path $env:USERPROFILE 'Saved Games\Armored Core 4\cache\title_cache\bind\us\lang\us\menu'
Get-Process ac4 -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Milliseconds 500
if (-not $KeepCache) { Remove-Item "$cache\systemsetting.00*" -Force -ErrorAction SilentlyContinue }
if ($BundleDir) { Copy-Item "$BundleDir\systemsetting.00*" $cache -Force }

function Seen($pattern) { [bool](Select-String -Path $log -Pattern $pattern -SimpleMatch -Quiet -ErrorAction SilentlyContinue) }
function Alive { [bool](Get-Process ac4 -ErrorAction SilentlyContinue) }

# Press a key every two seconds until the log shows the step happened.
function PressUntil($key, $pattern, $tries) {
    for ($i = 0; $i -lt $tries; $i++) {
        if (Seen $pattern) { return $true }
        if (-not (Alive)) { return $false }
        & "$PSScriptRoot\drive.ps1" -Keys $key | Out-Null
        Start-Sleep -Milliseconds 700
    }
    return (Seen $pattern)
}

& "$PSScriptRoot\drive.ps1" -Launch -GameArgs $GameArgs | Out-Null
Start-Sleep -Seconds 5
$start = PressUntil 'enter' 'title: skipping the Xbox Live regulation check' 30
Start-Sleep -Milliseconds 1500
# Title menu: LOAD GAME is preselected -> save list (No. 1 preselected) ->
# "Load game data?" OK -> loading -> "Game data loaded." OK -> mission menu.
# There, D moves to the right-hand column and S twice reaches SYSTEM (the
# emulated pad's left stick is on WASD; Space is the A button).
if ($start) {
    & "$PSScriptRoot\drive.ps1" -Keys 'space,wait:2,space,wait:1,space,wait:7,space,wait:7,d,wait:0.8,s,wait:0.8,s,wait:0.8' -Shot "${Tag}_pre" | Out-Null
    & "$PSScriptRoot\drive.ps1" -Keys 'space,wait:4' | Out-Null
}
& "$PSScriptRoot\drive.ps1" -Shot "${Tag}_a" | Out-Null
if ($Keys -and (Alive)) { & "$PSScriptRoot\drive.ps1" -Keys $Keys -Shot "${Tag}_b" | Out-Null }
"START accepted: $start | game alive after selecting SYSTEM: $(Alive)"
@((Select-String -Path $log -Pattern 'access violation|\[critical\]|\[ac4\] menu').Line) |
    Where-Object { $_ } | ForEach-Object { $_.Substring(12, [math]::Min(170, $_.Length - 12)) }
if (-not $KeepRunning) { Get-Process ac4 -ErrorAction SilentlyContinue | Stop-Process -Force }
if ($Restore) { Remove-Item "$cache\systemsetting.00*" -Force -ErrorAction SilentlyContinue }
