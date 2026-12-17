# Runs a whole sequence of mouse steps in ONE PowerShell process, waiting on the game's log instead of fixed pauses.
#   powershell -File tools\seq.ps1 -Steps "go 1119,424; go 180,234; shot acsis"
# Steps (separated by ';'), positions in menu space (1280x720, centred in the window):
#   go x,y [settle]     move there (the hover lands), click, wait for the game to log the press, then settle (default 350 ms)
#   hover x,y [settle]  move there and wait for the game to log the focus (default settle 250 ms)
#   right x,y [settle]  move, right click, wait for the log, settle
#   middle x,y [settle] / x1 x,y [settle] / x2 x,y [settle]   the same with the middle button (Y on the pad) / the first side button (X) / the second (START)
#   wheel n [settle]    wheel notches at the current pointer (positive up)
#   untilnew pattern [Ns]  like until, but only lines logged from now on
#   lit x,y [Ns]        wait until the pixel there is the orange highlight (a button that is up and selected)
#   wait ms             fixed wait
#   until pattern [Ns]  wait (default 8 s) for a log line containing the text, looking from the start of the PREVIOUS step
#                       (so a line the last click already caused counts); e.g. "until top dialog is now 5s"
#   shot name           screenshot to work\name.png
#   title               launch + skip the logos with clicks + pass PRESS START (the title menu is up when it returns)
# The press log lines it waits for: "pressed", "click on", "clicked", "right click", "list row", "colour set", "mission tile",
# "to the dialog's handler", "page arrow", "part", "PAINT mode". If none comes within 3 s the step goes on (clicks that do
# nothing are not an error).
param([string]$Steps, [string]$GameArgs = "--ac4_log_mouse_menu=true")
. "$PSScriptRoot\nav.ps1"
. "$PSScriptRoot\trace.ps1"
Trace "seq start: $Steps"
Add-Type -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
[DllImport("user32.dll")] public static extern void mouse_event(uint f, int dx, int dy, int d, UIntPtr e);
[DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(System.Drawing.Point p);
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
'@ -Name Ms -Namespace NMs -ReferencedAssemblies System.Drawing -ErrorAction SilentlyContinue
Add-Type -AssemblyName System.Windows.Forms
$root = Split-Path $PSScriptRoot -Parent
$log = if ($env:NAV_LOG) { $env:NAV_LOG } else { "$root\ac4\run.log" }   # NAV_PID / NAV_LOG / NAV_NOLAUNCH: drive a copy that is already running
$old = [Windows.Forms.Cursor]::Position
$script:fg = $false
$script:prevLines = 0
# (The game keeps the log open for writing; Nav-ReadLog reads only what is new since its last call.)
function ReadLog { return Nav-ReadLog $log }
function LogLines { return @(ReadLog).Count }
function LogSince($from, $pat) {
    $l = ReadLog
    for ($i = $from; $i -lt $l.Count; $i++) { if ($l[$i] -match $pat) { return $true } }
    return $false
}
function WaitLog($from, $pat, $sec) {
    $e = (Get-Date).AddSeconds($sec)
    while ((Get-Date) -lt $e) { if (LogSince $from $pat) { return $true }; Start-Sleep -Milliseconds 40 }
    return $false
}
function Pt([double]$x, [double]$y) {
    $r = Nav-Rect
    if (-not $r) { return @(0, 0) }
    $w = $r.R - $r.L; $h = $r.B - $r.T
    $s = [math]::Min($w / 1280.0, $h / 720.0)
    return @([int]($r.L + ($w - 1280 * $s) / 2 + $x * $s), [int]($r.T + ($h - 720 * $s) / 2 + $y * $s))
}
function Focus {
    $g = Nav-Game
    if (-not $g -or $g.MainWindowHandle -eq [IntPtr]::Zero) { return $false }
    if ([Drv]::GetForegroundWindow() -ne $g.MainWindowHandle) { [Drv]::SetForegroundWindow($g.MainWindowHandle) | Out-Null; Start-Sleep -Milliseconds 60 }
    return $true
}
# The mouse steps go to the copy's own mouse (--ac4_test_input, tools\nav.ps1 Nav-Input): the person's pointer is never moved, and
# the window need not be in front. A copy without it is refused (Nav-Input throws) rather than driven with the real pointer.
function MoveTo([double]$x, [double]$y) {
    $c = Nav-ClientPoint $x $y
    Nav-Input @("move $($c[0]) $($c[1])") | Out-Null
    Trace "moved to menu $x,$y = client $($c[0]),$($c[1]) (the copy's own mouse)"
}
$pressPat = 'mouse menu: (pressed|click on|right click|list row|colour set|mission tile|key |page arrow|part |PAINT mode|click at)'
function Click($right, $settle, $which = '') {
    $n = LogLines
    $b = if ($which) { $which } elseif ($right) { 'right' } else { 'left' }
    Nav-Input @("click $b") | Out-Null
    [void](WaitLog $n $pressPat 1.2)
    Start-Sleep -Milliseconds $settle
}
function LaunchToTitle {
    Trace "game args: [$GameArgs]"
    if (-not $env:NAV_NOLAUNCH) { Nav-Launch (($GameArgs -split "[| ]") | Where-Object { $_ }) }
    $e = (Get-Date).AddSeconds(90)
    while (-not (Nav-Game) -and (Get-Date) -lt $e) { Start-Sleep -Milliseconds 100 }
    while ((Get-Date) -lt $e -and -not (LogSince 0 'skipping the Xbox Live regulation check')) {
        if (Nav-Game -and (Nav-InputDir)) { MoveTo 640 360; Nav-Input @('click left') | Out-Null }
        Nav-Keys "enter" | Out-Null
        Start-Sleep -Milliseconds 250
    }
    $n = LogLines
    $nn = (@(ReadLog) | Where-Object { $_ -match 'skipping the Xbox Live regulation check' } | Select-Object -First 1)
    [void](WaitLog 0 'title: .*(menu|MULTIPLAYER)|top dialog is now 83' 4)   # the title menu is up
    Start-Sleep -Milliseconds 1200                # its fade-in
}
# Seq-Run runs the steps. A script that dot-sources this file with $SeqLibrary set gets the functions only and calls Seq-Run itself, in its
# own process (tools\menu_suite.ps1: no new PowerShell, and no reading of the whole log, for every case).
function Seq-Run([string]$Steps) {
    $old = [Windows.Forms.Cursor]::Position
    $script:prevLines = 0
    $t0 = Get-Date
    foreach ($raw in ($Steps -split ';')) {
        $st = $raw.Trim()
        if (-not $st) { continue }
        $stepStart = Get-Date
        Trace "step begin: $st"
        $linesBefore = LogLines
        $w = $st -split '\s+', 3
        $verb = $w[0]
        switch ($verb) {
            'title'  { LaunchToTitle }
            'go'     { $xy = $w[1] -split ','; $n0 = LogLines; MoveTo $xy[0] $xy[1]; [void](WaitLog $n0 'mouse menu: (focus|list row|mission tile|colour set)' 0.7); Start-Sleep -Milliseconds 80; Click $false $(if ($w[2]) { [int]$w[2] } else { 350 }) }
            'right'  { $xy = $w[1] -split ','; MoveTo $xy[0] $xy[1]; Start-Sleep -Milliseconds 100; Click $true $(if ($w[2]) { [int]$w[2] } else { 350 }) }
            'middle' { $xy = $w[1] -split ','; MoveTo $xy[0] $xy[1]; Start-Sleep -Milliseconds 100; Click $false $(if ($w[2]) { [int]$w[2] } else { 350 }) 'middle' }
            'x2'     { $xy = $w[1] -split ','; MoveTo $xy[0] $xy[1]; Start-Sleep -Milliseconds 100; Click $false $(if ($w[2]) { [int]$w[2] } else { 350 }) 'x2' }
            'x1'     { $xy = $w[1] -split ','; MoveTo $xy[0] $xy[1]; Start-Sleep -Milliseconds 100; Click $false $(if ($w[2]) { [int]$w[2] } else { 350 }) 'x1' }
            'hover'  { $xy = $w[1] -split ','; $n = LogLines; MoveTo $xy[0] $xy[1]; [void](WaitLog $n 'mouse menu: focus' 1.5); Start-Sleep -Milliseconds $(if ($w[2]) { [int]$w[2] } else { 250 }) }
            'wheel'  { Nav-Input @("wheel $([int]$w[1])") | Out-Null; Start-Sleep -Milliseconds $(if ($w[2]) { [int]$w[2] } else { 500 }) }
            'wait'   { Start-Sleep -Milliseconds ([int]$w[1]) }
            'until'  { $p = $st.Substring(6).Trim(); $sec = 8; if ($p -match '^(.*)\s+(\d+)s$') { $p = $Matches[1]; $sec = [int]$Matches[2] }; [void](WaitLog $script:prevLines ([regex]::Escape($p)) $sec) }
            'untilnew' { $p = $st.Substring(8).Trim(); $sec = 8; if ($p -match '^(.*)\s+(\d+)s$') { $p = $Matches[1]; $sec = [int]$Matches[2] }; [void](WaitLog (LogLines) ([regex]::Escape($p)) $sec) }
            'lit'    { $xy = $w[1] -split ','; $sec = if ($w[2]) { [int]($w[2] -replace 's','') } else { 20 }
                       $r = Nav-Rect; $hw = ($r.R - $r.L) / 2.0; $hh = ($r.B - $r.T) / 2.0; $sc = [math]::Min($hw / 1280.0, $hh / 720.0)
                       $px = [int](($hw - 1280 * $sc) / 2 + [double]$xy[0] * $sc); $py = [int](($hh - 720 * $sc) / 2 + [double]$xy[1] * $sc)
                       $e = (Get-Date).AddSeconds($sec); while ((Get-Date) -lt $e -and -not (Nav-Lit $px $py)) { Start-Sleep -Milliseconds 60 } }
            'shot'   { Nav-Shot $w[1] | Out-Null }
            default  { "unknown step '$st'" }
        }
        $script:prevLines = $linesBefore
        Trace ("step end: $st ({0:N1}s)" -f ((Get-Date) - $stepStart).TotalSeconds)
        if ($env:SEQ_TIME) { Write-Host ("{0,6:N1}s  {1}" -f ((Get-Date) - $stepStart).TotalSeconds, $st) }
    }
}
if (-not $SeqLibrary) { Seq-Run $Steps }

