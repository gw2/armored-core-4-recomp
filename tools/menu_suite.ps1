# The menu test suite: boots the game once to the mission menu (the hub) and runs every case in tests\menu_cases.ps1, each group
# entering a screen, trying its options (mouse and pad), checking what the game logged, and leaving again. Run it between builds;
# a FAIL names the group and the case, so the change that broke it can be bisected.
#
#   powershell -File tools\menu_suite.ps1                 run everything
#   powershell -File tools\menu_suite.ps1 -Only weapon    only the groups / cases whose name matches the text (a regular expression)
#   powershell -File tools\menu_suite.ps1 -Split          only the split-screen group (needs the second virtual pad it makes itself)
#   powershell -File tools\menu_suite.ps1 -NoBoot         use a game that is already at the mission menu (NAV_PID / NAV_LOG as seq.ps1)
#   powershell -File tools\menu_suite.ps1 -List           print the cases and stop
#   powershell -File tools\menu_suite.ps1 -WithMouse      also the mouse tests (left out by default). They use the copy's own mouse
#                                                         (--ac4_test_input, tools\nav.ps1 Nav-Input): the person's pointer is never moved
#   powershell -File tools\menu_suite.ps1 -WithKeyboard   also the keyboard groups (Input = 'Keyboard' in the cases; left out by default). They use
#                                                         the copy's own keyboard (--ac4_test_input too): no real key is pressed
#   powershell -File tools\menu_suite.ps1 -CasesFile <f> the groups of another cases file (tests\menu_read.ps1: the reading pass that measures rows and pages)
#   powershell -File tools\menu_suite.ps1 -Copies 2       two copies of the game at once, side by side, each with virtual pads of its own and a
#                                                         folder of its own (%USERPROFILE%\ac4_test_w1 / _w2): one queue of the groups, each copy
#                                                         takes the next group whenever it is free, until none is left; the results put
#                                                         together in work\menu_suite.txt (each copy's in _w1 / _w2)
#   powershell -File tools\menu_suite.ps1 -Short          only the short suite: the cases marked Short (tools\menu_scope.ps1 says which, and
#                                                         when tools\run_tests.ps1 plays it); without -Short, every case
#
# What a case can check (tests\menu_cases.ps1 explains the fields): log lines that must / must not appear after its steps,
# and the game's state line ("[ac4] state: ... garage_page=N garage_focus=ID", written with --ac4_log_state=true).
# Results go to work\menu_suite.txt, screenshots of failures to work\suite_<case>.png. The exit code is the number of failures.
# The game's own FPS and animation make pixel checks fragile, so the suite reads the game's state and log, not the picture; a case
# may take a screenshot ("Shot") for a person to look at afterwards.
param([string]$Only = '', [switch]$NoBoot, [switch]$List, [switch]$KeepRunning, [switch]$NoRetry, [switch]$Split, [switch]$WithMouse, [switch]$WithKeyboard, [switch]$Short, [string]$CasesFile = '',
      [ValidateRange(1, 2)][int]$Copies = 1, [int]$Worker = 0, [int]$Workers = 1)

$root = Split-Path $PSScriptRoot -Parent
. "$PSScriptRoot\nav.ps1"
# The game's own settings (Saved Games\Armored Core 4\ac4.toml) are the player's: the log and the window are set here instead, so the suite
# neither depends on them nor changes them (a log_file there that names another folder made the suite wait for a log that never came).
if (-not $env:NAV_LOG) { $env:NAV_LOG = "$env:USERPROFILE\ac4_suite_run.log" }
$SeqLibrary = $true
. "$PSScriptRoot\seq.ps1"   # (the mouse steps run in this process: Seq-Run. Before $gameArgs, which seq.ps1's own parameters would overwrite.)
$log = $env:NAV_LOG
$out = if ($Worker) { "$root\work\menu_suite_w$Worker.txt" } else { "$root\work\menu_suite.txt" }
$gameArgs = "--ac4_log_mouse_menu=true --ac4_log_state=true --log_file=$($log -replace '\\', '/') --fullscreen=false --ac4_skip_intro=true --ac4_online_server=acmp.duckdns.org --ac4_online_dir=$($script:TestDir -replace '\\', '/')"   # (skip intro: straight to PRESS START, no logos or opening movie; the server LEADERBOARDS asks, and the copy's own folder for its online files: the player's were read before)


function ReadLog { return Nav-ReadLog $log }
function Reset-Log { Nav-ResetLog }
function LogCount { return @(ReadLog).Count }

# The cases.
$groups = & $(if ($CasesFile) { $CasesFile } else { "$root\tests\menu_cases.ps1" })
if ($Split) { $Only = '^SPLIT-SCREEN \(' }   # (the split-screen group alone)
if (-not $WithKeyboard) { $groups = @($groups | Where-Object { $_.Input -ne 'Keyboard' }) }   # (the keyboard groups: only when asked for)
if ($Only) { $groups = @($groups | ForEach-Object { $g = $_; if ($g.Name -match $Only) { $g } else { $c = @($g.Cases | Where-Object { $_.Name -match $Only }); if ($c) { $h = $g.Clone(); $h.Cases = $c; $h } } }) }
if ($Short) { . "$PSScriptRoot\menu_scope.ps1"; $groups = @(Select-ShortGroups $groups) }
# (SPLIT-SCREEN last: with two copies it is run only once the other copy has given its pad back, see Pad2-Start. The same order in both
# copies, since the queue goes by a group's place in the list)
$groups = @(@($groups | Where-Object { $_.Name -notmatch '^SPLIT-SCREEN' }) + @($groups | Where-Object { $_.Name -match '^SPLIT-SCREEN' }))
if ($List) { foreach ($g in $groups) { "[$($g.Name)]"; foreach ($c in $g.Cases) { "    $($c.Name)" } }; return }

