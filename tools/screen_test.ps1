# Goes into each screen we added menu items to and back out, then checks that CONTROL OPTIONS
# still works: INPUT DEVICE is changed to KEY + CON and saved with OK, then back to CONTROLLER and
# saved again. "Saved" is read from the game log ("control options: settings kept and saved") and
# from ac4.toml, so a screen that went dead after the trip shows up as a failure without anyone
# looking at it. Boots the game once and runs every scenario in that session.
#
#   -Only text   run just the scenarios whose name matches this text (a regular expression)
#
# The settings file is put back as it was at the end. A real controller in slot 0 must be off.
param([string]$Only = '')

. "$PSScriptRoot\nav.ps1"
. "$PSScriptRoot\menu_map.ps1"
$root = Split-Path $PSScriptRoot -Parent
$log = "$root\ac4\run.log"
$toml = Join-Path $env:USERPROFILE 'Saved Games\Armored Core 4\ac4.toml'
Copy-Item $toml "$root\work\ac4.toml.before_screen_test" -Force
# The scenarios start from INPUT DEVICE = CONTROLLER whatever the settings file says (they are put back at the end).
$text = Get-Content $toml -Raw
foreach ($line in 'mnk_mode = false', 'mnk_mouse = false', 'ac4_keyboard_only = false') {
    $key = $line.Split(' ')[0]
    if ($text -match "(?m)^$key\s*=") { $text = $text -replace "(?m)^$key\s*=.*$", $line } else { $text = $text.TrimEnd() + "`r`n$line`r`n" }
}
Set-Content -Path $toml -Value $text -NoNewline

function Count($pattern) { @(Select-String -Path $log -Pattern $pattern -SimpleMatch -ErrorAction SilentlyContinue).Count }
function TomlValue($key) {
    $m = Select-String -Path $toml -Pattern "^$key\s*=\s*(.+)$" | Select-Object -First 1
    if ($m) { $m.Matches[0].Groups[1].Value.Trim() } else { '' }
}

# On CONTROL OPTIONS with the given focus: 'ok' (just opened), 'ctl' (CONTROLLER CONFIGURATION), 'kbd'
# (KEYBOARD CONFIGURATION). Change INPUT DEVICE, press OK, and report whether it was saved.
function Change-Device($focus, $press, $expect) {
    $before = Count 'control options: settings kept and saved'
    switch ($focus) {
        'ok'  { Send 'w,wait:0.4,w,wait:0.4' }                       # OK -> MOUSE SPEED -> INPUT DEVICE
        'ctl' { Send 's*5,wait:0.3' }                                # CONTROLLER CONFIGURATION -> ... -> INPUT DEVICE
        'kbd' { Send 'a,wait:0.4,s*5,wait:0.3' }                     # hop left, then down to INPUT DEVICE
    }
    Send "$press,wait:0.5"
    Send 's,wait:0.4,s,wait:0.5,space,wait:2.0'                      # MOUSE SPEED -> OK -> press it
    $saved = (Count 'control options: settings kept and saved') -gt $before
    $mnk = TomlValue 'mnk_mode'
    return [pscustomobject]@{ Saved = $saved; Mnk = $mnk; Good = ($saved -and $mnk -eq $expect) }
}

# CONTROL OPTIONS is closed (the System list has CONTROL OPTIONS focused). Reopen it.
function Reopen-Control { Send 'space,wait:1.8' }

function Verify($focus) {
    $a = Change-Device $focus 'd,wait:0.5,d' 'true'   # CONTROLLER -> KEYBOARD -> KEY + CON (KEYBOARD alone would ignore this test's pad)
    Reopen-Control
    $b = Change-Device 'ok' 'd' 'false'         # KEY + CON -> CONTROLLER (the list wraps)
    Reopen-Control
    return ($a.Good -and $b.Good), "first save: $($a.Saved) mnk_mode=$($a.Mnk); second save: $($b.Saved) mnk_mode=$($b.Mnk)"
}

# Each scenario starts on CONTROL OPTIONS (OK focused) and ends there after Verify has run.
$scenarios = [ordered]@{
    'plain (no trip)' = { 'ok' }
    'keyboard configuration, back' = {
        Send 's,wait:0.4,s,wait:0.4,d,wait:0.4,space,wait:2.0'   # OK -> KEY TYPE -> KEY CONFIG -> hop, open it
        Send 'backspace,wait:1.8'; 'kbd' }
    'keyboard configuration, three trips' = {
        Send 's,wait:0.4,s,wait:0.4,d,wait:0.4'   # OK -> KEY TYPE -> KEY CONFIG -> hop
        foreach ($i in 1..3) { Send 'space,wait:2.0,backspace,wait:1.8' }
        'kbd' }
    'keyboard configuration, change group and start a key, back' = {
        Send 's,wait:0.4,s,wait:0.4,d,wait:0.4,space,wait:2.0'
        Send 'pad:rightshoulder,wait:0.9,pad:start,wait:0.8,kb:esc,wait:0.8'   # group, start a change, cancel it
        Send 'backspace,wait:1.8'; 'kbd' }
    'keyboard configuration, OK' = {
        Send 's,wait:0.4,s,wait:0.4,d,wait:0.4,space,wait:2.0'
        Send 's*5,wait:0.4,space,wait:1.8'        # down past the rows to OK, press it
        'kbd' }
    'controller configuration, back' = {
        Send 's,wait:0.4,s,wait:0.4,space,wait:2.0'
        Send 'backspace,wait:1.8'; 'ctl' }
    'key guide popup, close' = {
        Send 'pad:start,wait:1.2,pad:start,wait:1.2'
        'ok' }
}

