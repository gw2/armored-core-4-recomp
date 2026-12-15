# The menu test suite: boots the game once to the mission menu (the hub) and runs every case in tests\menu_cases.ps1, each group
# entering a screen, trying its options (mouse and pad), checking what the game logged, and leaving again. Run it between builds;
# a FAIL names the group and the case, so the change that broke it can be bisected.
#
#   powershell -File tools\menu_suite.ps1                 run everything
#   powershell -File tools\menu_suite.ps1 -Only weapon    only the groups / cases whose name matches the text (a regular expression)
#   powershell -File tools\menu_suite.ps1 -Split          only the split-screen group (needs the second virtual pad it makes itself)
#   powershell -File tools\menu_suite.ps1 -NoBoot         use a game that is already at the mission menu (NAV_PID / NAV_LOG as seq.ps1)
#   powershell -File tools\menu_suite.ps1 -List           print the cases and stop
#
# What a case can check (tests\menu_cases.ps1 explains the fields): log lines that must / must not appear after its steps,
# and the game's state line ("[ac4] state: ... garage_page=N garage_focus=ID", written with --ac4_log_state=true).
# Results go to work\menu_suite.txt, screenshots of failures to work\suite_<case>.png. The exit code is the number of failures.
# The game's own FPS and animation make pixel checks fragile, so the suite reads the game's state and log, not the picture; a case
# may take a screenshot ("Shot") for a person to look at afterwards.
param([string]$Only = '', [switch]$NoBoot, [switch]$List, [switch]$KeepRunning, [switch]$NoRetry, [switch]$Split)

$root = Split-Path $PSScriptRoot -Parent
. "$PSScriptRoot\nav.ps1"
# The game's own settings (Saved Games\Armored Core 4\ac4.toml) are the player's: the log and the window are set here instead, so the suite
# neither depends on them nor changes them (a log_file there that names another folder made the suite wait for a log that never came).
if (-not $env:NAV_LOG) { $env:NAV_LOG = "$env:USERPROFILE\ac4_suite_run.log" }
$log = $env:NAV_LOG
$out = "$root\work\menu_suite.txt"
$gameArgs = "--ac4_log_mouse_menu=true --ac4_log_state=true --log_file=$($log -replace '\\', '/') --fullscreen=false"