# --- two copies: two workers, each its own copy, pads, folder, log and place on the screen; one queue of the groups ---
# (the queue: work\menu_queue holds a file for each group a worker has taken; a worker takes the next group nobody has, by
# creating its file, which only one can do. A group is the unit: its cases start from where the case before left the screen)
if ($Copies -eq 2 -and -not $Worker) {
    $pass = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Workers', '2')
    if ($Only) { $pass += '-Only', "`"$Only`"" }; if ($Short) { $pass += '-Short' }; if ($KeepRunning) { $pass += '-KeepRunning' }; if ($WithMouse) { $pass += '-WithMouse' }; if ($WithKeyboard) { $pass += '-WithKeyboard' }
    if ($NoRetry) { $pass += '-NoRetry' }; if ($CasesFile) { $pass += '-CasesFile', "`"$CasesFile`"" }
    Remove-Item "$root\work\menu_queue" -Recurse -Force -ErrorAction SilentlyContinue; New-Item -ItemType Directory -Force "$root\work\menu_queue" | Out-Null
    $w = @(); $seen = @{}
    foreach ($n in 1, 2) {
        $env:NAV_COPY = "w$n"; $env:NAV_PADS_DIR = "$root\work\pads_w$n"; $env:NAV_LOG = "$env:USERPROFILE\ac4_suite_run_w$n.log"
        $env:NAV_PLACE_LEFT = $(if ($n -eq 1) { '1' } else { '' })   # (copy 1 in the test layout's left place, copy 2 in the one-copy place: tools\nav.ps1)
        Remove-Item "$root\work\menu_suite_w$n.out", "$root\work\menu_suite_w$n.txt" -ErrorAction SilentlyContinue
        $w += Start-Process powershell -PassThru -WindowStyle Hidden -RedirectStandardOutput "$root\work\menu_suite_w$n.out" -RedirectStandardError "$root\work\menu_suite_w$n.err" -ArgumentList ($pass + '-Worker', "$n")
        $seen[$n] = 0
    }
    foreach ($v in 'NAV_COPY', 'NAV_PADS_DIR', 'NAV_LOG', 'NAV_PLACE_LEFT') { Remove-Item "Env:$v" -ErrorAction SilentlyContinue }
    $w | ForEach-Object { $null = $_.Handle }
    # (the workers' lines as they come, each marked with its copy: tools\run_tests.ps1's status window counts the cases from them)
    $echo = { foreach ($n in 1, 2) { $l = @(Get-Content "$root\work\menu_suite_w$n.out" -ErrorAction SilentlyContinue); for ($i = $seen[$n]; $i -lt $l.Count; $i++) { "$($l[$i])  (copy $n)" }; $seen[$n] = $l.Count } }
    while (@($w | Where-Object { -not $_.HasExited }).Count) { & $echo; Start-Sleep -Seconds 1 }
    & $echo
    $fails = 0; $merged = @()
    foreach ($n in 1, 2) {
        $code = $w[$n - 1].ExitCode
        $merged += "--- copy $n (ac4_test_w$n), exit code $code ---"
        $merged += @(Get-Content "$root\work\menu_suite_w$n.txt" -ErrorAction SilentlyContinue)
        $e = @(Get-Content "$root\work\menu_suite_w$n.err" -ErrorAction SilentlyContinue | Where-Object { $_.Trim() })
        if ($e.Count) { $merged += "copy $n errors: $($e[0])" }
        $fails += [math]::Max(0, [int]$code)
    }
    $launches = 0; foreach ($l in $merged) { if ($l -match 'game launches in this run: (\d+)') { $launches += [int]$Matches[1] } }
    $merged += '', "two copies: $fails failed in all", "game launches in this run: $launches"
    $merged | Set-Content -Path $out -Encoding utf8
    "two copies: $fails failed in all"
    "game launches in this run: $launches"
    exit $fails
}
# (a worker takes group n of the queue: $true if it is the one that got it)
function Take-Group([int]$n) {
    try { $fs = [IO.File]::Open("$root\work\menu_queue\$n", [IO.FileMode]::CreateNew, [IO.FileAccess]::Write); $fs.Close(); return $true } catch { return $false }
}

# The virtual pads (tools\pads.ps1): pad 1 is the game's player 1, pad 2 its player 2 (SPLIT-SCREEN). The game is started tied to them
# (--ac4_test_pad, --ac4_test_pad2), so it listens to no other controller: nothing else on the PC (another test's pads, a real pad) can press
# its buttons, and these press nothing anywhere else.
# Each copy holds one pad (player 1's) for the whole run: the copies' pads and other tests' must fit in Windows' four controller slots.
# Player 2's pad is taken only for the SPLIT-SCREEN group, which needs it (Pad2-Start, and the game started again tied to it), and given
# back as soon as that group is done (Pad2-Stop). (Until 2026-12-18 copy 1 held both for its whole run: a slot another test needed.)
# With the queue, SPLIT-SCREEN is only ever taken by copy 1.
if (-not $List) {
    $script:Slots = @(Nav-PadsStart 1); $env:NAV_PAD = '1'
    # (a two-copy run holds at most two pads in all: each copy says so while it holds its own, in the queue's folder)
    if ($Worker) { Set-Content "$root\work\menu_queue\pad_w$Worker" "$($script:Slots[0])" }
}
$script:padArgs1 = "--ac4_test_pad=$($script:Slots[0])"
$script:gameArgsPads = $script:padArgs1
$script:pad2Dir = "$($script:PadsDir)_p2"; $script:pad2Slot = -1
function Pad2-Off { }
function In-Pad2Dir([scriptblock]$do) { $keep = $script:PadsDir; $script:PadsDir = $script:pad2Dir; try { & $do } finally { $script:PadsDir = $keep } }
function Pad2-Start {
    if ($script:pad2Slot -ge 0) { return $true }
    # (a two-copy run holds at most two pads in all: player 2's is taken only once the other copy has given its own back, its run done)
    if ($Worker) {
        $others = { @(Get-ChildItem "$root\work\menu_queue" -Filter 'pad_w*' -ErrorAction SilentlyContinue | Where-Object Name -ne "pad_w$Worker") }
        if ((& $others).Count) { Say '    (waiting for the other copy to finish and give its pad back: two pads at most in all)' }
        $end = (Get-Date).AddMinutes(90)
        while ((& $others).Count -and (Get-Date) -lt $end) { Start-Sleep -Seconds 2 }
        if ((& $others).Count) { return $false }
    }
    $s = @(In-Pad2Dir { Nav-PadsStart 1 })
    $script:pad2Slot = $s[0]
    $script:gameArgsPads = "$script:padArgs1 --ac4_test_pad2=$($script:pad2Slot)"
    return (Boot)
}
function Pad2-Stop([switch]$NoBoot) {
    if ($script:pad2Slot -lt 0) { return $true }
    In-Pad2Dir { Nav-PadsStop }
    $script:pad2Slot = -1
    $script:gameArgsPads = $script:padArgs1
    if ($NoBoot) { return $true }
    return (Boot)
}
function Pad2-Keys([string]$keys) {
    In-Pad2Dir { $env:NAV_PAD = '1'; Nav-Keys $keys | Out-Null }
}

$script:skipped = 0; $script:plannedRestarts = 0
function Steps-UseMouse([string]$steps) { return [bool]($steps -and ($steps -split ';' | Where-Object { $_.Trim() -match '^(go|hover|right|middle|x1|x2|wheel|lit)\b' })) }
function Steps-OnlyHover([string]$steps) { return [bool]($steps) -and -not ($steps -split ';' | Where-Object { $_.Trim() -and $_.Trim() -notmatch '^(hover|wait)\b' }) }

# "press x,y [settle]" ("focus x,y [settle]": the same without A): the button there (menu space, from the game's "buttons:" line), pressed with the controller as a player would: the
# D-pad moves the focus towards it, one step at a time, until the game says it has the focus, and A presses it. For every case that only
# needs to get somewhere or answer a question: the mouse is used only where the mouse itself is tested.
$script:pressProblems = @()
# The overlay's last state line (the ONLINE forms and the on-screen keys, ac4_keyboard.cpp: "overlay: ...").
function Last-Overlay { $m = @(ReadLog | Where-Object { $_ -match '\[ac4\] overlay: ' }) | Select-Object -Last 1; if ($m) { return ($m -replace '^.*\[ac4\] overlay: ', '').TrimEnd() }; return '' }
# Which of the buttons has the focus: the game's state line says so for a dialog; the mission menu's own buttons are no top dialog,
# so there it is the "state: menu focus <id>" line the game writes for the dialog it shows (never the screen's pixels: the tests
# must not depend on what is on the screen, a window over the game's included).
function Pad-Focus($btns) {
    # (an id that is not one of $btns, a row with no rectangle of its own such as VIBRATION's, is still returned: the caller goes on
    # the same way past it)
    $f = if ((Last-State) -match '\bfocus=([0-9A-F]+)\s*$') { [Convert]::ToInt32($Matches[1], 16) } else { -1 }
    if ($btns.ContainsKey($f)) { return $f }
    $m = @(ReadLog | Where-Object { $_ -match '\[ac4\] state: menu focus ([0-9A-F]+)' }) | Select-Object -Last 1
    if ($m -and $m -match 'state: menu focus ([0-9A-F]+)') { $g = [Convert]::ToInt32($Matches[1], 16); if ($btns.ContainsKey($g) -or $f -le 0) { return $g } }
    return $f
}
# The mission menu's pane that has the input, from the last state line: 'list', 'buttons', or '' (not the mission menu, or not said)
function Mission-Pane { $s = Last-State; if ($s -match '\bpane=(list|buttons)\b') { return $Matches[1] }; return '' }
function Pad-Press([double]$x, [double]$y, [int]$settle, [switch]$FocusOnly) {
    $btns = @{}
    foreach ($m in [regex]::Matches((Last-Buttons), '([0-9A-F]+)@(\d+),(\d+),(\d+),(\d+)')) {
        $btns[[Convert]::ToInt32($m.Groups[1].Value, 16)] = @([int]$m.Groups[2].Value, [int]$m.Groups[3].Value, [int]$m.Groups[4].Value, [int]$m.Groups[5].Value)
    }
    $target = $null
    foreach ($k in $btns.Keys) { $b = $btns[$k]; if ($x -ge $b[0] -and $x -le $b[2] -and $y -ge $b[1] -and $y -le $b[3]) { $target = $k } }
    # (a question's buttons are listed in the question's own coordinates, not the menu's: there they are told apart by their order, left to right,
    # as they are on the screen: of two, left of the middle is the first; of three, the middle third is the second)
    if ($null -eq $target -and (Last-Buttons) -match '^dialog_vtable=82047908 ' -and $btns.Count -ge 1 -and $btns.Count -le 3) {
        $order = @($btns.Keys | Sort-Object { $btns[$_][0] })
        $i = switch ($order.Count) { 1 { 0 } 2 { if ($x -lt 640) { 0 } else { 1 } } 3 { if ($x -lt 540) { 0 } elseif ($x -lt 740) { 1 } else { 2 } } }
        $target = $order[$i]
    }
    if ($null -eq $target) { $script:pressProblems += "press $x,$y`: no button there ($(Last-Buttons))"; return }
    $tb = $btns[$target]; $tx = ($tb[0] + $tb[2]) / 2; $ty = ($tb[1] + $tb[3]) / 2
    # (the mission menu: while its mission list has the input (the state line's pane=list) the buttons' focus= still names the button
    # the list was entered from, so a button is never pressed from there: Right first takes the input back to the buttons)
    for ($i = 0; $i -lt 3 -and (Mission-Pane) -eq 'list'; $i++) {
        $n = LogCount; Nav-Keys 'd' | Out-Null
        $e = (Get-Date).AddMilliseconds(1500); while ((Get-Date) -lt $e -and (Mission-Pane) -eq 'list') { Start-Sleep -Milliseconds 50 }
    }
    if ((Mission-Pane) -eq 'list') { $script:pressProblems += "press $x,$y`: the mission list kept the input (pane=list)"; return }
    # (PAINT's EDIT COLOR: while the rows of its panel have the input (pane=rows) focus= still names the mode tab; B takes the input
    # back to the tabs, as a player on the pad does)
    for ($i = 0; $i -lt 3 -and (Last-State) -match '\bpane=rows\b'; $i++) {
        Nav-Keys 'backspace' | Out-Null
        $e = (Get-Date).AddMilliseconds(1500); while ((Get-Date) -lt $e -and (Last-State) -match '\bpane=rows\b') { Start-Sleep -Milliseconds 50 }
    }
    if ((Last-State) -match '\bpane=rows\b') { $script:pressProblems += "press $x,$y`: the colour rows kept the input (pane=rows)"; return }
    # (CONTROLLER CONFIGURATION: while its list of bindings has the input (pane=bindings, a hover on a row does that) focus= still names
    # OK or DEFAULT, and Left / Right would change the row's button; Down past the last row gives the input back to OK and DEFAULT)
    for ($i = 0; $i -lt 20 -and (Last-State) -match '\bpane=bindings\b'; $i++) {
        $n = LogCount; Nav-Keys 's' | Out-Null
        $e = (Get-Date).AddMilliseconds(800); while ((Get-Date) -lt $e -and (Last-State) -match '\bpane=bindings\b') { Start-Sleep -Milliseconds 30 }
    }
    if ((Last-State) -match '\bpane=bindings\b') { $script:pressProblems += "press $x,$y`: the list of bindings kept the input (pane=bindings)"; return }
    $script:padStill = 0; $lastKey = ''
    for ($i = 0; $i -lt 24; $i++) {
        $f = Pad-Focus $btns
        if ($f -eq -1) { Start-Sleep -Milliseconds 300; $f = Pad-Focus $btns }   # (a highlight still fading in: look again before guessing)
        if ($f -eq $target) { break }
        $key = if ($tx -gt 640) { 'd' } else { 'a' }   # (the focus on none of them, as on the mission list: towards the target's side)
        if ($f -gt 0 -and -not $btns.ContainsKey($f) -and $lastKey -in @('w', 's')) { $key = $lastKey }   # (a row with no rectangle: on past it)
        if ($btns.ContainsKey($f)) {
            $fb = $btns[$f]; $dx = $tx - ($fb[0] + $fb[2]) / 2; $dy = $ty - ($fb[1] + $fb[3]) / 2
            # (up or down first whenever the target is on another row: left and right on a settings row change its value)
            $key = if ([math]::Abs($dy) -ge 20 -or [math]::Abs($dy) -ge [math]::Abs($dx)) { if ($dy -gt 0) { 's' } else { 'w' } } else { if ($dx -gt 0) { 'd' } else { 'a' } }
            # (on the mission menu the highlight can be on the mission list while the menu still names the button it left: two presses
            # that moved nothing mean that, and the way out of the list is towards the target's side)
            if ($script:padStill -ge 2) { $key = if ($tx -gt 640) { 'd' } else { 'a' }; $script:padStill = 0 }
        }
        $lastKey = $key
        $n = LogCount
        Nav-Keys $key | Out-Null
        $e = (Get-Date).AddMilliseconds(800)
        while ((Get-Date) -lt $e -and (LogCount) -eq $n) { Start-Sleep -Milliseconds 30 }   # (the focus change is logged; a step that changes nothing logs nothing)
        if ((Pad-Focus $btns) -eq $f) { $script:padStill++; Note RETRY ("'{0}' on {1:X} did not move the highlight: pressed again" -f $key, $f) } else { $script:padStill = 0 }
        Start-Sleep -Milliseconds 60
    }
    $f = Pad-Focus $btns
    if ($f -ne $target) { Start-Sleep -Milliseconds 300; $f = Pad-Focus $btns }
    if ($f -ne $target) { $script:pressProblems += ("press $x,$y`: the controller did not get the focus to {0:X} (focus {1:X})" -f $target, $f); return }
    if (-not $FocusOnly) { Nav-Keys 'space' | Out-Null }
    Start-Sleep -Milliseconds $settle
}

# Steps are seq.ps1 steps (mouse, in menu space), "press x,y [settle]" (the controller, above) or "pad:<keys>" (Nav-Keys). Several can be
# chained with ';'.
function Run-Steps([string]$steps) {
    $mouse = @()
    $script:waitFrom = (LogCount)
    foreach ($raw in ($steps -split ';')) {
        $s = $raw.Trim()
        if (-not $s) { continue }
        if ($s -like 'startuntil:*') {   # press START now and then (the pad) until the pause menu's button is on the screen (a mission takes input some seconds after it begins)
            if ($mouse.Count) { $env:NAV_NOLAUNCH = '1'; Seq-Run ($mouse -join ';') | Out-Null; $mouse = @() }
            $id = $s.Substring(11)
            $until = (Get-Date).AddSeconds(60)
            while ((Get-Date) -lt $until -and -not (((Last-Buttons) -match ('(^|\s)' + [regex]::Escape($id) + '@')) -and ((Last-State) -match 'top=(?!0{8})\w+ top_vtable=(?!8202E9F8)82'))) { Nav-Keys 'enter' | Out-Null; Start-Sleep -Milliseconds 3000 }   # (the buttons line stays after a menu closes: the state's top dialog says it is open)
        }
        elseif ($s -like 'waitbtn:*' -or $s -like 'waitlog:*') {   # wait (up to the seconds given, default 30) for a button on the screen / a text in the game's log
            if ($mouse.Count) { $env:NAV_NOLAUNCH = '1'; Seq-Run ($mouse -join ';') | Out-Null; $mouse = @() }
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
        elseif ($s -match '^padovl:(\w+),(.+)$') {   # (a pad key again and again until the overlay's state line (the ONLINE forms, the on-screen keys: "overlay: ...") matches: how a player moves in them)
            if ($mouse.Count) { $env:NAV_NOLAUNCH = '1'; Seq-Run ($mouse -join ';') | Out-Null; $mouse = @() }
            $k = $Matches[1]; $want = $Matches[2]
            for ($i = 0; $i -lt 15 -and (Last-Overlay) -notmatch $want; $i++) {
                $was = Last-Overlay; Nav-Keys $k | Out-Null
                $e = (Get-Date).AddMilliseconds(1500); while ((Get-Date) -lt $e -and (Last-Overlay) -eq $was) { Start-Sleep -Milliseconds 30 }
                if ((Last-Overlay) -eq $was) { Note RETRY "'$k' on the form did nothing in 1.5 s: pressed again" }
            }
            if ((Last-Overlay) -notmatch $want) { $script:pressProblems += "padovl:${k}: the overlay did not get to '$want' ($(Last-Overlay))" }
        }
        elseif ($s -match '^padkey:(.+)$') {   # (an on-screen key, reached with the pad: right along the row, down to the next row, until the overlay says it is selected)
            if ($mouse.Count) { $env:NAV_NOLAUNCH = '1'; Seq-Run ($mouse -join ';') | Out-Null; $mouse = @() }
            $want = "key $([regex]::Escape($Matches[1])),"
            for ($r = 0; $r -lt 6 -and (Last-Overlay) -cnotmatch $want; $r++) {
                for ($i = 0; $i -lt 12 -and (Last-Overlay) -cnotmatch $want; $i++) {
                    $was = Last-Overlay; Nav-Keys 'd' | Out-Null
                    $e = (Get-Date).AddMilliseconds(1500); while ((Get-Date) -lt $e -and (Last-Overlay) -eq $was) { Start-Sleep -Milliseconds 30 }
                }
                if ((Last-Overlay) -cnotmatch $want) { $was = Last-Overlay; Nav-Keys 's' | Out-Null; $e = (Get-Date).AddMilliseconds(1500); while ((Get-Date) -lt $e -and (Last-Overlay) -eq $was) { Start-Sleep -Milliseconds 30 } }
            }
            if ((Last-Overlay) -cnotmatch $want) { $script:pressProblems += "padkey:$($Matches[1]): not reached ($(Last-Overlay))" }
        }
        elseif ($s -match '^padto:([0-9A-F]+)$') {   # (the pad's down until the state line's focus is that button: a popup whose buttons keep no places on the screen, as a player moves in it)
            if ($mouse.Count) { $env:NAV_NOLAUNCH = '1'; Seq-Run ($mouse -join ';') | Out-Null; $mouse = @() }
            $want = $Matches[1]
            for ($i = 0; $i -lt 8 -and (Last-State) -notmatch "\bfocus=$want\s*$"; $i++) {
                $was = Last-State; Nav-Keys 's' | Out-Null
                # (until the state line itself changes: another line of the game's log coming first was taken for the step, and the
                # next down went past the button)
                $e = (Get-Date).AddMilliseconds(1500); while ((Get-Date) -lt $e -and (Last-State) -eq $was) { Start-Sleep -Milliseconds 30 }
                if ((Last-State) -eq $was) { Note RETRY "down towards $want did nothing in 1.5 s: pressed again" }
            }
            if ((Last-State) -notmatch "\bfocus=$want\s*$") { $script:pressProblems += "padto:${want}: the focus did not get there ($((Last-State) -replace '^.*focus=', 'focus '))" }
        }
        elseif ($s -like 'kb:*') {   # keys of the copy's own keyboard (tools\nav.ps1, Nav-Strokes): "kb:enter,wait:0.5,shift+up,type:abc"
            if ($mouse.Count) { $env:NAV_NOLAUNCH = '1'; Seq-Run ($mouse -join ';') | Out-Null; $mouse = @() }
            foreach ($k in ($s.Substring(3) -split ',')) {
                if ($k.Trim() -match '^wait:([\d.]+)$') { Start-Sleep -Milliseconds ([int]([double]$Matches[1] * 1000)); continue }
                $bad = @(Nav-Strokes $k.Trim()); if ($bad.Count) { $script:pressProblems += "kb:${k}: $($bad -join '; ')" }
            }
        }
        elseif ($s -match '^kbto:(\w+),([0-9A-F]+)$') {   # (a key again and again until that button has the highlight, as a player moves with the keyboard)
            if ($mouse.Count) { $env:NAV_NOLAUNCH = '1'; Seq-Run ($mouse -join ';') | Out-Null; $mouse = @() }
            $k = $Matches[1]; $want = [Convert]::ToInt32($Matches[2], 16)
            for ($i = 0; $i -lt 16 -and (Pad-Focus @{ $want = 1 }) -ne $want; $i++) {
                $was = Pad-Focus @{ $want = 1 }; Nav-Strokes $k | Out-Null
                $e = (Get-Date).AddMilliseconds(1200); while ((Get-Date) -lt $e -and (Pad-Focus @{ $want = 1 }) -eq $was) { Start-Sleep -Milliseconds 30 }
                if ((Pad-Focus @{ $want = 1 }) -eq $was) { Note RETRY ("key '{0}' on {1:X} did nothing in 1.2 s: pressed again" -f $k, $was) }
                Start-Sleep -Milliseconds 200
            }
            if ((Pad-Focus @{ $want = 1 }) -ne $want) { $script:pressProblems += ("kbto:{0}: the highlight did not get to {1:X} (it is on {2:X})" -f $k, $want, (Pad-Focus @{ $want = 1 })) }
        }
        elseif ($s -like 'pad2:*') {   # keys of a second virtual pad (player 2: the split-screen's START, a second player's menus)
            if ($mouse.Count) { $env:NAV_NOLAUNCH = '1'; Seq-Run ($mouse -join ';') | Out-Null; $mouse = @() }
            Pad2-Keys $s.Substring(5)
        }
        elseif ($s -match '^(press|focus)\s+([\d.]+),([\d.]+)(?:\s+(\d+))?$') {   # (focus: only moves the focus there, for a selector's row)
            if ($mouse.Count) { $env:NAV_NOLAUNCH = '1'; Seq-Run ($mouse -join ';') | Out-Null; $mouse = @() }
            Pad-Press ([double]$Matches[2]) ([double]$Matches[3]) $(if ($Matches[4]) { [int]$Matches[4] } else { 350 }) -FocusOnly:($Matches[1] -eq 'focus')
        }
        elseif ($s -eq 'restart') {
            # "restart" (a case that checks something is kept, an option after a restart): the game is closed and booted again to the
            # mission menu, on the same copy of the save as it was left (NAV_KEEP_DATA). A planned restart, counted apart from a crash.
            if ($mouse.Count) { $env:NAV_NOLAUNCH = '1'; Seq-Run ($mouse -join ';') | Out-Null; $mouse = @() }
            $script:plannedRestarts++
            $env:NAV_KEEP_DATA = '1'
            try { if (-not (Boot)) { $script:pressProblems += 'the planned restart did not reach the mission menu' } } finally { Remove-Item Env:NAV_KEEP_DATA -ErrorAction SilentlyContinue }
        }
        elseif ($s -match '^(sweeplog|until):(\w+),(\d+),(.+)$') {
            # "sweeplog:<key>,<max>,<regex>" (the reading pass): <key> again and again, each press as soon as the game has answered,
            # until no new log line matches <regex> for two presses (the end) or a line comes back (it goes round); says what it read.
            # "until:<key>,<max>,<regex>" (a case): <key> until a new log line matches <regex> (a value reached); a failure if not.
            if ($mouse.Count) { $env:NAV_NOLAUNCH = '1'; Seq-Run ($mouse -join ';') | Out-Null; $mouse = @() }
            $mode = $Matches[1]; $key = $Matches[2]; $max = [int]$Matches[3]; $rx = $Matches[4]
            $vals = @(); $miss = 0; $how = 'stops'; $hit = $false; $n = 0
            for ($n = 1; $n -le $max; $n++) {
                $from = LogCount
                Nav-Keys $key | Out-Null
                $v = ''; $answered = $false; $e = (Get-Date).AddMilliseconds(1200)
                while (-not $v -and -not $answered -and (Get-Date) -lt $e) {
                    Start-Sleep -Milliseconds 50
                    $all = @(ReadLog | Select-Object -Skip $from)
                    $new = @($all | Where-Object { $_ -match $rx })
                    if ($new.Count) { $v = ($new[-1] -replace '^.*?\] \[ac4\] ', '').Trim() }
                    # (until: the next press as soon as the game has answered this one with a value line: a bar of 100 steps takes 100
                    # quick presses, not 100 waits)
                    elseif ($mode -eq 'until' -and @($all | Where-Object { $_ -match '\[ac4\] state: value ' }).Count) { $answered = $true }
                }
                if ($mode -eq 'until') { if ($v) { $hit = $true; break }; continue }
                if (-not $v) { $miss++; if ($miss -ge 2) { break }; continue }
                $miss = 0
                if ($vals -contains $v) { $vals += $v; $how = 'goes round'; break }
                $vals += $v
            }
            if ($mode -eq 'until') { if (-not $hit) { $script:pressProblems += "until ${key}: no log line matching '$rx' after $max presses" } }
            else {
                if ($n -gt $max -and $how -eq 'stops') { $how = "still changing after $max presses" }
                Say ("    read: {0} x{1}: {2} ({3})" -f $key, [math]::Min($n, $max), ($vals -join ' | '), $how)
            }
        }
        elseif ($s -match '^sweep:(\w+),(\d+),(\w+)$') {
            # "sweep:<key>,<max>,<field>" (the reading pass): the pad's <key> again and again, each press as soon as the game has
            # answered the last, until the state line's <field> (focus, garage_page) stops changing (two presses that change nothing)
            # or comes back to a value it had (it goes round), at most <max> presses. Says what it read.
            if ($mouse.Count) { $env:NAV_NOLAUNCH = '1'; Seq-Run ($mouse -join ';') | Out-Null; $mouse = @() }
            $key = $Matches[1]; $max = [int]$Matches[2]; $field = $Matches[3]
            $fieldOf = { if ((Last-State) -match "\b$field=(\S+)") { $Matches[1] } else { '' } }
            $vals = @(& $fieldOf); $miss = 0; $how = 'stops'; $n = 0
            for ($n = 1; $n -le $max; $n++) {
                $before = & $fieldOf; $count = LogCount
                Nav-Keys $key | Out-Null
                $e = (Get-Date).AddMilliseconds(1500)
                while ((Get-Date) -lt $e -and (& $fieldOf) -eq $before) { Start-Sleep -Milliseconds 60 }
                $v = & $fieldOf
                if ($v -eq $before) { $miss++; if ($miss -ge 2) { break }; continue }
                $miss = 0
                if ($vals -contains $v) { $vals += $v; $how = 'goes round'; break }
                $vals += $v
            }
            Say ("    read: {0} x{1}, {2}: {3} ({4})" -f $key, [math]::Min($n, $max), $field, ($vals -join ' '), $how)
        }
        elseif ($s -like 'pad:*') {
            if ($mouse.Count) { $env:NAV_NOLAUNCH = '1'; Seq-Run ($mouse -join ';') | Out-Null; $mouse = @() }
            Nav-Keys $s.Substring(4) | Out-Null
        }
        else { $mouse += $s }
    }
    if ($mouse.Count) { $env:NAV_NOLAUNCH = '1'; Seq-Run ($mouse -join ';') | Out-Null }
}

function State-Lines { return @(ReadLog | Where-Object { $_ -match '\[ac4\] state: top=' }) }   # (not the "state: value" lines)
function Last-Buttons { $b = @(ReadLog | Where-Object { $_ -match '\[ac4\] buttons:' }); if ($b.Count) { return ($b[-1] -replace '^.*buttons: ', '').Trim() } else { return '' } }
# Press B until the button $id is on the screen (at most $max times). "Apply changes to schematic?" (buttons 6 7 2) is answered NO.
# Returns true if it got there.
function Back-To([string]$id, [int]$max = 5) {
    for ($i = 0; $i -lt $max; $i++) {
        $bl = Last-Buttons
        if ($bl -match ("(^|\s)" + $id + "@")) { return $true }
        if ($bl -match '^dialog_vtable=82047908 6@\d+,\d+,\d+,\d+ 7@\d+,\d+,\d+,\d+$') { Run-Steps $(if ($script:backYes) { 'wait 700; press 546,382 2200' } else { 'wait 700; press 731,382 2200' }) }   # (a YES / NO question of two buttons: NO leaves things as they are; a group that leaves a screen with "Cancel editing?" says BackYes)
        elseif ($bl -match '(^|\s)6@\d+,\d+,\d+,\d+ 7@') { Run-Steps 'wait 700; press 638,382 2200' }
        elseif ($bl -match '^dialog_vtable=82047908 1@\d+,\d+,\d+,\d+ 2@') { Nav-Keys 'wait:0.8,space,wait:1.6' | Out-Null }   # a two-button question (OK / CANCEL, YES / NO): the first button, the one the game has focused
        else { Nav-Keys 'wait:0.8,backspace,wait:1.4' | Out-Null }
    }
    return ((Last-Buttons) -match ("(^|\s)" + $id + "@"))
}

# A fingerprint of a part of the picture (x, y, w, h in the screenshot's coordinates: menu space plus 220 across), for cases that must see
# a screen part change (the chapter plate, a category name) or stay the same. Samples every 6th pixel.
# The parts are given as they were on a 3440x1440 screen, full screen: half of that picture (1720x720), with the 16:9 menu from 220 across.
# Grab takes such a part from the game as it is now (a window of any size, or full screen) and scales it to that same size, so the counts
# below mean the same everywhere.
function Grab([int]$x, [int]$y, [int]$w, [int]$h) {
    $r = Nav-Rect
    $cw = $r.R - $r.L; $ch = $r.B - $r.T
    $s = [math]::Min($cw / 1280.0, $ch / 720.0)
    $sx = $r.L + ($cw - 1280 * $s) / 2 + ($x - 220) * $s; $sy = $r.T + ($ch - 720 * $s) / 2 + $y * $s
    $sw = [math]::Max(1, [int][math]::Round($w * $s)); $sh = [math]::Max(1, [int][math]::Round($h * $s))
    # (from the game's window itself, as Nav-Shot: a window the person has over it is not the test's business)
    $all = New-Object Drawing.Bitmap $cw, $ch
    $g = [Drawing.Graphics]::FromImage($all); $dc = $g.GetHdc()
    [void][Drv]::PrintWindow((Nav-Game).MainWindowHandle, $dc, 3)
    $g.ReleaseHdc($dc); $g.Dispose()
    $raw = New-Object Drawing.Bitmap $sw, $sh
    $g = [Drawing.Graphics]::FromImage($raw)
    $g.DrawImage($all, (New-Object Drawing.Rectangle 0, 0, $sw, $sh), (New-Object Drawing.Rectangle ([int]($sx - $r.L)), ([int]($sy - $r.T)), $sw, $sh), [Drawing.GraphicsUnit]::Pixel)
    $g.Dispose(); $all.Dispose()
    if ($sw -eq 2 * $w -and $sh -eq 2 * $h) { return $raw }
    $bmp = New-Object Drawing.Bitmap $raw, (2 * $w), (2 * $h)
    $raw.Dispose()
    return $bmp
}
function Region-Hash([string]$region) {
    $r = Nav-Rect
    if (-not $r) { return '' }
    if ($region -like 'hl:*') {   # how many orange (highlight) points a part of the picture has: 'hl:x,y,w,h' (a row or tile that is selected is orange)
        $x, $y, $w, $h = $region.Substring(3) -split ',' | ForEach-Object { [int]$_ }
        $bmp = Grab $x $y $w $h
        $n = 0
        for ($yy = 0; $yy -lt $bmp.Height; $yy += 4) { for ($xx = 0; $xx -lt $bmp.Width; $xx += 4) { $px = $bmp.GetPixel($xx, $yy); if ($px.R -gt 150 -and $px.R - $px.B -gt 60 -and $px.G -gt 70) { $n++ } } }
        $bmp.Dispose()
        return "L=$n"
    }
    if ($region -like 'bar:*') {   # a slider's fill: its length in picture pixels (the row's highlight does not change it): 'bar:x0,y,x1' in the screenshot's coordinates
        $x0, $y, $x1 = $region.Substring(4) -split ',' | ForEach-Object { [int]$_ }
        $len = [int]::MaxValue
        foreach ($sample in 1..5) {   # (the focused row's highlight pulses, and at its brightest the empty end of the track counts as fill: the shortest of a few looks)
            $bmp = Grab $x0 $y ($x1 - $x0) 2
            $n = 0
            for ($xx = 0; $xx -lt $bmp.Width; $xx++) { $px = $bmp.GetPixel($xx, 1); if (($px.R + $px.G + $px.B) / 3 -gt 70) { $n = $xx + 1 } elseif ($xx -gt 12) { break } }   # (the fill runs on from the left end; the track's frame at the far end is not it)
            $len = [math]::Min($len, $n)
            $bmp.Dispose()
            Start-Sleep -Milliseconds 130
        }
        return "L=$len"
    }
    $txt = $region -like 'txt:*'   # 'txt:x,y,w,h': only the light letters count (a row's orange highlight, which fades and pulses, does not)
    if ($txt) { $region = $region.Substring(4) }
    $x, $y, $w, $h = $region -split ',' | ForEach-Object { [int]$_ }
    $bmp = Grab $x $y $w $h
    $sb = New-Object Text.StringBuilder
    $step = if ($txt) { 3 } else { 6 }
    for ($yy = 0; $yy -lt $bmp.Height; $yy += $step) {
        for ($xx = 0; $xx -lt $bmp.Width; $xx += $step) {
            $px = $bmp.GetPixel($xx, $yy)
            if ($txt) { [void]$sb.Append($(if ([math]::Min($px.R, [math]::Min($px.G, $px.B)) -gt 150) { '1;' } else { '0;' })) }
            else { [void]$sb.Append(('{0:X2}{1:X2}{2:X2};' -f ($px.R -shr 4), ($px.G -shr 4), ($px.B -shr 4))) }
        }
    }
    $bmp.Dispose()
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

Add-Type -AssemblyName System.Windows.Forms
Add-Type -MemberDefinition '[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);' -Name SuiteFg -Namespace NSuite -ErrorAction SilentlyContinue
function Where-Now {
    $procId = 0; [void][NSuite.SuiteFg]::GetWindowThreadProcessId([NSuite.SuiteFg]::GetForegroundWindow(), [ref]$procId)
    $at = [Windows.Forms.Cursor]::Position
    return "$(Get-Date -Format 'HH:mm:ss.fff') pointer $($at.X),$($at.Y); front window: $((Get-Process -Id $procId -ErrorAction SilentlyContinue).ProcessName)"
}
# The game's window goes to the left half of the leftmost screen (the right half is for another test's copies), without taking the focus.
# (The game's window is placed once by Nav-Launch, as soon as it exists: tools\nav.ps1, Nav-PlaceOnce.)
$script:launches = 0; $script:groupName = 'start'
function Boot {
    $script:bootedWithPadLog = [bool]$script:logPad
    $script:sinceBoot = $false   # (nothing run on this start yet: see Fresh)
    Pad2-Off
    Nav-PadDisconnect   # (the game's boot plugs in its own pad in another process; it must be the first, player 1)
    # (the boot to the mission menu now and then stops on the LOAD GAME screen: it is checked by the menu's own buttons, and tried again)
    foreach ($try in 1..3) {
        Nav-Stop
        Nav-PadDisconnect
        Start-Sleep -Milliseconds 500
        Reset-Log   # (the boot makes the log anew; Windows may even give the new file the old one's creation time)
        $script:launches++
        $r = & powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\menu_test.ps1" -Tag suite -KeepRunning -GameArgs (($gameArgs + ' ' + $script:gameArgsPads + $(if ($script:logPad) { ' --ac4_log_pad=true' })) -replace ' ', ',') 2>&1 | Out-String
        Start-Sleep -Milliseconds 800
        if (-not (Nav-Game)) { continue }
        $end = (Get-Date).AddSeconds(25)
        while ((Get-Date) -lt $end -and (Last-Buttons) -notmatch '(^|\s)BC2@') { Start-Sleep -Milliseconds 500 }
        # (this script's pad is plugged in now, not at its first press: the game takes a moment to notice a new pad, and that press was lost)
        if ((Last-Buttons) -match '(^|\s)BC2@') {
            Nav-PadConnect; Start-Sleep -Seconds 5   # (the mission menu takes no input for a few seconds after it appears)
            return $true
        }
        Note RETRY "the boot did not reach the mission menu ($(Last-Buttons)): started again"
    }
    return $false
}

# A crashed copy keeps its window and its process, frozen, so it looks like a game that does not answer: its log says it ("crash: ...").
# Every crash fails the run (the list below is counted at the end; a second try that passes does not take it back), its log is kept, and the
# game is started again for the groups after it.
$script:crashes = New-Object System.Collections.Generic.List[string]
function Crash-Line { $m = @(ReadLog | Where-Object { $_ -match '\[ac4\] crash: ' }) | Select-Object -First 1; if ($m) { return ($m -replace '^.*\[ac4\] crash: ', '').Trim() }; return '' }
function Restart-Crashed([string]$line) {
    $n = $script:crashes.Count + 1
    $keep = "$root\work\crash_$(if ($Worker) { "w$Worker" } else { 'w0' })_$n.log"; Copy-Item $log $keep -Force -ErrorAction SilentlyContinue
    $script:crashes.Add("$($script:groupName): $line")
    Say "    FAIL  (the game crashed: $line; its log: work\$(Split-Path $keep -Leaf); starting it again, launch $($script:launches + 1))"
    return [bool](Boot)
}

# Back to the mission menu (the hub) in the game as it is, with B: a group that failed or got lost is recovered so, never by
# starting the game again. The game is started again only when it has closed (a crash), and that is said in the results.
function Recover-Hub {
    # (a group that leaves the mission menu for the title, as its name says, cannot come back with B: the game is started again, as the
    # name promises; with the queue such a group can come before others, not only at the end)
    if ($script:groupLeaves -and (Nav-Game) -and (Last-Buttons) -notmatch '(^|\s)BC2@') {
        Say "    (the group left the mission menu: starting the game again, launch $($script:launches + 1))"
        return [bool](Boot)
    }
    # (a copy that has gone into a mission, a briefing or the level, cannot get back with B: it is started again, and that is said)
    $tail = @(ReadLog | Select-Object -Last 400)
    $inMission = $false
    for ($i = $tail.Count - 1; $i -ge 0; $i--) {
        if ($tail[$i] -match "movie open: .*'\$\(Movie\)\\brf_|picture: gameplay") { $inMission = $true; break }
        if ($tail[$i] -match '\(BC2@|buttons: dialog_vtable=82044628 BC3@') { break }
    }
    if ($inMission -and (Nav-Game)) {
        $keep = "$root\work\went_into_mission_$($script:launches).log"; Copy-Item $log $keep -Force -ErrorAction SilentlyContinue   # (its log, for the cause: the boot deletes it)
        Say "    (the game went into a mission: starting it again, launch $($script:launches + 1); its log: work\$(Split-Path $keep -Leaf))"
        return [bool](Boot)
    }
    if ((Last-Buttons) -match '(^|\s)BC2@') { return $true }
    if (-not (Nav-Game)) {
        Say "    (the game closed: starting it again, launch $($script:launches + 1))"
        return [bool](Boot)
    }
    return (Back-To 'BC2' 9)
}

# Does the log text since line $from satisfy the case? Returns a list of problems (empty = pass).
function Check-Case($c, [int]$from, [string]$stateBefore) {
    $problems = @($script:pressProblems)
    $lines = @(ReadLog)
    $since = if ($from -lt $lines.Count) { $lines[$from..($lines.Count - 1)] } else { @() }
    $text = ($since -join "`n")
    foreach ($p in @($c.Log)) { if ($p -and $text -notmatch [regex]::Escape($p)) { $problems += "log lacks: $p" } }
    foreach ($p in @($c.LogRx)) { if ($p -and $text -notmatch $p) { $problems += "log lacks (rx): $p" } }
    foreach ($p in @($c.NoLog)) { if ($p -and $text -match [regex]::Escape($p)) { $problems += "log has: $p" } }
    foreach ($p in @('click at \(\d+,\d+\) hit nothing')) { if ($c.AllowMiss -ne $true -and $text -match $p) { $problems += "a click hit nothing" } }
    if ($text -match 'test input: LOST') { $problems += 'the test input was lost (the game could not read it)' }
    if ($text -match 'Unhandled|access violation|CRASH|crash') { $problems += 'the log mentions a crash' }
    # (Exists / Missing: what a save or delete really did, in the copy's own save folder (tools\nav.ps1, Nav-TestData), e.g.
    # 'GAMEDAT0001' for slot 2; up to 8 s for the game to write it)
    $saveDir = "$script:TestDir\B13EBABEBABEBABE\465307D6\00000001"
    foreach ($f in @($c.Exists)) { if (-not $f) { continue }; $e = (Get-Date).AddSeconds(8); while (-not (Test-Path "$saveDir\$f") -and (Get-Date) -lt $e) { Start-Sleep -Milliseconds 250 }; if (-not (Test-Path "$saveDir\$f")) { $problems += "no $f in the save folder" } }
    foreach ($f in @($c.Missing)) { if (-not $f) { continue }; $e = (Get-Date).AddSeconds(8); while ((Test-Path "$saveDir\$f") -and (Get-Date) -lt $e) { Start-Sleep -Milliseconds 250 }; if (Test-Path "$saveDir\$f") { $problems += "$f is still in the save folder" } }
    # (Toml: what the game wrote to the copy's own settings file, e.g. @{ keybind_left_shoulder = '"Z"' }; '' = not in the file)
    if ($c.Toml) {
        $file = @(Get-Content "$script:TestDir\ac4.toml" -ErrorAction SilentlyContinue)
        foreach ($k in $c.Toml.Keys) {
            $line = @($file | Where-Object { $_ -match "^\s*$([regex]::Escape($k))\s*=" }) | Select-Object -Last 1
            $have = if ($line) { ($line -replace '^[^=]*=\s*', '').Trim() } else { '' }
            if ($have -cne [string]$c.Toml[$k]) { $problems += "ac4.toml: wanted $k = $($c.Toml[$k]), have: $have" }
        }
    }
    foreach ($p in @($c.NoLogRx)) { if ($p -and $text -match $p) { $problems += "log has (rx): $p" } }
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

# Does the case check anything of the game's answer (its log, its state, its files)? tests\menu_scope_selftest.ps1 wants it of every case.
function Case-Checks($c) {
    if ($c.HoverAll -or $c.BackTo -or $c.NoStateChange -or ($null -ne $c.TopOpen)) { return $true }
    foreach ($k in 'Log', 'LogRx', 'NoLog', 'NoLogRx', 'State', 'Buttons', 'ButtonsNot', 'Exists', 'Missing', 'Toml') { if (@($c[$k] | Where-Object { $_ }).Count) { return $true } }
    return [bool]([string]$c.Steps -split ';' | Where-Object { $_.Trim() -match '^(until|kbto|padto|padovl|padkey):' -or $_.Trim() -eq 'restart' })   # (steps that fail by themselves when the game does not get there)
}
$script:marks = @{}
$savedLogs = @{}
$knownList = New-Object System.Collections.Generic.List[string]
$results = New-Object System.Collections.Generic.List[object]
$summary = New-Object System.Collections.Generic.List[string]
function Say([string]$s) { Write-Host $s; $summary.Add($s) }
# What the suite got past without failing, a line of its own each: RETRY (a press or a group again) and SLOW (an answer later than the case
# allows for, or a game that stood still). tools\run_tests.ps1 counts them and puts them in the results (notes.txt).
function Note([ValidateSet('RETRY', 'SLOW')][string]$Kind, [string]$What) { Say ('    {0,-6} [{1}] {2}' -f $Kind, $script:groupName, $What) }

# (every way out stops this suite's pads, so none is left holding a controller slot: also an error, by the finally at the end)
try {
$script:logPad = -not @($groups | Where-Object { $_.Input -ne 'Keyboard' }).Count   # (only keyboard groups: the first start logs the controller already)
if (-not $NoBoot) { if (-not (Boot)) { Say 'the game did not start'; Nav-PadsStop; exit 99 } }
if (-not (Nav-Game)) { Say 'no game running'; Nav-PadsStop; exit 99 }
$hub = Last-State
Say ("hub state: " + ($hub -replace '^.*state: ', ''))
Say ("menu suite: {0} ({1} groups, {2} cases)" -f $(if ($Short) { 'Short' } else { 'Full' }), @($groups).Count, @($groups | ForEach-Object { $_.Cases }).Count)
$t0 = Get-Date
Remove-Item "$root\work\suite_failures.txt" -ErrorAction SilentlyContinue

$flaky = New-Object System.Collections.Generic.List[string]
$gi = 0; $retry = $false
while ($gi -lt @($groups).Count) {
    $g = @($groups)[$gi]
    if ($Worker -eq 2 -and $g.Name -match '^SPLIT-SCREEN') { $gi++; continue }   # (copy 1's: it has player 2's pad)
    if ($Worker -and -not $retry -and -not (Take-Group $gi)) { $gi++; continue }   # (the queue: another copy has this group)
    # (a group marked Fresh, the settings and save screens, checks exact values the save holds: it starts from the fresh test data, the
    # copy started again on its own folder as at the start of the run, unless nothing has run since the last start)
    # (a keyboard group changes INPUT DEVICE and the keys: the group after it starts from the fresh test data too. While it runs the game
    # also logs its controller, as the keys drive it)
    $script:logPad = $g.Input -eq 'Keyboard'
    if (($script:sinceBoot -and ($g.Fresh -or $script:logPad -or $script:afterKeys)) -or ($script:logPad -and -not $script:bootedWithPadLog)) {   # (a second try too: the first changed the save)
        Say "    (starting the game again on fresh test data for $($g.Name))"
        if (-not (Boot)) { Say "    (the game did not start again: the rest of the run is not done)"; break }
    }
    $script:sinceBoot = $true; $script:afterKeys = $script:logPad
    # (player 2's pad only while SPLIT-SCREEN runs: taken for it, given back after it; see Pad2-Start)
    $split = $g.Name -match '^SPLIT-SCREEN'
    if ($split -and $script:pad2Slot -lt 0 -and -not (Pad2-Start)) { Say "[$($g.Name)]"; Say "    FAIL  (could not enter the screen)  player 2's pad or the game's start failed"; $results.Add([pscustomobject]@{ G = $g.Name; C = '(enter)'; Ok = $false }); $gi++; continue }
    if (-not $split -and $script:pad2Slot -ge 0 -and -not (Pad2-Stop)) { Say '    (the game did not start again after SPLIT-SCREEN: the rest of the run is not done)'; break }
    $startCount = $results.Count
    $script:groupLeaves = $g.Name -match '\(leaves the mission menu'
    Say "[$($g.Name)]$(if ($retry) { '  (second try)' })"
    $script:backYes = [bool]$g.BackYes; $script:groupName = $g.Name
    $ready = $true
    if (-not $WithMouse -and ((Steps-UseMouse $g.Enter) -or (Steps-UseMouse $g.Leave))) {   # (a screen reached only with the mouse)
        foreach ($c in $g.Cases) { Say ("    skip  {0}   (the screen is reached with the mouse)" -f $c.Name); $script:skipped++ }
        $gi++; continue
    }
    if ($g.Enter) {
        $from = LogCount
        $script:pressProblems = @()
        Run-Steps $g.Enter
        if ($script:pressProblems.Count) { $ready = $false }
        if ($g.EnterState) {
            $st = Last-State
            foreach ($k in $g.EnterState.Keys) { if ($st -notmatch ("\b$k=" + [regex]::Escape([string]$g.EnterState[$k]) + "(\s|$)")) { $ready = $false } }
        }
        if (-not $ready) { Say "    FAIL  (could not enter the screen)  state: $((Last-State) -replace '^.*state: ','') $($script:pressProblems -join '; ')"; Nav-Shot "suite_enter_$($g.Name -replace '\W','_')" | Out-Null; $results.Add([pscustomobject]@{ G = $g.Name; C = '(enter)'; Ok = $false }) }
    }
    if ($ready) {
        $skipRest = $false
        foreach ($c in $g.Cases) {
            # The mouse tests are left out unless -WithMouse: a case with a mouse step is skipped, and so is every case after it in its group
            # when it leaves the screen changed (not only hovers, and no BackTo), since those start from where it ended.
            if (-not $WithMouse) {
                $mouseCase = $c.HoverAll -or (Steps-UseMouse $c.Steps) -or (Steps-UseMouse $c.Open)
                if ($mouseCase -or $skipRest) {
                    $why = if ($mouseCase) { 'a mouse test' } else { 'follows a skipped mouse test' }
                    Say ("    skip  {0}   ({1})" -f $c.Name, $why)
                    $script:skipped++
                    if ($mouseCase -and -not $c.BackTo -and -not (Steps-OnlyHover $c.Steps)) { $skipRest = $true }
                    continue
                }
            }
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
            $script:pressProblems = @()
            Run-Steps $c.Steps
            Start-Sleep -Milliseconds $(if ($c.Settle) { $c.Settle } else { 300 })
            # (the game's log reaches the file a moment late, so a check that fails is repeated for a few seconds before it counts)
            $problems = Check-Case $c $from $before
            $tc = Get-Date; $until = $tc.AddSeconds(25)
            while ($problems.Count -gt 0 -and (Get-Date) -lt $until -and -not ($problems | Where-Object { $_ -match 'log has|crash|hit nothing|state changed|^press ' })) { Start-Sleep -Milliseconds 300; $problems = Check-Case $c $from $before }
            $late = ((Get-Date) - $tc).TotalSeconds
            if (-not $problems.Count -and $late -gt 1.5) { Note SLOW ("{0}: {1:N1} s more than the case allows for" -f $c.Name, $late) }
            # (a case's fixed waits hide a game that stands still: the game says so itself, ac4_hooks.cpp "stall: ...")
            foreach ($l in @(ReadLog | Select-Object -Skip $from)) { if ($l -match 'stall: the game read no controller for (\d{4,}) ms') { Note SLOW "$($c.Name): the game stood still for $($Matches[1]) ms" } }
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
            # (MENU_CASE_LOG: a reading aid, not a check: the game's own [ac4] lines of each case that compares a picture, lets a click hit
            # nothing or checks nothing, to give it a check on the log)
            if ($env:MENU_CASE_LOG -and ($regionSpec -or $c.AllowMiss -or -not (Case-Checks $c))) {
                $lines = @(ReadLog); $mine = @(if ($from -lt $lines.Count) { $lines[$from..($lines.Count - 1)] | Where-Object { $_ -match '\[ac4\]' -and $_ -notmatch 'window move|working on' } | ForEach-Object { ($_ -replace '^.*?\[ac4\] ', '').TrimEnd() } })
                Add-Content -Path "$env:MENU_CASE_LOG\cases_$(if ($Worker) { $Worker } else { 1 }).txt" -Value (@("=== $($g.Name) || $($c.Name) || $(if ($ok) { 'ok' } else { 'FAIL' })") + $mine) -Encoding utf8
            }
            $results.Add([pscustomobject]@{ G = $g.Name; C = $c.Name; Ok = ($ok -or $known) })
            if (Crash-Line) { break }
        }
    }
    Pad2-Off
    $script:sinceBoot = $true   # (also after a planned restart inside the group: its cases have run on that start)
    if ($g.Leave -and -not (Crash-Line)) { Run-Steps $g.Leave; Start-Sleep -Milliseconds 700 }   # (a crash on the way out is in the log a moment later)
    if ($g.LeaveTo -and -not (Crash-Line)) { if (-not (Back-To $g.LeaveTo 9)) { Say "    (could not get back to $($g.LeaveTo))" } }
    # back at the hub? If not, start the game over so one broken group does not take the rest with it.
    Start-Sleep -Milliseconds 400
    $crash = Crash-Line
    if ($crash) { if (-not (Restart-Crashed $crash)) { Say "    (the game did not start again: the rest of the run is not done)"; break } }
    # (a keyboard group is left as it is, perhaps with the pad ignored: whatever comes next starts the game again first, see above)
    if (-not $script:logPad -and ($g.Leave -or $g.LeaveTo -or $g.Enter)) {
        if ((Last-Buttons) -notmatch '(^|\s)BC2@' -and $gi -lt @($groups).Count - 1) {   # (nothing to restart for after the last group)
            Say "    (did not come back to the mission menu: $(Last-Buttons); going back with B)"
            if (-not (Recover-Hub)) { Say "    (could not get back to the mission menu: $(Last-Buttons); the rest of the run is not done)"; break }
        }
    }
    # A group that failed is run once more from a fresh hub: the game's menus have timing the suite cannot always wait out (a pause menu not ready,
    # a message still closing), and one slow case leaves the screen in a state that fails the rest. Both tries are in the log; only the second counts,
    # and a group that passes on it is listed as flaky at the end, so it is not forgotten.
    $gf = @($results | Select-Object -Skip $startCount | Where-Object { -not $_.Ok }).Count
    if ($gf -gt 0 -and -not $retry -and -not $NoBoot -and -not $NoRetry) {
        $results.RemoveRange($startCount, $results.Count - $startCount)
        Say "    ($gf failed: running the group once more)"
        Note RETRY "$gf failed: the whole group is played again"
        $retry = $true
        if (-not $script:logPad -and -not (Recover-Hub)) { Say "    (could not get back to the mission menu for the second try: $(Last-Buttons))"; break }   # (the same game, back at the hub: it is never started again for a retry)
        continue
    }
    if ($retry -and $gf -eq 0) { $flaky.Add($g.Name) }
    $retry = $false
    $gi++
}

foreach ($x in $script:crashes) { $results.Add([pscustomobject]@{ G = $x; C = '(crash)'; Ok = $false }) }
if ($script:crashes.Count) { Say "`n$($script:crashes.Count) crashes of the game (each one is a failure):"; foreach ($x in $script:crashes) { Say "    $x" } }
$fail = @($results | Where-Object { -not $_.Ok }).Count
if ($flaky.Count) { Say "`n$($flaky.Count) groups failed the first time and passed the second (flaky: timing in the menus or the suite):"; foreach ($f in $flaky) { Say "    $f" } }
if ($knownList.Count) { Say "`n$($knownList.Count) known bugs (written down in the cases, not counted as failures):"; foreach ($k in $knownList) { Say "    $k" } }
Say "game launches in this run: $script:launches$(if ($script:plannedRestarts) { " ($script:plannedRestarts of them planned restarts in the cases, not crashes)" })"
Say ("`n{0} cases, {1} passed, {2} failed, {4} skipped ({3:N0} s)" -f $results.Count, ($results.Count - $fail), $fail, ((Get-Date) - $t0).TotalSeconds, $script:skipped)
$summary | Set-Content -Path $out -Encoding utf8
if (-not $KeepRunning -and -not $NoBoot) { Nav-Stop }
} finally { Pad2-Stop -NoBoot | Out-Null; Nav-PadsStop; if ($Worker) { Remove-Item "$root\work\menu_queue\pad_w$Worker" -ErrorAction SilentlyContinue } }
exit $fail