# The keyboard screen still opens from CONTROL OPTIONS (OK focused), then leave it: focus ends on KEYBOARD CONFIGURATION.
function Check-KeysOpen {
    $before = Count 'keyboard keys: opened'
    Send 's,wait:0.4,s,wait:0.4,d,wait:0.4,space,wait:2.0'
    $opened = (Count 'keyboard keys: opened') -gt $before
    Send 'backspace,wait:1.8'
    return $opened
}

# VIDEO OPTIONS opens with DISPLAY MODE focused: PERFORMANCE OVERLAY is ten rows down. Change it and
# press OK; "saved" is read from the log.
function Video-Save {
    $before = Count 'video options: settings kept and saved'
    Send 's*10,wait:0.4,d,wait:0.6,s,wait:0.5,space,wait:2.0'
    return (Count 'video options: settings kept and saved') -gt $before
}

# Trips made from the System list (CONTROL OPTIONS focused at the start and the end of each).
$trips = [ordered]@{
    'GAME OPTIONS, back'        = { Go-SystemItem 'game'; Send 'backspace,wait:1.6' }
    'REGULATIONS, back'         = { Go-SystemItem 'regs'; Send 'backspace,wait:1.6' }
    'SAVE GAME, back'           = { Go-SystemItem 'save'; Send 'backspace,wait:1.6' }
    'LOAD GAME, back'           = { Go-SystemItem 'load'; Send 'backspace,wait:1.6' }
    'DELETE GAME, back'         = { Go-SystemItem 'delete'; Send 'backspace,wait:1.6' }
    'VIDEO OPTIONS, back'       = { Go-SystemItem 'video'; Send 'backspace,wait:1.6' }
    'VIDEO OPTIONS, change then abandon' = { Go-SystemItem 'video'; Send 's*10,wait:0.4,d,wait:0.6,backspace,wait:1.2,a,wait:0.4,space,wait:1.8' }
    'VIDEO OPTIONS, change then OK' = { Go-SystemItem 'video'; $script:videoSaved = Video-Save }
    'QUIT TO TITLE prompt, cancel'   = { Go-SystemItem 'title' ; Send 'backspace,wait:1.5' }
    'QUIT TO DESKTOP prompt, cancel' = { Go-SystemItem 'desktop'; Send 'backspace,wait:1.5' }
}

# --- boot ---
# (a separate process, so the virtual pad it plugs in disappears when it ends and ours becomes player 1)
$boot = & powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\menu_test.ps1" -Tag st -Goto control -KeepRunning 2>&1 | Out-String
Start-Sleep -Milliseconds 800
if (-not (Nav-Game)) { "the game did not start:"; $boot; return }
Start-Sleep -Milliseconds 500

$results = @()
foreach ($name in $scenarios.Keys) {
    if ($Only -and $name -notmatch $Only) { continue }
    $focus = & $scenarios[$name]
    $focus = @($focus)[-1]
    $ok, $detail = Verify $focus
    $results += [pscustomobject]@{ Scenario = $name; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Detail = $detail }
    "{0,-70} {1}  {2}" -f $name, $(if ($ok) { 'PASS' } else { 'FAIL' }), $detail
}

# Section B: trips from the System list. Leave CONTROL OPTIONS first.
Send 'backspace,wait:1.8'
$script:SystemIndex = 3
foreach ($name in $trips.Keys) {
    if ($Only -and $name -notmatch $Only) { continue }
    $script:videoSaved = $null
    & $trips[$name]
    Go-SystemItem 'control'                                   # reopen CONTROL OPTIONS
    $keysOpen = Check-KeysOpen
    $ok, $detail = Verify 'kbd'                               # (ends on CONTROL OPTIONS, OK focused)
    $extra = if ($null -ne $script:videoSaved) { "; video OK saved: $($script:videoSaved)" } else { '' }
    $pass = $ok -and $keysOpen -and ($null -eq $script:videoSaved -or $script:videoSaved)
    "{0,-40} {1}  keyboard screen opens: {2}; {3}{4}" -f $name, $(if ($pass) { 'PASS' } else { 'FAIL' }), $keysOpen, $detail, $extra
    Send 'backspace,wait:1.8'; $script:SystemIndex = 3       # back to the System list for the next trip
}

Nav-Stop
Copy-Item "$root\work\ac4.toml.before_screen_test" $toml -Force
"settings file put back as it was"
