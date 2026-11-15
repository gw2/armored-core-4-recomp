# Moves and clicks the real mouse over the game window at menu positions (1280x720 menu space, drawn 16:9 in the
# middle of the window) for testing the mouse-controlled menus. Briefly moves the user's pointer.
#   -Moves "x,y;x,y"      move to each point in turn
#   -Click "left|right|middle|x1"   click at the last point (middle is Y on the pad, x1 the first side button is X)
#   -DragTo x             press at the last point, drag to menu x (same y) and release
#   -Wheel n              wheel notches (positive up)
#   -Shot name            screenshot afterwards
param([string]$Moves = '', [string]$Click = '', [int]$Wheel = 0, [string]$Shot = '', [int]$Pause = 500, [int]$DragTo = 0)
. "$PSScriptRoot\nav.ps1"
Add-Type -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
[DllImport("user32.dll")] public static extern void mouse_event(uint f, int dx, int dy, int d, UIntPtr e);
'@ -Name Ms -Namespace NMs -ErrorAction SilentlyContinue
Add-Type -AssemblyName System.Windows.Forms
$r = Nav-Rect
$w = $r.R - $r.L; $h = $r.B - $r.T
$scale = [math]::Min($w / 1280.0, $h / 720.0)
$ox = ($w - 1280 * $scale) / 2; $oy = ($h - 720 * $scale) / 2
$old = [Windows.Forms.Cursor]::Position
[Drv]::SetForegroundWindow((Nav-Game).MainWindowHandle) | Out-Null
Start-Sleep -Milliseconds 300
$last = $null
foreach ($pt in ($Moves -split ';' | Where-Object { $_ })) {
    $xy = $pt.Split(',')
    $sx = [int]($r.L + $ox + [double]$xy[0] * $scale); $sy = [int]($r.T + $oy + [double]$xy[1] * $scale)
    # a few small steps so the game sees real movement
    for ($i = 1; $i -le 4; $i++) { [NMs.Ms]::SetCursorPos([int]($sx - 8 + 2 * $i), [int]($sy - 8 + 2 * $i)) | Out-Null; Start-Sleep -Milliseconds 30 }
    [NMs.Ms]::SetCursorPos($sx, $sy) | Out-Null
    $last = $pt
    Start-Sleep -Milliseconds $Pause
}
if ($Click -eq 'left') { [NMs.Ms]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60; [NMs.Ms]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds $Pause }
if ($Click -eq 'middle') { [NMs.Ms]::mouse_event(0x20, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60; [NMs.Ms]::mouse_event(0x40, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds $Pause }
if ($Click -eq 'x1') { [NMs.Ms]::mouse_event(0x80, 0, 0, 1, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60; [NMs.Ms]::mouse_event(0x100, 0, 0, 1, [UIntPtr]::Zero); Start-Sleep -Milliseconds $Pause }
if ($Click -eq 'right') { [NMs.Ms]::mouse_event(8, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 60; [NMs.Ms]::mouse_event(16, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds $Pause }
if ($DragTo) {
    $xy = $last.Split(','); $y = [int]($r.T + $oy + [double]$xy[1] * $scale)
    $x0 = [double]$xy[0]; [NMs.Ms]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds 150
    $n = 12
    for ($i = 1; $i -le $n; $i++) { $x = $x0 + ($DragTo - $x0) * $i / $n; [NMs.Ms]::SetCursorPos([int]($r.L + $ox + $x * $scale), $y) | Out-Null; Start-Sleep -Milliseconds 150 }
    [NMs.Ms]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep -Milliseconds $Pause
}
if ($Wheel -ne 0) { [NMs.Ms]::mouse_event(0x800, 0, 0, $Wheel * 120, [UIntPtr]::Zero); Start-Sleep -Milliseconds $Pause }
if ($Shot) { Nav-Shot $Shot | Out-Null }
[NMs.Ms]::SetCursorPos($old.X, $old.Y) | Out-Null
