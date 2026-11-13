# Drives the game from a script, for testing menus without a person at the pad.
# Uses the SDK's keyboard controller emulation (--mnk_mode) and synthetic key
# presses, so the game window must be allowed to take the foreground.
#
#   -Launch            start the game (closing any running copy) with keyboard emulation on
#   -Keys  "a,b,..."   press keys in order (see nav.ps1)
#   -Shot  <name>      save a screenshot of the game window to work\<name>.png
#   -Probe "x,y"       print the r,g,b of one pixel (half-size screenshot coordinates)
#   -Stop              close the game
param([switch]$Launch, [string]$Keys = '', [string]$Shot = '', [switch]$Stop, [switch]$Full,
      [string]$Probe = '', [string[]]$GameArgs = @())
. "$PSScriptRoot\nav.ps1"
if ($Launch) { Nav-Launch $GameArgs; Start-Sleep -Seconds 3 }
if ($Keys) { Nav-Keys $Keys }
if ($Probe) { $xy = $Probe.Split(','); (Nav-Probe ([int]$xy[0]) ([int]$xy[1])) -join ',' }
if ($Shot) { Nav-Shot $Shot -Full:$Full }
if ($Stop) { Nav-Stop }
