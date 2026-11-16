# Mouse-drives from the boot to the garage's assembly screen (mission menu > ACSIS > ASSEMBLY > YES > OK).
# One process, and each click waits for the game to log it and for the screen to settle, instead of fixed sleeps.
param([string]$GameArgs = "--ac4_log_mouse_menu=true")
. "$PSScriptRoot\nav.ps1"
Add-Type -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
[DllImport("user32.dll")] public static extern void mouse_event(uint f, int dx, int dy, int d, UIntPtr e);
'@ -Name Ms -Namespace NMs -ErrorAction SilentlyContinue
Add-Type -AssemblyName System.Windows.Forms
$root = Split-Path $PSScriptRoot -Parent
$log = "$root\ac4\run.log"
function Clicks { @(Select-String -Path $log -Pattern 'mouse menu: (click on|right click)' -ErrorAction SilentlyContinue).Count }
# Waits until the top dialog has been $id for $stableMs without changing (a fading dialog flickers in and out of the list).
function WaitTop($id, $stableMs = 700, $timeoutS = 6) {
    $e = (Get-Date).AddSeconds($timeoutS)
    while ((Get-Date) -lt $e) {
        $l = Select-String -Path $log -Pattern 'top dialog is now' -ErrorAction SilentlyContinue | Select-Object -Last 1
        if ($l -and $l.Line -match '^\[([\d-]+ [\d:.]+)\].*now ([0-9A-F]{8})') {
            $t = [datetime]::ParseExact($Matches[1], 'yyyy-MM-dd HH:mm:ss.fff', $null)
            if ($Matches[2] -eq $id -and ((Get-Date) - $t).TotalMilliseconds -ge $stableMs) { return }
        }
        Start-Sleep -Milliseconds 50
    }
}
function LogCount($pat) { @(Select-String -Path $log -Pattern $pat -ErrorAction SilentlyContinue).Count }
function Go($x, $y, $right = $false, $settle = 700, $waitFor = '', $waitMore = 900) {
    $m = if ($waitFor) { LogCount $waitFor } else { 0 }
    $r = Nav-Rect; $w = $r.R - $r.L; $h = $r.B - $r.T
    $scale = [math]::Min($w / 1280.0, $h / 720.0)
    $sx = [int]($r.L + ($w - 1280 * $scale) / 2 + $x * $scale); $sy = [int]($r.T + ($h - 720 * $scale) / 2 + $y * $scale)
    $n = Clicks
    [Drv]::SetForegroundWindow((Nav-Game).MainWindowHandle) | Out-Null
    for ($i = 1; $i -le 3; $i++) { [NMs.Ms]::SetCursorPos($sx - 6 + 2 * $i, $sy - 6 + 2 * $i) | Out-Null; Start-Sleep -Milliseconds 25 }
    [NMs.Ms]::SetCursorPos($sx, $sy) | Out-Null; Start-Sleep -Milliseconds 150     # the hover lands first
    if ($right) { [NMs.Ms]::mouse_event(8, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 50; [NMs.Ms]::mouse_event(16, 0, 0, 0, [UIntPtr]::Zero) }
    else { [NMs.Ms]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 50; [NMs.Ms]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero) }
    $e = (Get-Date).AddSeconds(4)
    while ((Get-Date) -lt $e -and (Clicks) -le $n) { Start-Sleep -Milliseconds 40 }
    if ($waitFor) {   # a dialog that fades in ignores presses until it is up: wait for it to open, then a moment more
        $e = (Get-Date).AddSeconds(5)
        while ((Get-Date) -lt $e -and (LogCount $waitFor) -le $m) { Start-Sleep -Milliseconds 40 }
        Start-Sleep -Milliseconds $waitMore
    }
    Start-Sleep -Milliseconds $settle
}
$old = [Windows.Forms.Cursor]::Position
& powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\menu_test.ps1" -Tag mt -KeepRunning -GameArgs $GameArgs | Select-Object -Last 1
Go 700 300 $true 1200     # SYSTEM > back to the mission menu
Go 1119 424 $false 2500   # ACSIS (the screen loads)
Go 700 300 $true 1200     # SYSTEM > back to the mission menu
Go 1119 424 $false 2500   # ACSIS (the screen loads)
Go 180 478 $false 3500    # SCHEMATICS
Go 300 295 $false 2500    # the first schematic: the menu opens
Go 212 198 $false 2500    # LOAD
Go 545 381 $false 3500    # OK (load this schematic?)
Go 300 620 $true 3000     # back to the ACSIS menu
Go 180 234 $false 4000    # ASSEMBLY (the loaded schematic is editable)
[NMs.Ms]::SetCursorPos($old.X, $old.Y) | Out-Null
