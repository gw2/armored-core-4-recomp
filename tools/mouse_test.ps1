# Moves and clicks the copy's own mouse (--ac4_test_input, tools\nav.ps1 Nav-Input) over the game at menu positions (1280x720 menu
# space, drawn 16:9 in the middle of the window) for testing the mouse-controlled menus. The person's pointer is never moved, and the
# window need not be in front.
#   -Moves "x,y;x,y"      move to each point in turn
#   -Click "left|right|middle|x1"   click at the last point (middle is Y on the pad, x1 the first side button is X)
#   -DragTo x             press at the last point, drag to menu x (same y) and release
#   -Wheel n              wheel notches (positive up)
#   -Shot name            screenshot afterwards
param([string]$Moves = '', [string]$Click = '', [int]$Wheel = 0, [string]$Shot = '', [int]$Pause = 500, [int]$DragTo = 0)
. "$PSScriptRoot\nav.ps1"
$last = $null
foreach ($pt in ($Moves -split ';' | Where-Object { $_ })) {
    $xy = $pt.Split(',')
    $c = Nav-ClientPoint ([double]$xy[0]) ([double]$xy[1])
    Nav-Input @("move $($c[0]) $($c[1])") | Out-Null
    $last = $pt
    Start-Sleep -Milliseconds $Pause
}
if ($Click) { Nav-Input @("click $Click") | Out-Null; Start-Sleep -Milliseconds $Pause }
if ($DragTo) {
    $xy = $last.Split(','); $x0 = [double]$xy[0]
    $lines = @('down left', 'wait 150')
    $n = 12
    for ($i = 1; $i -le $n; $i++) { $c = Nav-ClientPoint ($x0 + ($DragTo - $x0) * $i / $n) ([double]$xy[1]); $lines += "move $($c[0]) $($c[1])", 'wait 150' }
    Nav-Input ($lines + 'up left') | Out-Null
    Start-Sleep -Milliseconds $Pause
}
if ($Wheel -ne 0) { Nav-Input @("wheel $Wheel") | Out-Null; Start-Sleep -Milliseconds $Pause }
if ($Shot) { Nav-Shot $Shot | Out-Null }
