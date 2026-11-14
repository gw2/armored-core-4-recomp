# Boots the game with two virtual pads and runs a list of steps (one per line in the -Steps file), for testing the
# multiplayer screens without anyone at the pad. Env: PAD=n which pad starts the game (default 1 = player 2's),
# KEEP=1 leave the game running, NOPROF=1 turn ac4_local_profiles off, SIGNIN=n sign-in state for players 2 to 4.
# Steps: a pad button name (A, B, Start, Down, ...), pN:Button (press on pad N), wait:seconds, shot:name,
#        mark:name (remember the log length, in work\marks.txt), kb:key, click:x,y, and
#        mp       title menu -> MULTIPLAYER -> load the first player's save (about 12 s after the title, each button
#                 pressed only once it is shown highlighted)
#        syslink  press A on SYSTEM LINK until the game's network calls appear in the log
# (see the header above)
param([string]$Steps)
. "$PSScriptRoot\nav.ps1"
$log = "$(Split-Path $PSScriptRoot -Parent)\ac4\run.log"
Add-Type -AssemblyName System.Windows.Forms
Add-Type -Path $script:PadDll
$client = New-Object Nefarius.ViGEm.Client.ViGEmClient
$pads = @(); foreach ($i in 0..1) { $p = $client.CreateXbox360Controller(); $p.Connect(); $pads += $p; Start-Sleep -Milliseconds 500 }
$tBoot = Get-Date
Nav-Launch @("--ac4_log_users=true", $(if ($env:SIGNIN) { "--ac4_signin_state=$($env:SIGNIN)" } else { "--ac4_signin_state=1" }), $(if ($env:NOPROF) { "--ac4_local_profiles=false" } else { "--ac4_local_profiles=true" }))
$b = [Nefarius.ViGEm.Client.Targets.Xbox360.Xbox360Button]
$padIndex = if ($env:PAD) { [int]$env:PAD } else { 1 }
function Tap($name) { $btn = $b::$name; $pads[$padIndex].SetButtonState($btn, $true); Start-Sleep -Milliseconds 90; $pads[$padIndex].SetButtonState($btn, $false); Start-Sleep -Milliseconds 350 }
for ($i = 0; $i -lt 60; $i++) {
    if (Select-String -Path $log -Pattern 'skipping the Xbox Live regulation check' -SimpleMatch -Quiet -ErrorAction SilentlyContinue) { break }
    if (-not (Nav-Game)) { break }
    Tap 'Start'; Start-Sleep -Milliseconds 300
}
Start-Sleep -Milliseconds 500
"title passed after $([math]::Round(((Get-Date) - $tBoot).TotalSeconds, 1)) s"
foreach ($line in (Get-Content $Steps)) {
    $line = $line.Trim(); if (-not $line) { continue }
    if ($line -like 'shot:*') { Nav-Shot $line.Substring(5) | Out-Null; continue }
    if ($line -like 'kb:*') { Nav-Strokes $line.Substring(3); continue }
    if ($line -like 'click:*') {
        $xy = $line.Substring(6).Split(',')
        $r = Nav-Rect
        Add-Type -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y); [DllImport("user32.dll")] public static extern void mouse_event(uint f, int dx, int dy, uint d, UIntPtr e);' -Name Mc -Namespace NMc -ErrorAction SilentlyContinue
        $old = [Windows.Forms.Cursor]::Position
        [Drv]::SetForegroundWindow((Nav-Game).MainWindowHandle) | Out-Null; Start-Sleep -Milliseconds 300
        [NMc.Mc]::SetCursorPos($r.L + 2 * [int]$xy[0], $r.T + 2 * [int]$xy[1]) | Out-Null; Start-Sleep -Milliseconds 200
        [NMc.Mc]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 80; [NMc.Mc]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero)
        Start-Sleep -Milliseconds 400
        [NMc.Mc]::SetCursorPos($old.X, $old.Y) | Out-Null
        continue
    }
    if ($line -like 'mark:*') { Add-Content work\marks.txt ("{0} {1}" -f $line.Substring(5), @(Get-Content $log).Count); continue }
    if ($line -eq 'mp') {
        # title menu -> MULTIPLAYER -> load the first player's data, waiting on the log instead of fixed times
        $t0 = Get-Date
        function LogCount($pat) { @(Select-String -Path $log -Pattern $pat -SimpleMatch -ErrorAction SilentlyContinue).Count }
        $opens = LogCount "ContentOpen(user"
        Start-Sleep -Milliseconds 900
        Tap 'Down'; Tap 'A'; Start-Sleep -Milliseconds 700
        "  mp prompt at $([math]::Round(((Get-Date) - $t0).TotalSeconds, 1)) s"
        # Press A only once the button to press is shown highlighted (orange): the dialogs fade in and ignore early presses.
        function PressWhenLit($x, $y, $name) {
            $e = (Get-Date).AddSeconds(20)
            while ((Get-Date) -lt $e -and -not (Nav-Lit $x $y)) { Start-Sleep -Milliseconds 50 }
            Tap 'A'
            $e = (Get-Date).AddSeconds(3)
            while ((Get-Date) -lt $e -and (Nav-Lit $x $y)) { Start-Sleep -Milliseconds 50 }   # until it goes away
            "  $name at $([math]::Round(((Get-Date) - $t0).TotalSeconds, 1)) s"
        }
        PressWhenLit 766 382 'YES (load progress data)'
        PressWhenLit 700 180 'save No. 1'
        PressWhenLit 766 382 'OK (load game data)'
        PressWhenLit 858 382 'OK (game data loaded)'
        Start-Sleep -Milliseconds 600
        "mp menu reached in $([math]::Round(((Get-Date) - $t0).TotalSeconds, 1)) s"
        continue
    }
    if ($line -eq 'syslink') {
        $e = (Get-Date).AddSeconds(25)
        while ((Get-Date) -lt $e -and -not (Select-String -Path $log -Pattern "net:","NetDll" -Quiet -ErrorAction SilentlyContinue)) { Tap 'A'; Start-Sleep -Milliseconds 1500 }
        "syslink pressed; net calls logged: $(@(Select-String -Path $log -Pattern 'net:' -ErrorAction SilentlyContinue).Count)"
        continue
    }
    if ($line -like 'wait:*') { Start-Sleep -Milliseconds ([int]([double]$line.Substring(5) * 1000)); continue }
    if ($line -match '^p([0-3]):(\w+)$') { $keep = $padIndex; $padIndex = [int]$Matches[1]; Tap $Matches[2]; $padIndex = $keep; continue }
    Tap $line
}
if (-not $env:KEEP) { Nav-Stop; foreach ($p in $pads) { $p.Disconnect() } }
