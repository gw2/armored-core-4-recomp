# Boots the game to the System screen (title -> START -> LOAD GAME -> mission
# menu -> SYSTEM), optionally presses more keys, screenshots, and reports how far
# it got. Every step waits for something it can see (a log line, or the menu
# highlight on the target) instead of sleeping for a fixed time.
#
#   -Keys "..."      extra keys after reaching SYSTEM (see nav.ps1; see menu_map.ps1)
#   -Goto name       a destination from menu_map.ps1 (e.g. control, keyboard-keys)
#   -Tag name        screenshots go to work\<Tag>_pre.png (mission menu), _a (System) and _b (after -Keys/-Goto)
#   -KeepRunning     leave the game running afterwards
#   -StopAtMission   stop on the mission menu, straight after loading the save (no other screen visited first). THIS IS THE DEFAULT
#                    (so every other menu is reached from there, with no backtracking); pass -System to go on to the SYSTEM screen,
#                    as -Keys, -Goto and -MeasureReady also do
#   -BundleDir dir   copy a System menu bundle (systemsetting.000/.001/.002) into the cache first
#   -FreshCache      remove the cached patched menus first (the game reinstalls them)
#   -Restore         remove the cached copy afterwards
# A launch that (re)installs the patched menus mis-navigates (the install lands
# during the boot keys), so the run repeats itself once in that case.
param([string]$BundleDir = '', [string]$Tag = 'menu', [string]$Keys = '', [string]$Goto = '',
      [switch]$Restore, [switch]$StopAtMission, [switch]$MeasureReady, [switch]$KeepRunning, [switch]$FreshCache, [switch]$Retried,
      [string[]]$GameArgs = @(), [switch]$System)

. "$PSScriptRoot\nav.ps1"
. "$PSScriptRoot\menu_map.ps1"

$root = Split-Path $PSScriptRoot -Parent
$log = if ($env:NAV_LOG) { $env:NAV_LOG } else { "$root\ac4\run.log" }
$cache = Join-Path $script:TestDir 'cache\title_cache\bind\us\lang\us\menu'   # (the test copy's own folder, ac4_test_a or NAV_COPY's: Nav-TestData, tools\nav.ps1)
if (-not $System -and -not $Keys -and -not $Goto -and -not $MeasureReady) { $StopAtMission = $true }
Nav-Stop
Remove-Item $log -ErrorAction SilentlyContinue   # (a log named by NAV_LOG is not cleared by Nav-Launch: nothing old may be read as new)
Start-Sleep -Milliseconds 300
if ($FreshCache) { Remove-Item "$cache\systemsetting.00*" -Force -ErrorAction SilentlyContinue }
if ($BundleDir) { Copy-Item "$BundleDir\systemsetting.00*" $cache -Force }

function Seen($pattern) { [bool](Select-String -Path $log -Pattern $pattern -SimpleMatch -Quiet -ErrorAction SilentlyContinue) }
function Count($pattern) { @(Select-String -Path $log -Pattern $pattern -SimpleMatch -ErrorAction SilentlyContinue).Count }
function Alive { [bool](Nav-Game) }
function WaitLog($pattern, $seconds) {
    $end = (Get-Date).AddSeconds($seconds)
    while ((Get-Date) -lt $end) {
        if (Seen $pattern) { return $true }
        if (-not (Alive)) { return $false }
        Start-Sleep -Milliseconds 100
    }
    return $false
}
# Press a key until the log shows the step happened.
function PressUntil($key, $pattern, $tries) {
    for ($i = 0; $i -lt $tries; $i++) {
        if (Seen $pattern) { return $true }
        if (-not (Alive)) { return $false }
        Nav-Keys $key | Out-Null
        Start-Sleep -Milliseconds 500
    }
    return (Seen $pattern)
}
# Press a key until the highlight is on the target at (x, y). The menus ignore
# input for a moment after they appear, so a press can be lost.
function MoveTo($key, $x, $y) {
    for ($i = 0; $i -lt 30 -and (Alive) -and -not (Nav-Lit $x $y); $i++) {
        Nav-Keys $key | Out-Null
        # The highlight fades in over a few tenths of a second; pressing again before
        # it shows would move past the target, so watch for it before retrying.
        $until = (Get-Date).AddSeconds(0.8)
        while ((Get-Date) -lt $until -and -not (Nav-Lit $x $y)) { Start-Sleep -Milliseconds 40 }
    }
}

Nav-Launch @(($GameArgs -join " ") -split "[, ]" | Where-Object { $_ })
# Title: START until the game logs that it skipped the Xbox Live check.
$start = PressUntil 'enter' 'title: skipping the Xbox Live regulation check' 80
if ($start) {
    $loads = Count 'game loaded the regulation file'
    Nav-Keys 'wait:0.6,space' | Out-Null                                 # LOAD GAME
    $null = WaitLog 'hiding the CHANGE STORAGE' 15                       # the save list is up
    Nav-Keys 'wait:0.4,space,wait:0.5,space' | Out-Null                  # No. 1, "Load game data?" OK
    $null = WaitLog 'Unregistered device: \Device\Content' 20            # the save has been read
    # "Game data loaded." appears a few seconds later and has no log line. A on it
    # reads the regulation file again, so mash A until that line shows.
    $end = (Get-Date).AddSeconds(40)
    while ((Count 'game loaded the regulation file') -le $loads -and (Get-Date) -lt $end -and (Alive)) {
        Nav-Keys 'space' | Out-Null
        Start-Sleep -Milliseconds 150
    }
    Nav-Shot "${Tag}_pre" | Out-Null
    if ($StopAtMission) {
        Start-Sleep -Seconds 2
        "at the mission menu"
        if (-not $KeepRunning) { Nav-Stop }
        return
    }
    if ($MeasureReady) {
        # How long after the regulation line does the mission menu accept input? Press Right
        # every quarter second until SCHEMATICS lights up, and report the time.
        $t0 = Get-Date
        for ($i = 0; $i -lt 80 -and -not (Nav-Lit 1285 250); $i++) { Nav-Keys 'd' | Out-Null; Start-Sleep -Milliseconds 70 }
        "mission menu accepted input after $([math]::Round(((Get-Date) - $t0).TotalSeconds, 2)) s ($i presses)"
        if (-not $KeepRunning) { Nav-Stop }
        return
    }
    Go 'system'                                                          # mission menu -> SYSTEM screen
}
Nav-Shot "${Tag}_a" | Out-Null
if ($Goto -and (Alive)) { Go $Goto }
if ($Keys -and (Alive)) { Nav-Keys $Keys | Out-Null }
if (($Keys -or $Goto) -and (Alive)) { Nav-Shot "${Tag}_b" | Out-Null }

if (-not $Retried -and (Seen 'installed the patched')) {
    Nav-Stop
    "menus were reinstalled on this launch; running again"
    Nav-PadDisconnect                    # the next run plugs in its own pad, which must be player 1
    Start-Sleep -Milliseconds 800
    & $PSCommandPath -BundleDir $BundleDir -Tag $Tag -Keys $Keys -Goto $Goto -KeepRunning:$KeepRunning -Retried -GameArgs ($GameArgs -join ",")
    return
}
"START accepted: $start | game alive: $(Alive)"
@((Select-String -Path $log -Pattern 'access violation|\[critical\]|\[ac4\] menu').Line) |
    Where-Object { $_ } | ForEach-Object { $_.Substring(12, [math]::Min(170, $_.Length - 12)) }
if (-not $KeepRunning) { Nav-Stop }
if ($Restore) { Remove-Item "$cache\systemsetting.00*" -Force -ErrorAction SilentlyContinue }