function ReadLog {
    if (-not (Test-Path $log)) { return @() }
    try {
        $fs = New-Object IO.FileStream($log, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
        $sr = New-Object IO.StreamReader($fs, [Text.Encoding]::UTF8)
        $t = $sr.ReadToEnd(); $sr.Dispose(); $fs.Dispose()
        $a = @($t -split "`n")
        if ($a.Count -and $a[-1] -eq '') { $a = $a[0..($a.Count - 2)] }   # (the text ends in a newline: not a line of its own, or a count would skip a line)
        return $a
    } catch { return @() }
}
function LogCount { return @(ReadLog).Count }

# The cases.
$groups = & "$root\tests\menu_cases.ps1"
if ($Split) { $Only = '^SPLIT-SCREEN \(' }   # (the split-screen group alone)
if ($Only) { $groups = @($groups | ForEach-Object { $g = $_; if ($g.Name -match $Only) { $g } else { $c = @($g.Cases | Where-Object { $_.Name -match $Only }); if ($c) { $h = $g.Clone(); $h.Cases = $c; $h } } }) }
if ($List) { foreach ($g in $groups) { "[$($g.Name)]"; foreach ($c in $g.Cases) { "    $($c.Name)" } }; return }

# A second virtual pad (the game's player 2). It is made when a step first needs it and unplugged after each group.
$script:Pad2 = $null
function Pad2-Off { if ($script:Pad2) { try { $script:Pad2.Disconnect() } catch {}; $script:Pad2 = $null; Start-Sleep -Milliseconds 500 } }
function Pad2-Keys([string]$keys) {
    Nav-PadConnect
    if (-not $script:Pad2) { $script:Pad2 = $script:PadClient.CreateXbox360Controller(); $script:Pad2.Connect(); Start-Sleep -Milliseconds 1200 }
    $btn = [Nefarius.ViGEm.Client.Targets.Xbox360.Xbox360Button]
    foreach ($k in ($keys -split ',')) {
        $k = $k.Trim(); if (-not $k) { continue }
        if ($k -like 'wait:*') { Start-Sleep -Milliseconds ([int](1000 * [double]$k.Substring(5))); continue }
        $name = if ($script:PadMap.ContainsKey($k)) { $script:PadMap[$k] } else { $k }
        $b = $null
        foreach ($f in $btn.GetFields('Public,Static')) { if ($f.Name -ieq $name) { $b = $f.GetValue($null) } }
        if ($null -eq $b) { continue }
        $script:Pad2.SetButtonState($b, $true); Start-Sleep -Milliseconds 120; $script:Pad2.SetButtonState($b, $false); Start-Sleep -Milliseconds 180
    }
}

# Steps are seq.ps1 steps (mouse, in menu space) or "pad:<keys>" (Nav-Keys). Several can be chained with ';'.
function Run-Steps([string]$steps) {
    $mouse = @()
    $script:waitFrom = (LogCount)
    foreach ($raw in ($steps -split ';')) {
        $s = $raw.Trim()
        if (-not $s) { continue }
        if ($s -like 'startuntil:*') {   # press START now and then (the pad) until the pause menu's button is on the screen (a mission takes input some seconds after it begins)
            if ($mouse.Count) { $env:NAV_NOLAUNCH = '1'; & powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\seq.ps1" -Steps ($mouse -join ';') | Out-Null; $mouse = @() }
            $id = $s.Substring(11)
            $until = (Get-Date).AddSeconds(60)
            while ((Get-Date) -lt $until -and -not (((Last-Buttons) -match ('(^|\s)' + [regex]::Escape($id) + '@')) -and ((Last-State) -match 'top=(?!0{8})\w+ top_vtable=(?!8202E9F8)82'))) { Nav-Keys 'enter' | Out-Null; Start-Sleep -Milliseconds 3000 }   # (the buttons line stays after a menu closes: the state's top dialog says it is open)
        }
        elseif ($s -like 'waitbtn:*' -or $s -like 'waitlog:*') {   # wait (up to the seconds given, default 30) for a button on the screen / a text in the game's log
            if ($mouse.Count) { $env:NAV_NOLAUNCH = '1'; & powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\seq.ps1" -Steps ($mouse -join ';') | Out-Null; $mouse = @() }
            $what, $arg = $s -split ':', 2
            $arg, $secs = ($arg -split ',(?=\d+$)')
            $until = (Get-Date).AddSeconds($(if ($secs) { [int]$secs } else { 30 }))
            $startLine = $script:waitFrom
            while ((Get-Date) -lt $until) {
                if ($what -eq 'waitbtn') { if ((Last-Buttons) -match ('(^|\s)' + [regex]::Escape($arg) + '@')) { break } }
                else { if (((@(ReadLog) | Select-Object -Skip $startLine) -join "`n") -match [regex]::Escape($arg)) { break } }
                Start-Sleep -Milliseconds 250
            }
        }
        elseif ($s -like 'pad2:*') {   # keys of a second virtual pad (player 2: the split-screen's START, a second player's menus)
            if ($mouse.Count) { $env:NAV_NOLAUNCH = '1'; & powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\seq.ps1" -Steps ($mouse -join ';') | Out-Null; $mouse = @() }
            Pad2-Keys $s.Substring(5)
        }
        elseif ($s -like 'pad:*') {
            if ($mouse.Count) { $env:NAV_NOLAUNCH = '1'; & powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\seq.ps1" -Steps ($mouse -join ';') | Out-Null; $mouse = @() }
            Nav-Keys $s.Substring(4) | Out-Null
        }
        else { $mouse += $s }
    }
    if ($mouse.Count) { $env:NAV_NOLAUNCH = '1'; & powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\seq.ps1" -Steps ($mouse -join ';') | Out-Null }
}

function State-Lines { return @(ReadLog | Where-Object { $_ -match '\[ac4\] state:' }) }
function Last-Buttons { $b = @(ReadLog | Where-Object { $_ -match '\[ac4\] buttons:' }); if ($b.Count) { return ($b[-1] -replace '^.*buttons: ', '').Trim() } else { return '' } }
# Press B until the button $id is on the screen (at most $max times). "Apply changes to schematic?" (buttons 6 7 2) is answered NO.
# Returns true if it got there.
function Back-To([string]$id, [int]$max = 5) {
    for ($i = 0; $i -lt $max; $i++) {
        $bl = Last-Buttons
        if ($bl -match ("(^|\s)" + $id + "@")) { return $true }
        if ($bl -match '^dialog_vtable=82047908 6@\d+,\d+,\d+,\d+ 7@\d+,\d+,\d+,\d+$') { Run-Steps $(if ($script:backYes) { 'wait 700; hover 546,382 700; go 546,382 2200' } else { 'wait 700; hover 731,382 700; go 731,382 2200' }) }   # (a YES / NO question of two buttons: NO leaves things as they are; a group that leaves a screen with "Cancel editing?" says BackYes)
        elseif ($bl -match '(^|\s)6@\d+,\d+,\d+,\d+ 7@') { Run-Steps 'wait 700; hover 638,382 700; go 638,382 2200' }
        elseif ($bl -match '^dialog_vtable=82047908 1@\d+,\d+,\d+,\d+ 2@') { Nav-Keys 'wait:0.8,space,wait:1.6' | Out-Null }   # a two-button question (OK / CANCEL, YES / NO): the first button, the one the game has focused
        else { Nav-Keys 'wait:0.8,backspace,wait:1.4' | Out-Null }
    }
    return ((Last-Buttons) -match ("(^|\s)" + $id + "@"))
}

# A fingerprint of a part of the picture (x, y, w, h in the screenshot's coordinates: menu space plus 220 across), for cases that must see
# a screen part change (the chapter plate, a category name) or stay the same. Samples every 6th pixel.
function Region-Hash([string]$region) {
    $r = Nav-Rect
    if (-not $r) { return '' }
    if ($region -like 'hl:*') {   # how many orange (highlight) points a part of the picture has: 'hl:x,y,w,h' (a row or tile that is selected is orange)
        $x, $y, $w, $h = $region.Substring(3) -split ',' | ForEach-Object { [int]$_ }
        $bmp = New-Object Drawing.Bitmap ($w * 2), ($h * 2)
        $g = [Drawing.Graphics]::FromImage($bmp)
        $g.CopyFromScreen($r.L + 2 * $x, $r.T + 2 * $y, 0, 0, $bmp.Size)
        $n = 0
        for ($yy = 0; $yy -lt $bmp.Height; $yy += 4) { for ($xx = 0; $xx -lt $bmp.Width; $xx += 4) { $px = $bmp.GetPixel($xx, $yy); if ($px.R -gt 150 -and $px.R - $px.B -gt 60 -and $px.G -gt 70) { $n++ } } }
        $g.Dispose(); $bmp.Dispose()
        return "L=$n"
    }
    if ($region -like 'bar:*') {   # a slider's fill: its length in picture pixels (the row's highlight does not change it): 'bar:x0,y,x1' in the screenshot's coordinates
        $x0, $y, $x1 = $region.Substring(4) -split ',' | ForEach-Object { [int]$_ }
        $bmp = New-Object Drawing.Bitmap (($x1 - $x0) * 2), 3
        $g = [Drawing.Graphics]::FromImage($bmp)
        $len = [int]::MaxValue
        foreach ($sample in 1..5) {   # (the focused row's highlight pulses, and at its brightest the empty end of the track counts as fill: the shortest of a few looks)
            $g.CopyFromScreen($r.L + 2 * $x0, $r.T + 2 * $y, 0, 0, $bmp.Size)
            $n = 0
            for ($xx = 0; $xx -lt $bmp.Width; $xx++) { $px = $bmp.GetPixel($xx, 1); if (($px.R + $px.G + $px.B) / 3 -gt 70) { $n = $xx + 1 } elseif ($xx -gt 12) { break } }   # (the fill runs on from the left end; the track's frame at the far end is not it)
            $len = [math]::Min($len, $n)
            Start-Sleep -Milliseconds 130
        }
        $g.Dispose(); $bmp.Dispose()
        return "L=$len"
    }
    $txt = $region -like 'txt:*'   # 'txt:x,y,w,h': only the light letters count (a row's orange highlight, which fades and pulses, does not)
    if ($txt) { $region = $region.Substring(4) }
    $x, $y, $w, $h = $region -split ',' | ForEach-Object { [int]$_ }
    $bmp = New-Object Drawing.Bitmap ($w * 2), ($h * 2)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($r.L + 2 * $x, $r.T + 2 * $y, 0, 0, $bmp.Size)
    $sb = New-Object Text.StringBuilder
    $step = if ($txt) { 3 } else { 6 }
    for ($yy = 0; $yy -lt $bmp.Height; $yy += $step) {
        for ($xx = 0; $xx -lt $bmp.Width; $xx += $step) {
            $px = $bmp.GetPixel($xx, $yy)
            if ($txt) { [void]$sb.Append($(if ([math]::Min($px.R, [math]::Min($px.G, $px.B)) -gt 150) { '1;' } else { '0;' })) }
            else { [void]$sb.Append(('{0:X2}{1:X2}{2:X2};' -f ($px.R -shr 4), ($px.G -shr 4), ($px.B -shr 4))) }
        }
    }
    $g.Dispose(); $bmp.Dispose()
    return $sb.ToString()
}
# How many sampled points of two fingerprints differ (noise is a few points; a changed text or bar is dozens).
function Region-Diff([string]$a, [string]$b) {
    if ($a -like 'L=*' -and $b -like 'L=*') { return [math]::Abs([int]$a.Substring(2) - [int]$b.Substring(2)) }
    $x = $a -split ';'; $y = $b -split ';'
    $n = 0
    for ($i = 0; $i -lt [math]::Min($x.Count, $y.Count); $i++) { if ($x[$i] -ne $y[$i]) { $n++ } }
    return $n
}
function Last-State { $s = State-Lines; if ($s.Count) { return $s[-1] } else { return '' } }

# The boot keys select the rows under the pointer if it rests over the game window (a hover moves the selection), so the pointer is
# put out of the way first (a corner of the game's own screen; other screens are never used).
Add-Type -MemberDefinition '[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);' -Name SuiteMs -Namespace NSuite -ErrorAction SilentlyContinue
Add-Type -AssemblyName System.Windows.Forms
Add-Type -MemberDefinition '[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);' -Name SuiteFg -Namespace NSuite -ErrorAction SilentlyContinue
function Where-Now {
    $procId = 0; [void][NSuite.SuiteFg]::GetWindowThreadProcessId([NSuite.SuiteFg]::GetForegroundWindow(), [ref]$procId)
    $at = [Windows.Forms.Cursor]::Position
    return "$(Get-Date -Format 'HH:mm:ss.fff') pointer $($at.X),$($at.Y); front window: $((Get-Process -Id $procId -ErrorAction SilentlyContinue).ProcessName)"
}
function Park-Pointer {
    # (never on another screen: the person may be working there) the left edge of the main screen, which is the game's own
    # window and outside the 16:9 menu area
    $p = [Windows.Forms.Screen]::PrimaryScreen.Bounds
    [NSuite.SuiteMs]::SetCursorPos($p.Left + 40, $p.Top + [int]($p.Height / 2)) | Out-Null   # (the left edge, in the pillarbox; NOT a corner: the bottom right one is the taskbar's Show Desktop button)
}
function Boot {
    Pad2-Off
    $saved = [Windows.Forms.Cursor]::Position   # (put back when the boot is over)
    Park-Pointer
    Nav-PadDisconnect   # (the game's boot plugs in its own pad in another process; it must be the first, player 1)
    # (the boot to the mission menu now and then stops on the LOAD GAME screen: it is checked by the menu's own buttons, and tried again)
    foreach ($try in 1..3) {
        Nav-Stop
        Nav-PadDisconnect
        Start-Sleep -Milliseconds 500
        $r = & powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\menu_test.ps1" -Tag suite -KeepRunning -GameArgs ($gameArgs -replace ' ', ',') 2>&1 | Out-String
        Start-Sleep -Milliseconds 800
        if (-not (Nav-Game)) { continue }
        $end = (Get-Date).AddSeconds(25)
        while ((Get-Date) -lt $end -and (Last-Buttons) -notmatch '(^|\s)BC2@') { Start-Sleep -Milliseconds 500 }
        # (this script's pad is plugged in now, not at its first press: the game takes a moment to notice a new pad, and that press was lost)
        if ((Last-Buttons) -match '(^|\s)BC2@') { Nav-PadConnect; Start-Sleep -Seconds 5; [NSuite.SuiteMs]::SetCursorPos($saved.X, $saved.Y) | Out-Null; return $true }   # (the mission menu takes no input for a few seconds after it appears)
        Say "    (the boot did not reach the mission menu: $(Last-Buttons); trying again)"
    }
    return $false
}

# Does the log text since line $from satisfy the case? Returns a list of problems (empty = pass).
function Check-Case($c, [int]$from, [string]$stateBefore) {
    $problems = @()
    $lines = @(ReadLog)
    $since = if ($from -lt $lines.Count) { $lines[$from..($lines.Count - 1)] } else { @() }
    $text = ($since -join "`n")
    foreach ($p in @($c.Log)) { if ($p -and $text -notmatch [regex]::Escape($p)) { $problems += "log lacks: $p" } }
    foreach ($p in @($c.LogRx)) { if ($p -and $text -notmatch $p) { $problems += "log lacks (rx): $p" } }
    foreach ($p in @($c.NoLog)) { if ($p -and $text -match [regex]::Escape($p)) { $problems += "log has: $p" } }
    foreach ($p in @('click at \(\d+,\d+\) hit nothing')) { if ($c.AllowMiss -ne $true -and $text -match $p) { $problems += "a click hit nothing" } }
    if ($text -match 'Unhandled|access violation|CRASH|crash') { $problems += 'the log mentions a crash' }
    if ($c.State) {
        $st = Last-State
        foreach ($k in $c.State.Keys) {
            if ($st -notmatch ("\b" + [regex]::Escape($k) + "=" + [regex]::Escape([string]$c.State[$k]) + "(\s|$)")) { $problems += "state: wanted $k=$($c.State[$k]), have: $($st -replace '^.*state: ','')" }
        }
    }
    if ($c.HoverIds -ne $null) {
        if (-not @($c.HoverIds).Count) { $problems += 'the game listed no buttons to hover' }
        $first = $true
        foreach ($id in @($c.HoverIds)) {
            # (a button that already had the focus when the sweep began logs no change)
            if ($first) { $first = $false; if ($text -notmatch ("mouse menu: focus " + $id + " at")) { continue } }
            if ($text -notmatch ("mouse menu: focus " + $id + " at")) { $problems += "hovering button $id did not focus it" }
        }
    }
    if ($c.Buttons -or $c.ButtonsNot) {
        $bl = Last-Buttons
        foreach ($id in @($c.Buttons)) { if ($id -and $bl -notmatch ("(^|\s)" + [regex]::Escape($id) + "@")) { $problems += "button $id is not on the screen: $bl" } }
        foreach ($id in @($c.ButtonsNot)) { if ($id -and $bl -match ("(^|\s)" + [regex]::Escape($id) + "@")) { $problems += "button $id is on the screen: $bl" } }
    }
    if ($c.TopOpen -ne $null) {   # is a dialog on top (a menu or question open)? the buttons line is not enough: it stays after a menu closes
        $open = (Last-State) -match 'top=(?!0{8})\w+ top_vtable=(?!8202E9F8)82'
        if ([bool]$c.TopOpen -ne [bool]$open) { $problems += "a dialog on top: wanted $($c.TopOpen), state: $((Last-State) -replace '^.*state: ','')" }
    }
    if ($c.NoStateChange -and (Last-State) -ne $stateBefore) { $problems += 'the state changed' }
    return $problems
}

$script:marks = @{}
$savedLogs = @{}
$knownList = New-Object System.Collections.Generic.List[string]
$results = New-Object System.Collections.Generic.List[object]
$summary = New-Object System.Collections.Generic.List[string]
function Say([string]$s) { Write-Host $s; $summary.Add($s) }

if (-not $NoBoot) { if (-not (Boot)) { Say 'the game did not start'; exit 99 } }
if (-not (Nav-Game)) { Say 'no game running'; exit 99 }
$hub = Last-State
Say ("hub state: " + ($hub -replace '^.*state: ', ''))
$t0 = Get-Date
Remove-Item "$root\work\suite_failures.txt" -ErrorAction SilentlyContinue

$flaky = New-Object System.Collections.Generic.List[string]
$gi = 0; $retry = $false
while ($gi -lt @($groups).Count) {
    $g = @($groups)[$gi]
    $startCount = $results.Count
    Say "[$($g.Name)]$(if ($retry) { '  (second try)' })"
    $script:backYes = [bool]$g.BackYes
    $ready = $true
    if ($g.Enter) {
        $from = LogCount
        Run-Steps $g.Enter
        if ($g.EnterState) {
            $st = Last-State
            foreach ($k in $g.EnterState.Keys) { if ($st -notmatch ("\b$k=" + [regex]::Escape([string]$g.EnterState[$k]) + "(\s|$)")) { $ready = $false } }
        }
        if (-not $ready) { Say "    FAIL  (could not enter the screen)  state: $((Last-State) -replace '^.*state: ','')"; Nav-Shot "suite_enter_$($g.Name -replace '\W','_')" | Out-Null; $results.Add([pscustomobject]@{ G = $g.Name; C = '(enter)'; Ok = $false }) }
    }
    if ($ready) {
        foreach ($c in $g.Cases) {
            $from = LogCount
            $before = Last-State
            if ($c.HoverAll) {
                # Hover the middle of every visible button of the dialog the mouse works on (the game lists them in its "buttons:" line)
                # and check that each one takes the focus.
                if ($c.Open) { Run-Steps $c.Open; Start-Sleep -Seconds 2 }   # (steps that bring up the screen to sweep)
                $bl = Last-Buttons
                $ids = @(); $st = @()
                foreach ($m in [regex]::Matches($bl, '([0-9A-F]+)@(\d+),(\d+),(\d+),(\d+)')) {
                    $ids += $m.Groups[1].Value
                    $st += ('hover {0},{1} 350' -f [int](([int]$m.Groups[2].Value + [int]$m.Groups[4].Value) / 2), [int](([int]$m.Groups[3].Value + [int]$m.Groups[5].Value) / 2))
                }
                $c.Steps = ($st -join '; ')
                $c.HoverIds = $ids
                if (-not $ids.Count) { $c.Steps = 'wait 10' }
            }
            $regBefore = $null
            $regionSpec = if ($c.Changes) { $c.Changes } elseif ($c.Same) { $c.Same } else { $null }
            if ($regionSpec) { $regBefore = Region-Hash $regionSpec; if ($c.Mark) { $script:marks[$c.Mark] = $regBefore } }
            Run-Steps $c.Steps
            Start-Sleep -Milliseconds $(if ($c.Settle) { $c.Settle } else { 300 })
            # (the game's log reaches the file a moment late, so a check that fails is repeated for a few seconds before it counts)
            $problems = Check-Case $c $from $before
            $tc = Get-Date; $until = $tc.AddSeconds(25)
            while ($problems.Count -gt 0 -and (Get-Date) -lt $until -and -not ($problems | Where-Object { $_ -match 'log has|crash|hit nothing|state changed' })) { Start-Sleep -Milliseconds 300; $problems = Check-Case $c $from $before }
            $late = ((Get-Date) - $tc).TotalSeconds
            $diffNote = ''
            if ($regionSpec) {
                $regAfter = Region-Hash $regionSpec
                $diff = Region-Diff $regBefore $regAfter
                $diffNote = if ($regBefore -like 'L=*') { "  [bar $regBefore -> $regAfter]" } else { "  [picture: $diff]" }
                if ($c.Changes -and $diff -lt $(if ($c.MinDiff) { [int]$c.MinDiff } else { 6 })) { $problems += "the picture part $regionSpec did not change ($diff points differ)" }
                if ($c.Same -and $diff -ge 6) { $problems += "the picture part $regionSpec changed ($diff points differ)" }
                if ($c.Back) { $d2 = Region-Diff $script:marks[$c.Back] $regAfter; if ($d2 -ge 6) { $problems += "the picture part $regionSpec is not back to how it was ($d2 points differ)" } }
                if ($c.NotBack) { $d3 = Region-Diff $script:marks[$c.NotBack] $regAfter; if ($d3 -lt 6) { $problems += "the picture part $regionSpec is still how it was ($d3 points differ)" } }
            }
            if ($c.Shot) { Nav-Shot "suite_$($c.Shot)" | Out-Null }
            if ($c.BackTo) { if (-not (Back-To $c.BackTo)) { $problems += "B did not get back to button $($c.BackTo): $(Last-Buttons)" } }
            $ok = $problems.Count -eq 0
            $known = $false
            if (-not $ok -and $c.Known) { $known = $true; $knownList.Add("$($g.Name) / $($c.Name): $($c.Known)") }   # (a bug that is written down: shown, not counted as a failure)
            if (-not $ok -and -not $known) { $lines = @(ReadLog); $win = $lines[([math]::Max(0, $from - 6))..($lines.Count - 1)]; Add-Content -Path "$root\work\suite_failures.txt" -Value (@("=== $($g.Name) / $($c.Name)  (window starts at line $from of $($lines.Count))", (Where-Now), ($problems -join "; ")) + ($win | ForEach-Object { ($_ -replace '^\[(\d+-\d+-\d+) ([^\]]*)\] \[\w+\] \[\w+\] \[t\d+\] ', '$2 ').TrimEnd() } | Where-Object { $_ })) -Encoding utf8; Nav-Shot ("suite_" + ($g.Name + '_' + $c.Name -replace '\W', '_')) | Out-Null
                # (the whole game log at a group's first failure: the cause is often well before the case, and the next boot deletes it)
                $keep = "$root\work\fail_$($g.Name -replace '\W', '_').log"
                if (-not $savedLogs[$keep]) { $savedLogs[$keep] = $true; Copy-Item $log $keep -Force -ErrorAction SilentlyContinue } }
            Say ("    {0}  {1}{4}{3}{2}" -f $(if ($ok) { 'ok  ' } elseif ($known) { 'KNOWN' } else { 'FAIL' }), $c.Name, $(if ($ok) { '' } else { "`n          " + ($problems -join "`n          ") }), $(if ($late -gt 1.5) { ('   (the game took {0:N1} s to answer)' -f $late) } else { '' }), $diffNote)
            if ($c.Show) { Say ("          buttons: " + (Last-Buttons)) }
            $results.Add([pscustomobject]@{ G = $g.Name; C = $c.Name; Ok = ($ok -or $known) })
        }
    }
    Pad2-Off
    if ($g.Leave) { Run-Steps $g.Leave }
    if ($g.LeaveTo) { if (-not (Back-To $g.LeaveTo 9)) { Say "    (could not get back to $($g.LeaveTo))" } }
    # back at the hub? If not, start the game over so one broken group does not take the rest with it.
    Start-Sleep -Milliseconds 400
    if ($g.Leave -or $g.LeaveTo -or $g.Enter) {
        if ((Last-Buttons) -notmatch '(^|\s)BC2@' -and $gi -lt @($groups).Count - 1) {   # (nothing to restart for after the last group)
            Say "    (did not come back to the mission menu: $(Last-Buttons); starting the game over)"
            if (-not $NoBoot) { if (-not (Boot)) { Say 'the game did not restart'; break } }
        }
    }
    # A group that failed is run once more from a fresh hub: the game's menus have timing the suite cannot always wait out (a pause menu not ready,
    # a message still closing), and one slow case leaves the screen in a state that fails the rest. Both tries are in the log; only the second counts,
    # and a group that passes on it is listed as flaky at the end, so it is not forgotten.
    $gf = @($results | Select-Object -Skip $startCount | Where-Object { -not $_.Ok }).Count
    if ($gf -gt 0 -and -not $retry -and -not $NoBoot -and -not $NoRetry) {
        $results.RemoveRange($startCount, $results.Count - $startCount)
        Say "    ($gf failed: running the group once more)"
        $retry = $true
        if (-not (Boot)) { Say 'the game did not restart'; break }   # (a fresh game for the second try: what the first one left in the AC or the menus cannot fail it)
        continue
    }
    if ($retry -and $gf -eq 0) { $flaky.Add($g.Name) }
    $retry = $false
    $gi++
}

$fail = @($results | Where-Object { -not $_.Ok }).Count
if ($flaky.Count) { Say "`n$($flaky.Count) groups failed the first time and passed the second (flaky: timing in the menus or the suite):"; foreach ($f in $flaky) { Say "    $f" } }
if ($knownList.Count) { Say "`n$($knownList.Count) known bugs (written down in the cases, not counted as failures):"; foreach ($k in $knownList) { Say "    $k" } }
Say ("`n{0} cases, {1} passed, {2} failed ({3:N0} s)" -f $results.Count, ($results.Count - $fail), $fail, ((Get-Date) - $t0).TotalSeconds)
$summary | Set-Content -Path $out -Encoding utf8
if (-not $KeepRunning -and -not $NoBoot) { Nav-Stop }
exit $fail
