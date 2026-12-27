# Shared helpers for driving the game from scripts (dot-sourced by drive.ps1 and
# menu_test.ps1, so the key-press code is compiled once per run, not once per call).
#
#   Nav-Launch [args]   start the game with keyboard emulation (closes a running copy)
#   Nav-Keys "a,b,..."  press buttons on the copy's own test controller (tools\testpad.ps1), so the game needs no
#                       focus and the keyboard is left alone. Items: enter=Start,
#                       space=A, backspace=B, tab=Back, up/down/left/right and w/a/s/d=D-pad,
#                       l=X, k=Y, q=LB, e=RB, "pad:a" "pad:start" ... for any button by
#                       name, "wait:<seconds>", or "kb:<key>" for a real keystroke (needs
#                       the game focused; for typing into the key-capture screen)
#   Nav-Probe x y       r,g,b of a pixel (x,y in half-size screenshot coordinates)
#   Nav-Lit x y         true if that pixel is the orange menu highlight
#   Nav-Shot name [-Full]  screenshot of the game window to work\<name>.png
#   Nav-Stop            close the game
$script:Root = Split-Path $PSScriptRoot -Parent
$script:Game = 'ac4'
$script:Build = if ($env:NAV_BUILD) { $env:NAV_BUILD } else { "$script:Root\$script:Game\out\build\win-amd64-relwithdebinfo" }   # (NAV_BUILD: another build of the game, tests\ac4_clean_build_test.ps1)
# Every game copy these scripts start opens its window without taking the focus (SDL reads these from the environment): the person
# keeps whatever they are using. A test copy never needs the focus (its own pad and test input).
$env:SDL_WINDOW_ACTIVATE_WHEN_SHOWN = '0'
$env:SDL_WINDOW_ACTIVATE_WHEN_RAISED = '0'
Add-Type -AssemblyName System.Drawing
if (-not ('Drv' -as [type])) {
Add-Type @"
using System; using System.Runtime.InteropServices;
public class Drv {
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll", EntryPoint = "SetForegroundWindow")] static extern bool ToFront(IntPtr h);
  [DllImport("user32.dll")] static extern bool AttachThreadInput(uint a, uint b, bool attach);
  [DllImport("user32.dll", EntryPoint = "GetWindowThreadProcessId")] static extern uint ThreadOf(IntPtr h, IntPtr none);
  [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
  [StructLayout(LayoutKind.Sequential)] struct POINT { public int X, Y; }
  [DllImport("user32.dll")] static extern IntPtr WindowFromPoint(POINT p);
  [DllImport("user32.dll")] static extern IntPtr GetAncestor(IntPtr h, uint which);
  [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] static extern void mouse_event(uint flags, uint x, uint y, uint data, UIntPtr extra);
  [DllImport("user32.dll", EntryPoint = "GetWindowThreadProcessId")] static extern uint ProcessOf(IntPtr h, out uint process);
  static bool IsGame(IntPtr h) {
    uint id;
    ProcessOf(h, out id);
    try { string n = System.Diagnostics.Process.GetProcessById((int)id).ProcessName; return n == "ac4" || n == "acfa"; } catch { return false; }
  }
  // Windows refuses this to a program in the background (a click then goes nowhere), except to one that shares the front window's input, and
  // not always to that. So the game's window is kept above all others (only the game's, until it closes), and if it is still not the active
  // one, a click on its title bar makes it so, as a person would.
  public static bool SetForegroundWindow(IntPtr h) {
    bool game = IsGame(h);
    if (game) SetWindowPos(h, (IntPtr)(-1), 0, 0, 0, 0, 0x13);
    for (int i = 0; i < 3; ++i) {
      if (Try(h)) return true;
      System.Threading.Thread.Sleep(100);
    }
    RECT r;
    if (!game || !GetWindowRect(h, out r)) return false;
    POINT p;
    p.X = r.L + 300;
    p.Y = r.T + 14;
    SetCursorPos(p.X, p.Y);
    System.Threading.Thread.Sleep(50);
    if (GetAncestor(WindowFromPoint(p), 2) != h) return false;
    mouse_event(2, 0, 0, 0, UIntPtr.Zero);
    System.Threading.Thread.Sleep(40);
    mouse_event(4, 0, 0, 0, UIntPtr.Zero);
    System.Threading.Thread.Sleep(250);
    return GetForegroundWindow() == h;
  }
  static bool Try(IntPtr h) {
    if (ToFront(h) && GetForegroundWindow() == h) return true;
    uint front = ThreadOf(GetForegroundWindow(), IntPtr.Zero), me = GetCurrentThreadId();
    if (front == 0 || front == me) return false;
    bool attached = AttachThreadInput(me, front, true);
    ToFront(h);
    if (attached) AttachThreadInput(me, front, false);
    return GetForegroundWindow() == h;
  }
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, uint flags);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
  [DllImport("user32.dll")] public static extern IntPtr GetShellWindow();
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern uint MapVirtualKey(uint code, uint type);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
  // Sends the key straight to the window, so the game need not have the focus
  // (and the person at the keyboard keeps theirs).
  public static void Post(IntPtr h, byte vk, bool extended, int holdMs) {
    PostMessage(h, 0x0007, IntPtr.Zero, IntPtr.Zero);  // WM_SETFOCUS: the game's input only listens while it believes it has focus
    uint scan = MapVirtualKey(vk, 0);
    uint ext = extended ? 1u : 0u;
    IntPtr down = (IntPtr)(1 | (scan << 16) | (ext << 24));
    IntPtr up = (IntPtr)(1 | (scan << 16) | (ext << 24) | (1u << 30) | (1u << 31));
    PostMessage(h, 0x100, (IntPtr)vk, down);
    System.Threading.Thread.Sleep(holdMs);
    PostMessage(h, 0x101, (IntPtr)vk, up);
  }
  // Keeps the window above others without activating it (no keyboard focus), so
  // screenshots of it are not covered by whatever the person is using.
  public static void KeepOnTop(IntPtr h) {
    SetWindowPos(h, (IntPtr)(-1), 0, 0, 0, 0, 0x0001 | 0x0002 | 0x0010);  // NOSIZE | NOMOVE | NOACTIVATE
  }
  public static void Press(byte vk, bool extended, int holdMs) {
    byte scan = (byte)MapVirtualKey(vk, 0);
    uint ext = extended ? 1u : 0u;
    keybd_event(vk, scan, ext, UIntPtr.Zero);
    System.Threading.Thread.Sleep(holdMs);
    keybd_event(vk, scan, ext | 2u, UIntPtr.Zero);
  }
}
"@
}
[Drv]::SetProcessDPIAware() | Out-Null

