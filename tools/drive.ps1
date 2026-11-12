# Drives the game from a script, for testing menus without a person at the pad.
# Uses the SDK's keyboard controller emulation (--mnk_mode) and synthetic key
# presses, so the game window must be allowed to take the foreground.
#
#   -Launch            start the game (closing any running copy) with keyboard emulation on
#   -Keys  "a,b,..."   press keys in order. Each item is a key name (Enter, Space,
#                      Backspace, Up, Down, Left, Right, Esc, Tab, or a letter),
#                      or "wait:<seconds>".
#   -Shot  <name>      save a screenshot of the game window to work\<name>.png
#   -Stop              close the game
param([switch]$Launch, [string]$Keys = '', [string]$Shot = '', [switch]$Stop, [switch]$Full,
      [string[]]$GameArgs = @())

$root = Split-Path $PSScriptRoot -Parent
$b = "$root\ac4\out\build\win-amd64-relwithdebinfo"
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System; using System.Runtime.InteropServices;
public class Drv {
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern uint MapVirtualKey(uint code, uint type);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
  public static void Press(byte vk, bool extended, int holdMs) {
    byte scan = (byte)MapVirtualKey(vk, 0);
    uint ext = extended ? 1u : 0u;
    keybd_event(vk, scan, ext, UIntPtr.Zero);
    System.Threading.Thread.Sleep(holdMs);
    keybd_event(vk, scan, ext | 2u, UIntPtr.Zero);
  }
}
"@
[Drv]::SetProcessDPIAware() | Out-Null

$vk = @{ enter = 0x0D; space = 0x20; backspace = 0x08; esc = 0x1B; tab = 0x09
         up = 0x26; down = 0x28; left = 0x25; right = 0x27; f10 = 0x79 }
$extended = @('up', 'down', 'left', 'right')

if ($Launch) {
    Get-Process ac4 -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep -Milliseconds 500
    Remove-Item "$root\ac4\run.log" -ErrorAction SilentlyContinue
    Start-Process "$b\ac4.exe" -WorkingDirectory $b -ArgumentList (@('--mnk_mode=true') + $GameArgs) | Out-Null
    Start-Sleep -Seconds 3
}

function Game { Get-Process ac4 -ErrorAction SilentlyContinue | Select-Object -First 1 }
function Focus {
    $p = Game
    if (-not $p) { return $false }
    [Drv]::SetForegroundWindow($p.MainWindowHandle) | Out-Null
    Start-Sleep -Milliseconds 300
    return $true
}

if ($Keys) {
    foreach ($item in $Keys.Split(',')) {
        $k = $item.Trim().ToLower()
        if (-not (Game)) { "game is not running (stopped at '$item')"; break }
        if ($k -like 'wait:*') { Start-Sleep -Milliseconds ([int]([double]$k.Substring(5) * 1000)); continue }
        if (-not (Focus)) { break }
        $code = if ($vk.ContainsKey($k)) { $vk[$k] } elseif ($k.Length -eq 1) { [int][char]$k.ToUpper() } else { $null }
        if ($null -eq $code) { "unknown key '$item'"; continue }
        [Drv]::Press([byte]$code, ($extended -contains $k), 160)
        Start-Sleep -Milliseconds 350
    }
}

if ($Shot) {
    if (Focus) {
        $p = Game
        $r = New-Object Drv+RECT
        [Drv]::GetWindowRect($p.MainWindowHandle, [ref]$r) | Out-Null
        $w = $r.R - $r.L; $h = $r.B - $r.T
        $bmp = New-Object Drawing.Bitmap $w, $h
        $g = [Drawing.Graphics]::FromImage($bmp)
        $g.CopyFromScreen($r.L, $r.T, 0, 0, $bmp.Size)
        # Half size is plenty for reading menus and keeps the files small.
        $out = "$root\work\$Shot.png"
        if ($Full) {
            # Full size, for pixel comparisons.
            $bmp.Save($out); $g.Dispose(); $bmp.Dispose()
        } else {
            $small = New-Object Drawing.Bitmap $bmp, ([int]($w / 2)), ([int]($h / 2))
            $small.Save($out); $g.Dispose(); $bmp.Dispose(); $small.Dispose()
        }
        "shot -> $out"
    } else { "game is not running; no screenshot" }
}

if ($Stop) { Get-Process ac4 -ErrorAction SilentlyContinue | Stop-Process -Force }