# The test copies' controllers (tools\testpad.ps1, tools\pads.ps1).
$script:Pad = $null
$script:PadMap = @{
    enter = 'Start'; space = 'A'; backspace = 'B'; tab = 'Back'
    up = 'Up'; down = 'Down'; left = 'Left'; right = 'Right'
    w = 'Up'; s = 'Down'; a = 'Left'; d = 'Right'
    l = 'X'; k = 'Y'; q = 'LeftShoulder'; e = 'RightShoulder'
}
if (-not ('XPad' -as [type])) {
Add-Type -MemberDefinition '[DllImport("xinput1_4.dll")] public static extern int XInputGetState(int i, out long s);' -Name XPad -Namespace NavNative
}
function Nav-PadSlotTaken([int]$i) {
    $st = 0L
    return ([NavNative.XPad]::XInputGetState($i, [ref]$st) -eq 0)
}
# A pad server (work\padserver.ps1) keeps one virtual pad connected for a whole session; while it runs, presses are handed to it
# and nothing connects or disconnects.
function Nav-PadServerAlive {
    $f = "$script:Root\work\pad.alive"
    if (-not (Test-Path $f)) { return $false }
    return (((Get-Date).Ticks - [int64](Get-Content $f)) -lt 30000000)
}
# The pads of tools\pads.ps1, one for each copy of a multiplayer test. $env:NAV_PAD (1, 2, ...) says whose pad the presses go to. A copy started
# with its slot (--ac4_test_pad, --acfa_test_pad) listens to no other, and needs neither the mouse nor the front window.
$script:PadsDir = if ($env:NAV_PADS_DIR) { $env:NAV_PADS_DIR } else { "$script:Root\work\pads" }   # (NAV_PADS_DIR: each test of a run has pads of its own)
# The controllers are private (tools\testpad.ps1): numbers from 10 up, unknown to Windows. -Real: virtual Xbox controllers in Windows (slots 0 to
# 3), for the own-pad test only, since Windows' own apps hear those too.
function Nav-PadsStart([int]$Count = 2, [switch]$Real) {
    Nav-PadsStop
    $owner = if ($env:NAV_PADS_OWNER) { $env:NAV_PADS_OWNER } else { "$PID" }   # (NAV_PADS_OWNER: a caller that needs the pads after this script ends, tools\same_save_test.ps1)
    $argv = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSScriptRoot\pads.ps1`"", '-Count', $Count, '-Dir', "`"$script:PadsDir`"", '-Owner', $owner)
    if ($Real) { $argv += '-Real' }
    Start-Process powershell -WindowStyle Hidden -ArgumentList $argv
    $end = (Get-Date).AddSeconds(20)
    while (-not (Test-Path "$script:PadsDir\slots.txt") -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 100 }
    $slots = @(Get-Content "$script:PadsDir\slots.txt" -ErrorAction SilentlyContinue | ForEach-Object { [int]$_ })
    # (-Real: a pad Windows gave no controller slot says 255 (XInput has four slots, 0 to 3): a copy tied to it would hear nothing)
    if ($slots.Count -ne $Count -or @($slots | Where-Object { $_ -lt $(if ($Real) { 0 } else { 10 }) -or $_ -gt $(if ($Real) { 3 } else { 99 }) }).Count) {
        Nav-PadsStop
        throw "the test controllers did not come up (numbers: $slots)$(if ($Real) { ': Windows has four controller slots, and other pads hold them' })"
    }
    return $slots
}
function Nav-PadsStop {
    if (-not (Test-Path "$script:PadsDir\slots.txt")) { return }
    Set-Content "$script:PadsDir\quit" 'quit'
    $end = (Get-Date).AddSeconds(5)
    while ((Test-Path "$script:PadsDir\slots.txt") -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 100 }
    Remove-Item "$script:PadsDir\*" -ErrorAction SilentlyContinue   # (one that was ended by force left these)
}
# Sticks and triggers of one pad, until the next call: "LX LY RX RY LT RT [Button,Button]".
# Mutes the game copies a test started (2026-12-14: no sound in any test). Only their own volume in Windows' mixer: tools\mute.ps1.
function Nav-Mute([int[]]$Ids) {
    Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSScriptRoot\mute.ps1`"", '-Ids', ($Ids -join ',') | Out-Null
}
# Holds sticks and triggers of one pad: "LX LY RX RY LT RT [Button,Button]". Every hold goes through here, and is let go by
# tools\pads_letgo.ps1, a program of its own: once one of $Logs has a line like $Pattern (the match is over), or after $Seconds, also if the
# test that held it stops or fails. -InMatch: held only while the logs (the copies') say the game shows no menu, and nothing otherwise:
# held in a menu, a stick and triggers go through it on their own.
$script:InMatch = 'state: top=.* focus=0\s*$'   # (what this game's "state:" line says during a match)
function Nav-PadHold([int]$Pad, [string]$State, [string[]]$Logs = @(), [string]$Pattern = '', [int]$Seconds = 180, [switch]$InMatch, [string]$Then = '', [double]$After = 0, [long[]]$Behind = @()) {
    $nothing = $State -match '^[0\s]*$'
    if (-not $InMatch -or $nothing) {
        for ($try = 0; $try -lt 30; $try++) {   # (the pads' own program reads the file now and then)
            try { Set-Content "$script:PadsDir\$Pad.hold" $State -ErrorAction Stop; break } catch { Start-Sleep -Milliseconds 100 }
        }
    }
    if ($nothing) { return }
    $argv = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSScriptRoot\pads_letgo.ps1`"", '-Pad', "$Pad", '-Seconds', "$Seconds", '-PadsDir', "`"$script:PadsDir`"")
    if ($Logs) { $argv += '-Logs', "`"$($Logs -join '|')`"" }
    if ($Pattern) { $argv += '-Pattern', "`"$Pattern`"" }
    if ($InMatch) { $argv += '-State', "`"$State`"", '-InMatch', "`"$script:InMatch`"" }
    if ($Then) { $argv += '-Then', "`"$Then`"", '-After', "$After" }   # (a fight: forward, then standing and firing; tools\pads_letgo.ps1)
    if ($Behind) { $argv += '-Behind', "`"$($Behind -join '|')`"" }   # (the length of each log before this match, when it is not the first in them)
    Start-Process powershell -WindowStyle Hidden -ArgumentList $argv | Out-Null
}
# What a pilot of a test match fires, for Nav-PadHold's -Then, once they stand in front of each other: the strong one both weapons, the other the
# machine gun, and the heavy weapon too until every pilot has lost AP. (Primal Armor takes nearly all of the machine gun's hits: until 2026-12-26 it
# was luck whether the strong one lost any AP, and a match failed as "never hit".) Two who fire everything all along would destroy each other at once.
# After 34 s, when the ammunition is gone, A and X bring out the other weapons. -Wait: stands there for so many seconds first.
function Nav-Fire([bool]$Strong, [double]$Wait = 0) {
    $fire = if ($Strong) { 'RightShoulder,LeftShoulder' } else { 'RightShoulder,LeftShoulder*' }
    return "$(if ($Wait) { "0 0 0 0 0 0 @$Wait; " })0 0 0 0 0 0 $fire pulse @34; 0 0 0 0 0 0 A,X @0.35; 0 0 0 0 0 0 @1.5; 0 0 0 0 0 0 $fire pulse"
}
# Whether the pads of the folder are really there. (Their slots.txt alone says nothing: pads ended by force leave it, and their numbers are given to another
# test's pads: two copies then listened to one controller, 2026-12-25)
function Nav-PadsAlive {
    if (-not (Test-Path "$script:PadsDir\slots.txt")) { return $false }
    return [bool]@(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -and $_.CommandLine -match 'pads\.ps1"' -and $_.CommandLine.Contains("-Dir `"$script:PadsDir`"") }).Count
}
function Nav-PadConnect {
    if ($env:NAV_PAD) { $script:Pad = 'pads'; return }
    if ($script:Pad) { return }
    if (Nav-PadServerAlive) { $script:Pad = 'server'; return }
    # (a script that made no pads of its own, as the menu scripts run by hand: one private controller, until the script ends)
    if (-not (Nav-PadsAlive)) { Nav-PadsStart 1 | Out-Null }
    $env:NAV_PAD = '1'; $script:Pad = 'pads'
}
function Nav-PadDisconnect {
    $script:Pad = $null
}
function Nav-PadPress([string]$Name, [int]$Ms = 80) {
    if ($script:Pad -eq 'pads') {
        $f = "$script:PadsDir\$($env:NAV_PAD).press"
        Set-Content "$f.new" "$Name $Ms"; Move-Item "$f.new" $f -Force
        $end = (Get-Date).AddSeconds(5)
        while ((Test-Path $f -ErrorAction SilentlyContinue) -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 15 }
        if (Test-Path $f -ErrorAction SilentlyContinue) { "the virtual pads do not answer (tools\pads.ps1)"; return }
        Start-Sleep -Milliseconds 110
        return
    }
    if ($script:Pad -eq 'server') {
        $dir = "$script:Root\work"
        Remove-Item "$dir\pad.done" -ErrorAction SilentlyContinue
        Set-Content "$dir\pad.cmd" "$Name,WaitMs=0"
        $end = (Get-Date).AddSeconds(10)
        while (-not (Test-Path "$dir\pad.done") -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 20 }
        Start-Sleep -Milliseconds 110
        return
    }
    "no test controller is connected (Nav-PadConnect)"
}

$script:Vk = @{ enter = 0x0D; space = 0x20; backspace = 0x08; esc = 0x1B; tab = 0x09
                up = 0x26; down = 0x28; left = 0x25; right = 0x27 }
1..12 | ForEach-Object { $script:Vk["f$_"] = 0x6F + $_ }
$script:Extended = @('up', 'down', 'left', 'right')

# NAV_PID picks one of several running copies (two-copy multiplayer tests). NAV_COPY names the test copy this script drives (its folder
# %USERPROFILE%\ac4_test_<NAV_COPY>, default a): with it set, Nav-Game and Nav-Stop see only the copy started on that folder, so tests
# that run at the same time (X360 decomp\tools\test_master.ps1) never find or close each other's game.
$script:TestCopy = if ($env:NAV_COPY) { $env:NAV_COPY } else { 'a' }
$script:TestDir = "$env:USERPROFILE\ac4_test_$script:TestCopy"
$script:CopyPid = 0
function Nav-CopyProcs { Get-CimInstance Win32_Process -Filter "Name='$script:Game.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match ([regex]::Escape("ac4_test_$script:TestCopy") + '(?![\w])') } }
function Nav-Game {
    if ($env:NAV_PID) { return Get-Process -Id ([int]$env:NAV_PID) -ErrorAction SilentlyContinue }
    if (-not $env:NAV_COPY) { return Get-Process $script:Game -ErrorAction SilentlyContinue | Select-Object -First 1 }
    if ($script:CopyPid) { $p = Get-Process -Id $script:CopyPid -ErrorAction SilentlyContinue; if ($p -and $p.ProcessName -eq $script:Game) { return $p } }
    $c = Nav-CopyProcs | Select-Object -First 1
    $script:CopyPid = if ($c) { [int]$c.ProcessId } else { 0 }
    if ($c) { return Get-Process -Id $c.ProcessId -ErrorAction SilentlyContinue }
}

# (only test copies: started on a test folder (ac4_test_*, Nav-TestData) or tied to a test pad (--ac4_test_pad). A copy the player
# started himself, or one of another run's named copies (NAV_COPY), is never closed here)
function Nav-Stop {
    if ($env:NAV_COPY) { Nav-CopyProcs | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }; $script:CopyPid = 0; return }
    Get-CimInstance Win32_Process -Filter "Name='$script:Game.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -match 'ac4_test_[A-Za-z0-9]+|--ac4_test_pad=' -and $_.CommandLine -notmatch 'ac4_test_w\d' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}

# The tests never play from the player's own folder (Saved Games\Armored Core 4: saves, settings, online identity): every
# copy Nav-Launch starts gets a folder of its own (--user_data_root), made anew from a seed at each launch. The seed is taken
# once, read only, from the player's folder: the profiles' saves, the regulations and the controller list; never ac4.toml, the
# online files or the logs. A real save or delete in a test changes only the copy. Its folder: %USERPROFILE%\ac4_test_a.
$script:TestSeed = "$script:Root\work\ac4_test_seed"
function Nav-TestData([string]$Copy = $script:TestCopy, [string]$From = "$env:USERPROFILE\Saved Games\Armored Core 4", [string]$Seed = $script:TestSeed,
                      [string]$To = "$env:USERPROFILE\ac4_test_$Copy") {
    if (-not (Test-Path $Seed)) {
        if (-not (Test-Path "$From\B13EBABEBABEBABE")) { throw "there is no save to make the test save from ($From)" }
        New-Item -ItemType Directory -Force $Seed | Out-Null
        foreach ($item in @(Get-ChildItem $From -Directory -Filter 'B13EBABE*') + @(Get-Item "$From\regulations", "$From\gamecontrollerdb.txt" -ErrorAction SilentlyContinue)) {
            Copy-Item $item.FullName (Join-Path $Seed $item.Name) -Recurse
        }
    }
    # (all but the copy's cache, the menus the game patched for itself: kept, so a launch does not install them again)
    New-Item -ItemType Directory -Force $To | Out-Null
    Get-ChildItem $To | Where-Object Name -ne 'cache' | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    Get-ChildItem $Seed | ForEach-Object { Copy-Item $_.FullName (Join-Path $To $_.Name) -Recurse }
    if ($env:NAV_ONLINE_KEY -and (Test-Path $env:NAV_ONLINE_KEY)) { Copy-Item $env:NAV_ONLINE_KEY "$To\online_key.txt" }   # (a kept pilot, for a test that signs in; the server is not known yet)
    return $To
}
# The options run_tests.ps1 -GameArgs gave match copy $n (1 is the first): one set for all copies, or one for each with | between them.
function Nav-GameArgs([int]$n) {
    $sets = @("$env:NAV_GAME_ARGS" -split '\|'); $set = if ($sets.Count -eq 1) { $sets[0] } elseif ($n -le $sets.Count) { $sets[$n - 1] } else { '' }
    @($set -split '\s+' | Where-Object { $_ })
}
. "$PSScriptRoot\keep_logs.ps1"
. "$PSScriptRoot\test_build.ps1"
function Nav-Launch([string[]]$GameArgs = @()) {
    Nav-Stop
    Start-Sleep -Milliseconds 500
    # (only by a launch that writes it: a copy with a log of its own left it alone only when nobody had it open, and beside a match, whose first
    # copy writes it, every start of the menu suite failed here)
    $own = "$script:Root\$script:Game\run.log"; $to = "$(@($GameArgs | Where-Object { $_ -like '--log_file=*' }) | Select-Object -Last 1)" -replace '^[^=]*=', '' -replace '"', '' -replace '/', '\'
    if ($to -eq $own -or (-not $to -and -not $env:NAV_COPY -and -not $env:NAV_LOG)) { Clear-OldLog $own }
    # (--ac4_test_saved_games: a folder instead of Windows' Saved Games, tests\ac4_startup_test.ps1: the copy's data and settings are in it)
    if (-not @($GameArgs | Where-Object { $_ -like '--user_data_root=*' -or $_ -like '--ac4_test_saved_games=*' }).Count) {
        # (NAV_KEEP_DATA: a planned restart inside a case, an option kept after a restart: the copy's folder as the last launch left it)
        $data = if ($env:NAV_KEEP_DATA -and (Test-Path $script:TestDir)) { $script:TestDir } else { Nav-TestData }
        $GameArgs = @($GameArgs) + "--user_data_root=$data"
        # (the copy has no settings file of its own, and the player's is never read: the test copies' settings are fixed here,
        # each one only if the test gave none of its own; the game takes no option given twice)
        foreach ($o in @('--fullscreen=false', '--window_width=1152', '--window_height=648', '--log_level=debug', '--gpu_plugin=xenos',
                         '--input_backend=xinput', '--video_mode_width=1280', '--video_mode_height=720', '--mnk_mode=false')) {
            $name = ($o -split '=')[0]
            # (a planned restart keeps the settings the copy saved: INPUT DEVICE is then the file's, not this default)
            if ($name -eq '--mnk_mode' -and $env:NAV_KEEP_DATA -and (Select-String -Path "$data\ac4.toml" -Pattern '^\s*mnk_mode\s*=' -Quiet -ErrorAction SilentlyContinue)) { continue }
            if (-not @($GameArgs | Where-Object { $_ -like "$name=*" }).Count) { $GameArgs += $o }
        }
    }
    # (the copy's own mouse and keyboard: it ignores the real ones; Nav-Input writes to the folder)
    # (NAV_NO_TEST_INPUT: a copy that hears the real mouse and keyboard, for the control in tests\test_input_check.ps1 only)
    if (-not $env:NAV_NO_TEST_INPUT -and -not @($GameArgs | Where-Object { $_ -like '--ac4_test_input=*' }).Count) {
        $in = "$script:Root\work\input_$script:TestCopy"
        New-Item -ItemType Directory -Force $in | Out-Null
        $GameArgs = @($GameArgs) + "--ac4_test_input=`"$($in -replace '\\', '/')`""
    }
    # (a copy started without a controller of its own gets one: no test copy ever listens to Windows' controllers unasked)
    if (-not @($GameArgs | Where-Object { $_ -like '--ac4_test_pad=*' }).Count) {
        Nav-PadConnect
        $GameArgs = @($GameArgs) + "--ac4_test_pad=$(Get-Content "$script:PadsDir\slots.txt" | Select-Object -First 1)"
    }
    $script:Build = Test-Build $script:Build   # (tests run it from a fixed folder: tools\test_build.ps1)
    $launch = @{ FilePath = "$script:Build\$script:Game.exe"; WorkingDirectory = $script:Build }
    if ($GameArgs.Count) { $launch.ArgumentList = $GameArgs }
    Start-Turn   # (never two in the same moment: tools\test_build.ps1)
    $game = Start-Process @launch -PassThru
    # (a failed test's logs are kept: tools\keep_logs.ps1. Its log is the one named here, or else the game's own in the copy's data folder)
    $named = { param($o) $a = @($GameArgs | Where-Object { $_ -like "$o=*" }) | Select-Object -Last 1; if ($a) { ($a -replace '^[^=]*=', '').Trim('"') -replace '/', '\' } }
    if ($f = & $named '--log_file') { Keep-Log $f $script:TestCopy $game.Id }
    elseif ($f = & $named '--ac4_test_saved_games') { Keep-Log "$f\Armored Core 4\logs" $script:TestCopy $game.Id -Folder }
    else { Keep-Log "$(& $named '--user_data_root')\logs" $script:TestCopy $game.Id -Folder }
    Nav-Mute $game.Id
    if ($GameArgs -notcontains '--fullscreen=true' -and -not $env:NAV_NO_PLACE) { Nav-PlaceOnce $game.Id }   # (a fullscreen window is never moved: tests\ac4_display_test.ps1)
}

# Places a test copy's window once, as soon as it exists (not after the boot), without making it the active window: its
# client area at the top left of the leftmost screen's left half (another test's copies have the right half). Every copy a
# test starts with Nav-Launch is placed so, once; nothing moves it afterwards. (Copies of the two-copy tests are placed
# once by Nav-SideBySide instead.)
if (-not ('NavPlace' -as [type])) {
Add-Type -MemberDefinition '[StructLayout(LayoutKind.Sequential)] public struct PT { public int X, Y; }
[DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref PT p);' -Name NavPlace -Namespace NavNative
}
# The window spots the test master gave this test (TEST_PLACES, "x,y;x,y": each copy's visible top left corner; X360 decomp\tools\test_master.ps1),
# or nothing for a script run by hand: the layout's usual place then.
function Nav-Place([int]$n) { $p = @("$env:TEST_PLACES" -split ';' | Where-Object { $_ }); if ($n -lt $p.Count) { return , @($p[$n] -split ',' | ForEach-Object { [int]$_ }) } }
function Nav-PlaceOnce([int]$Id) {
    Add-Type -AssemblyName System.Windows.Forms
    $h = Nav-WindowOf $Id
    if ($h -eq [IntPtr]::Zero) { return }
    # (the test layout's row without its left copy: the visible right edge at 2308, where the status window begins; the top of the main screen)
    $main = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $v = New-Object NavNative.NavFrame+R
    if ([NavNative.NavFrame]::DwmGetWindowAttribute($h, 9, [ref]$v, 16) -ne 0) { [void][NavNative.NavFrame]::GetWindowRect($h, [ref]$v) }
    $at = Nav-Place 0
    if ($at) { Nav-PlaceVisible $h $at[0] $at[1] | Out-Null; return }
    Nav-PlaceVisible $h ($main.X + $script:RowRight - ($v.Rt - $v.L)) $main.Y | Out-Null
}

# Puts the copies of a multiplayer test next to each other, in the order given: on the main screen as many as fit (in the middle of it), the
# others on the next screen. None covers another, so each can be seen, photographed and clicked. Everything here that clicks asks for the
# window's place every time, so a window may also be moved by hand.
function Nav-SideBySide([int[]]$Ids) {
    Add-Type -AssemblyName System.Windows.Forms
    $left = New-Object System.Collections.Generic.List[object]
    foreach ($id in $Ids) {
        $end = (Get-Date).AddSeconds(30); $p = $null
        while ((Get-Date) -lt $end) {
            $p = Get-Process -Id $id -ErrorAction SilentlyContinue
            if (-not $p -or $p.MainWindowHandle -ne [IntPtr]::Zero) { break }
            Start-Sleep -Milliseconds 200
        }
        if ($p -and $p.MainWindowHandle -ne [IntPtr]::Zero) { $left.Add($p.MainWindowHandle) }
    }
    $screens = @([Windows.Forms.Screen]::AllScreens | Sort-Object { -not $_.Primary })
    for ($n = 0; $n -lt $screens.Count -and $left.Count; $n++) {
        $area = $screens[$n].WorkingArea
        $row = @(); $wide = 0; $high = 0
        foreach ($h in $left) {
            $r = New-Object Drv+RECT
            [Drv]::GetWindowRect($h, [ref]$r) | Out-Null
            if ($row.Count -and $wide + $r.R - $r.L -gt $area.Width) { break }
            $row += , @($h, ($r.R - $r.L)); $wide += $r.R - $r.L; $high = [math]::Max($high, $r.B - $r.T)
        }
        # (a screen too narrow for two, and no other screen: they overlap as little as they can)
        if ($n -eq $screens.Count - 1 -and $row.Count -lt $left.Count) {
            $row = @($left | ForEach-Object { $r = New-Object Drv+RECT; [Drv]::GetWindowRect($_, [ref]$r) | Out-Null; , @($_, ($r.R - $r.L)) })
            $step = [int](($area.Width - $row[-1][1]) / [math]::Max(1, $row.Count - 1))
            for ($i = 0; $i -lt $row.Count; $i++) { [Drv]::SetWindowPos($row[$i][0], [IntPtr]::Zero, $area.X + $i * $step, $area.Y, 0, 0, 0x15) | Out-Null }
            return
        }
        $x = $area.X + [int][math]::Max(0, ($area.Width - $wide) / 2); $y = $area.Y + [int][math]::Max(0, ($area.Height - $high) / 2)
        foreach ($w in $row) { [Drv]::SetWindowPos($w[0], [IntPtr]::Zero, $x, $y, 0, 0, 0x15) | Out-Null; $x += $w[1]; $left.Remove($w[0]) | Out-Null }   # (place only)
    }
}

# The test layout (2026-12-16): one row at the very top of the main screen, edge to edge with no gap or overlap (each window's visible
# edge, without Windows' invisible resize borders). Two-copy tests (Nav-MultiLayout): A from the main screen's left edge, B right of it;
# every test copy is 1152x648 (game area), so A is 0..1154 and B 1154..2308, 680 tall (visible frames). The status window is right of
# them, from 2308 (tools\run_tests_status.ps1). A one-copy test (Nav-PlaceOnce) is the same row without A: its copy is in B's place.
$script:RowRight = 2308
if (-not ('NavFrame' -as [type])) {
Add-Type -MemberDefinition '[StructLayout(LayoutKind.Sequential)] public struct R { public int L, T, Rt, B; }
[DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr h, int a, out R r, int s);
[DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);' -Name NavFrame -Namespace NavNative
}
# Moves a window so that its visible frame's top left is at (x, y). Returns the visible width.
# Brings a test window in front of the other windows when it opens, without giving it the focus: put above all windows and back
# among the ordinary ones (HWND_TOPMOST then HWND_NOTOPMOST, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE), so it is on top until the
# person puts something over it, and the person keeps the window they are typing in.
function Nav-ToFront([IntPtr]$h) {
    [Drv]::SetWindowPos($h, [IntPtr](-1), 0, 0, 0, 0, 0x13) | Out-Null
    [Drv]::SetWindowPos($h, [IntPtr](-2), 0, 0, 0, 0, 0x13) | Out-Null
}
function Nav-PlaceVisible([IntPtr]$h, [int]$x, [int]$y) {
    $o = New-Object NavNative.NavFrame+R; $v = New-Object NavNative.NavFrame+R
    [void][NavNative.NavFrame]::GetWindowRect($h, [ref]$o)
    if ([NavNative.NavFrame]::DwmGetWindowAttribute($h, 9, [ref]$v, 16) -ne 0) { $v = $o }   # (9: the visible frame)
    [Drv]::SetWindowPos($h, [IntPtr]::Zero, $x - ($v.L - $o.L), $y - ($v.T - $o.T), 0, 0, 0x15) | Out-Null   # (place only: no size, no z-order, not activated)
    Nav-ToFront $h   # (in front of the other windows as it opens, without the focus)
    return ($v.Rt - $v.L)
}
function Nav-WindowOf([int]$Id) {
    $end = (Get-Date).AddSeconds(30)
    while ((Get-Date) -lt $end) {
        $p = Get-Process -Id $Id -ErrorAction SilentlyContinue
        if (-not $p) { return [IntPtr]::Zero }
        if ($p.MainWindowHandle -ne [IntPtr]::Zero) { return $p.MainWindowHandle }
        Start-Sleep -Milliseconds 100
    }
    return [IntPtr]::Zero
}
function Nav-MultiLayout([int[]]$Ids) {
    Add-Type -AssemblyName System.Windows.Forms
    $main = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
    $x = $main.X; $n = 0
    foreach ($id in $Ids) { $h = Nav-WindowOf $id; $at = Nav-Place $n; $n++; if ($h -eq [IntPtr]::Zero) { continue }; if ($at) { Nav-PlaceVisible $h $at[0] $at[1] | Out-Null } else { $x += Nav-PlaceVisible $h $x $main.Y } }
}

function Nav-Focus {
    $p = Nav-Game
    if (-not $p) { return $false }
    if ([Drv]::GetForegroundWindow() -ne $p.MainWindowHandle) {
        [Drv]::SetForegroundWindow($p.MainWindowHandle) | Out-Null
        Start-Sleep -Milliseconds 200
    }
    return $true
}

# The game only listens to the keyboard while Windows says it has the focus, so
# the script takes the focus for the moment of each key press and hands it back to
# the window the person was using (waits and polling in between leave it alone).
# --- the copy's own mouse and keyboard (--ac4_test_input, ac4\src\ac4_test_input.cpp) ---
# Every copy Nav-Launch starts gets a folder (work\input_<copy>) whose input.cmd the game reads as its mouse and keyboard; it then
# ignores the real ones. The steps below write there, so a test never moves the person's pointer or presses a real key. A copy
# started without it (by another script) is driven the same way when its command line has the setting; without it, the mouse and
# keyboard steps refuse to run rather than take the real pointer or keyboard.
$script:InputOf = @{}
function Nav-InputDir {
    $g = Nav-Game
    if (-not $g) { return '' }
    if ($script:InputOf.ContainsKey($g.Id)) { return $script:InputOf[$g.Id] }
    $c = (Get-CimInstance Win32_Process -Filter "ProcessId=$($g.Id)" -ErrorAction SilentlyContinue).CommandLine
    $d = if ($c -match '--ac4_test_input="([^"]+)"') { $Matches[1] } elseif ($c -match '--ac4_test_input=(\S+)') { $Matches[1] } else { '' }
    $d = $d -replace '/', '\'
    $script:InputOf[$g.Id] = $d
    return $d
}
# Hands lines to the copy (see the commands in ac4\src\ac4_test_input.cpp) and waits until it has done them all.
function Nav-Input([string[]]$Lines) {
    $d = Nav-InputDir
    if (-not $d) { throw 'this game copy has no test input (--ac4_test_input): refusing to use the real mouse or keyboard' }
    # (the copy renames input.cmd to input.cmd.taken while it works through it, and deletes that when done: both gone = done)
    $end = (Get-Date).AddSeconds(15)
    while (((Test-Path "$d\input.cmd") -or (Test-Path "$d\input.cmd.taken")) -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 10 }   # (an earlier command still being done)
    Set-Content "$d\input.cmd.new" $Lines
    Move-Item "$d\input.cmd.new" "$d\input.cmd" -Force
    $end = (Get-Date).AddSeconds(15)
    while (((Test-Path "$d\input.cmd") -or (Test-Path "$d\input.cmd.taken")) -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 10 }
    if ((Test-Path "$d\input.cmd") -or (Test-Path "$d\input.cmd.taken")) { "the game did not take its test input (work: $d)" }
}
# A point of the 1280x720 menu space (drawn 16:9 in the middle of the window) in the window's client area, in pixels.
function Nav-ClientPoint([double]$x, [double]$y) {
    $r = Nav-Rect
    if (-not $r) { return @(0, 0) }
    $w = $r.R - $r.L; $h = $r.B - $r.T
    $s = [math]::Min($w / 1280.0, $h / 720.0)
    return @([int](($w - 1280 * $s) / 2 + $x * $s), [int](($h - 720 * $s) / 2 + $y * $s))
}
# The key names of Nav-Keys' kb: items as SDL names (what the test input takes).
$script:SdlKey = @{ enter = 'Return'; space = 'Space'; backspace = 'Backspace'; esc = 'Escape'; tab = 'Tab'; up = 'Up'; down = 'Down'; left = 'Left'; right = 'Right' }
1..12 | ForEach-Object { $script:SdlKey["f$_"] = "F$_" }
$script:SdlKey.shift = 'Left Shift'; $script:SdlKey.ctrl = 'Left Ctrl'; $script:SdlKey.alt = 'Left Alt'
$script:MouseKey = @{ lmb = 'left'; rmb = 'right'; mmb = 'middle' }   # (the mouse buttons, which keys of the game can be bound to)
function Nav-Strokes([string]$Keys) {
    if (Nav-InputDir) {   # (the copy's own keyboard: the window need not be in front, and no real key is pressed)
        $lines = @('focus')
        foreach ($item in $Keys.Split(',')) {
            $k = $item.Trim().ToLower()
            if ($k -like 'wait:*') { $lines += "wait $([int]([double]$k.Substring(5) * 1000))"; continue }
            if ($script:MouseKey.ContainsKey($k)) { $lines += "click $($script:MouseKey[$k])", 'wait 140'; continue }
            if ($k -like 'type:*') {   # (text typed as a person does: for each character its key and the character it makes)
                foreach ($ch in $item.Trim().Substring(5).ToCharArray()) {
                    $up = [char]::IsUpper($ch)
                    if ($up) { $lines += 'keydown Left Shift' }
                    $lines += "keydown $([string]$ch.ToString().ToUpper())", "text $ch", 'wait 60', "keyup $([string]$ch.ToString().ToUpper())"
                    if ($up) { $lines += 'keyup Left Shift' }
                    $lines += 'wait 100'
                }
                continue
            }
            if ($k -match '^(\w+)\+(.+)$') {   # (a key with another held: "shift+up", "w+space")
                $kk = $Matches[2]; $mod = if ($script:SdlKey.ContainsKey($Matches[1])) { $script:SdlKey[$Matches[1]] } else { $Matches[1].ToUpper() }
                $kn = if ($script:SdlKey.ContainsKey($kk)) { $script:SdlKey[$kk] } elseif ($kk.Length -eq 1) { $kk.ToUpper() } else { $null }
                if (-not $kn) { "unknown key '$item'"; continue }
                $lines += "keydown $mod", 'wait 60', "key $kn", 'wait 60', "keyup $mod", 'wait 140'; continue
            }
            $n = if ($script:SdlKey.ContainsKey($k)) { $script:SdlKey[$k] } elseif ($k.Length -eq 1) { $k.ToUpper() } else { $null }
            if (-not $n) { "unknown key '$item'"; continue }
            $lines += "key $n", 'wait 140'
        }
        Nav-Input $lines
        return
    }
    throw 'this game copy has no test input (--ac4_test_input): refusing to press real keys'
}

# The game's log, read once: each call reads only what was written since the last one (the log of a whole run grows to megabytes, and it
# is asked for several times a second). A log that got shorter is read from its start; a script that makes the log anew calls Nav-ResetLog.
$script:logLines = New-Object System.Collections.Generic.List[string]
$script:logPos = 0; $script:logRest = ''
$script:logDecoder = [Text.Encoding]::UTF8.GetDecoder()
function Nav-ResetLog { $script:logLines.Clear(); $script:logPos = 0; $script:logRest = ''; $script:logDecoder = [Text.Encoding]::UTF8.GetDecoder() }
function Nav-ReadLog([string]$log) {
    try {
        $fs = New-Object IO.FileStream($log, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]'ReadWrite, Delete')
    } catch { Nav-ResetLog; return @() }
    try {
        if ($fs.Length -lt $script:logPos) { Nav-ResetLog }
        [void]$fs.Seek($script:logPos, [IO.SeekOrigin]::Begin)
        $buf = New-Object byte[] ([math]::Max(0, $fs.Length - $script:logPos))
        $n = 0; while ($n -lt $buf.Length) { $k = $fs.Read($buf, $n, $buf.Length - $n); if ($k -le 0) { break }; $n += $k }
        if ($n -gt 0) {
            $script:logPos += $n
            $chars = New-Object char[] ($script:logDecoder.GetCharCount($buf, 0, $n))
            [void]$script:logDecoder.GetChars($buf, 0, $n, $chars, 0)
            $parts = ($script:logRest + (New-Object string (,$chars))) -split "`n"
            for ($i = 0; $i -lt $parts.Count - 1; $i++) { if (-not $script:logSkip -or -not $parts[$i].Contains($script:logSkip)) { $script:logLines.Add($parts[$i]) } }   # (logSkip: tools\menu_suite.ps1, Boot)
            $script:logRest = $parts[-1]
        }
    } catch { } finally { $fs.Dispose() }
    $a = $script:logLines.ToArray()
    if ($script:logRest -ne '' -and (-not $script:logSkip -or -not $script:logRest.Contains($script:logSkip))) { $a += $script:logRest }   # (a line still being written counts, as it did when the whole file was read)
    return $a
}

# The game's picture on the screen: the window's inside (client area), in screen pixels. Without its title bar and frame, so a copy
# in a window and one full screen are measured the same way.
if (-not ('DrvClient' -as [type])) {
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class DrvClient {
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
}
'@
}
function Nav-Rect {
    $p = Nav-Game
    if (-not $p) { return $null }
    $c = New-Object DrvClient+RECT
    [DrvClient]::GetClientRect($p.MainWindowHandle, [ref]$c) | Out-Null
    $o = New-Object DrvClient+POINT
    [DrvClient]::ClientToScreen($p.MainWindowHandle, [ref]$o) | Out-Null
    $r = New-Object Drv+RECT
    $r.L = $c.L + $o.X; $r.R = $c.R + $o.X; $r.T = $c.T + $o.Y; $r.B = $c.B + $o.Y
    return $r
}

function Nav-Probe([int]$x, [int]$y) {
    $r = Nav-Rect
    if (-not $r) { return $null }
    $bmp = New-Object Drawing.Bitmap 1, 1
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($r.L + 2 * $x, $r.T + 2 * $y, 0, 0, $bmp.Size)
    $c = $bmp.GetPixel(0, 0)
    $g.Dispose(); $bmp.Dispose()
    return @([int]$c.R, [int]$c.G, [int]$c.B)
}

function Nav-Lit([int]$x, [int]$y) {
    $c = Nav-Probe $x $y
    # Orange, even while it fades in: red clearly above green and blue.
    # Unlit buttons are neutral grey (r ~ g ~ b); the highlight is orange-brown even while
    # it fades in dim, so look for red clearly above blue and above green, not for brightness.
    return ($null -ne $c -and $c[0] -ge 45 -and ($c[0] - $c[2]) -ge 14 -and $c[0] -ge 1.15 * $c[1])
}

function Nav-Shot([string]$Name, [switch]$Full) {
    if (-not (Nav-Game)) { "game is not running; no screenshot"; return }
    $r = Nav-Rect
    $w = $r.R - $r.L; $h = $r.B - $r.T
    $bmp = New-Object Drawing.Bitmap $w, $h
    $g = [Drawing.Graphics]::FromImage($bmp)
    # (from the window itself, 2 = what the graphics card draws too: whatever covers it on the screen is not the test's business)
    $dc = $g.GetHdc()
    $drawn = [Drv]::PrintWindow((Nav-Game).MainWindowHandle, $dc, 3)   # (1: the inside only, as Nav-Rect)
    $g.ReleaseHdc($dc)
    if (-not $drawn) { $g.CopyFromScreen($r.L, $r.T, 0, 0, $bmp.Size) }
    $out = "$script:Root\work\$Name.png"
    if ($Full) {
        $bmp.Save($out)
    } else {
        # Half size is plenty for reading menus and keeps the files small.
        $small = New-Object Drawing.Bitmap $bmp, ([int]($w / 2)), ([int]($h / 2))
        $small.Save($out); $small.Dispose()
    }
    $g.Dispose(); $bmp.Dispose()
    "shot -> $out"
}

function Nav-Keys([string]$Keys) {
    Nav-PadConnect
    foreach ($item in $Keys.Split(',')) {
        $k = $item.Trim().ToLower()
        if (-not (Nav-Game)) { "game is not running (stopped at '$item')"; break }
        if ($k -like 'wait:*') { Start-Sleep -Milliseconds ([int]([double]$k.Substring(5) * 1000)); continue }
        if ($k -like 'kb:*') { Nav-Strokes $k.Substring(3); continue }
        if ($k -like 'pad:*') { Nav-PadPress $k.Substring(4); continue }
        if ($k -match '^hold:(\w+):(\d{2,4})$' -and $script:PadMap.ContainsKey($Matches[1])) { Nav-PadPress $script:PadMap[$Matches[1]] ([math]::Min(1500, [int]$Matches[2])); continue }   # (held so many ms, 1.5 s at most: the pad counts as idle after 2 s with no word from its script)
        if ($script:PadMap.ContainsKey($k)) { Nav-PadPress $script:PadMap[$k]; continue }
        "unknown key '$item'"
    }
}
