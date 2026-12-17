# Armored Core 4: the one script that runs the tests. Pick the tests with switches (several at once are
# fine); with none, all of them run. It calls the test scripts of tools\ and tests\ one after the other, shows how
# far it is in a small status window (on the screen the game windows are not on, never made the active window),
# and ends with one table: each test's result and time. Results also go to work\run_tests\results.txt, and each
# test's own output to work\run_tests\<test>.txt. The exit code is the number of tests that failed.
#
#   powershell -File tools\run_tests.ps1 [switches]
#     -SelfTest   this script's own tests, no game (tests\run_tests_selftest.ps1)
#     -OwnPad     a copy hears its own virtual pad and no other (tools\own_pad_test.ps1)
#     -Menus      the menu suite with the pad (tools\menu_suite.ps1); -Copies 2 plays it on two copies at once, each with pads of its own
#     -Online     two copies through ONLINE and the matchmaking server (tools\mp2.ps1 -Online -NoForm -Server <name> -Ready)
#     -Lan        two copies through SYSTEM LINK on the test LAN adapter (tools\mp2.ps1 -Lan -Ready -Fight; tools\test_lan.ps1 adds the adapter)
#     -SameSave   two identical pilots, over SYSTEM LINK and over ONLINE (tools\same_save_test.ps1)
#     -SkipIntro  the game starts at the title with ac4_skip_intro, and with the movie without it (tools\skip_intro_test.ps1)
#     -Fuzz       damaged online data (no script in the repository yet: listed as skipped)
#     -Tunnel     ONLINE's protocol (tools\test_tunnel.bat)
#     -Https      the HTTPS client (tools\test_https.bat)
#     -Server     the matchmaking server's own tests (python -I server\test_server.py, test_relay.py, test_https_keeper.py)
#     -All        every one of these
#     -MenuOnly <regex>  of the menu suite, only the groups / cases whose name matches (the suite's -Only)
#     -MenuRead   the menu suite's reading pass instead of its cases (tests\menu_read.ps1): it checks nothing, it reads each
#                 screen's rows, pages and values from the game, for the map and the extremes' cases
#     -Full       the whole menu suite. Without it -Menus plays the short suite, unless this branch changes menu files vs main,
#                 no Full run has passed in 7 days, or the mouse / keyboard groups are asked for (tools\menu_scope.ps1 says
#                 exactly when); the output, the status window and results.txt say Short or Full and why
#     -Short      the short menu suite, whatever the automatic pick above says (not with -Full)
#     -Only <regex>   of the tests picked, only those whose name matches
#     -Mouse, -Keyboard   the menu suite's mouse tests too (-WithMouse; off unless asked for: they move the real mouse). The
#                 suite has no keyboard tests: -Keyboard is taken and changes nothing.
#     -ServerName <name>  the matchmaking server for the online tests (default acmp.duckdns.org, over HTTPS)
#     -List       what would run, and how, and stop          -NoWindow   no status window (the console only)
#     -Demo       no test, no game: the status window with made-up progress for -DemoSeconds (20), to look at
#
# Every game copy these tests start listens to a virtual pad of its own (tools\pads.ps1, --ac4_test_pad), plays from copies of the
# saves, writes its own log and is muted. The online tests go through the matchmaking server only.
param([switch]$SelfTest, [switch]$OwnPad, [switch]$Menus, [switch]$SkipIntro, [switch]$Fuzz, [switch]$Online, [switch]$Lan, [switch]$SameSave, [switch]$Tunnel,
      [switch]$Https, [switch]$Server, [switch]$All, [string]$Only = '', [string]$MenuOnly = '', [switch]$MenuRead, [switch]$Full, [switch]$Short, [switch]$Mouse, [switch]$Keyboard,
      [ValidateRange(1, 2)][int]$Copies = 1, [string]$ServerName = 'acmp.duckdns.org', [switch]$List, [switch]$NoWindow, [switch]$Demo, [int]$DemoSeconds = 20)
$root = Split-Path $PSScriptRoot -Parent
$dir = if ($env:RUN_TESTS_DIR) { $env:RUN_TESTS_DIR } else { "$root\work\run_tests" }   # (RUN_TESTS_DIR: the self-tests' runs, beside a real one)
New-Item -ItemType Directory -Force $dir | Out-Null

# -Demo: no test and no game: the status window, with made-up progress, for a person to look at (and the self-tests).
if ($Demo) {
    $dir = if ($env:RUN_TESTS_DIR) { $env:RUN_TESTS_DIR } else { "$root\work\run_tests_demo" }
    New-Item -ItemType Directory -Force $dir | Out-Null
    $st = "$dir\status.txt"; $mt = "$dir\menus.txt"
    @('param([switch]$List)', '"[pretend group 1]"', '1..30 | % { "    case $_" }', '"[pretend group 2]"', '1..30 | % { "    case $_" }') | Set-Content "$dir\suite.ps1"
    'tunnel 0.20' | Set-Content "$dir\times.txt"
    Set-Content $mt ''
    $show = { param($n, $state)
        $fmt = '{0,-16} {1,-8} {2,7}  {3}'
        $rows = @(($fmt -f 'selftest', 'PASS', '0.3 min', ''), ($fmt -f 'ownpad', 'FAIL', '0.6 min', '6 cases failed: CONTROL OPTIONS rows'),
                  ($fmt -f 'lan', 'SKIP', '', 'skipped: no LAN adapter'), ($fmt -f 'https', 'FAIL', '0.2 min', 'exit code 1 (0 of 24 checks failed) and a long note that goes on past the edge of the window'),
                  ($fmt -f 'menus', $state, '', ''), ($fmt -f 'tunnel', 'waiting', '', ''))
        @('Demo', "running menus ($([math]::Round($n / 60.0, 1)) min): demo", "passed 1   failed 2   of 6   elapsed 0:$('{0:00}' -f [math]::Min(59, $n + 18))", '') + $rows | Set-Content $st }
    & $show 0 'running'
    $title = if ($root -match 'fa_online') { 'For Answer tests' } else { 'Armored Core 4 tests' }
    $game = if ($root -match 'fa_online') { 'acfa' } else { 'ac4' }
    Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSScriptRoot\run_tests_status.ps1`"", '-StatusFile', "`"$st`"", '-Title', "`"$title`"", '-Suite', "`"$dir\suite.ps1`"", '-Game', $game | Out-Null
    for ($n = 1; $n -le $DemoSeconds; $n++) {
        Start-Sleep -Seconds 1
        Add-Content $mt $(if ($n % 15 -eq 7) { "    FAIL  case $n : pretend failure" } else { "    ok  case $n" })
        if ($n -eq 1) { Add-Content $mt '[pretend group 1]' }
        & $show $n 'running'
    }
    "demo over: the window stays up until it is closed"
    return
}
# --- the tests: name, switch, how it is run, and how its output says it passed ---
# Pass: a script block given the exit code and the output; it returns '' when the test passed, else why not.
$byExit = { param($code, $text) if ($code -eq 0) { '' } else { "exit code $code$(if ($text -match '(\d+) checks, (\d+) failed') { " ($($Matches[2]) of $($Matches[1]) checks failed)" })" } }
$bothInLobby = { param($code, $text)
    $why = @()
    if ($text -notmatch 'A: in the lobby') { $why += 'A did not reach the lobby' }
    if ($text -notmatch 'B: in the lobby') { $why += 'B did not reach the lobby' }
    if ($text -notmatch 'both ready') { $why += 'the match was not started' }
    $why -join '; ' }
$passLines = { param($code, $text) $f = @($text -split "`n" | Where-Object { $_ -match '^FAIL' }); if ($f.Count) { $f -join '; ' } elseif ($text -match '(?m)^PASS') { '' } else { 'no PASS line' } }
$menuArgs = @(); if ($Mouse) { $menuArgs += '-WithMouse' }; if ($Copies -eq 2) { $menuArgs += '-Copies', '2' }
$none = { param($what) { "no $what test in Armored Core 4 yet" }.GetNewClosure() }
$tests = @(
    @{ Name = 'selftest'; On = $SelfTest; File = 'tests\run_tests_selftest.ps1'; Args = @(); Pass = $byExit }
    @{ Name = 'ownpad'; On = $OwnPad; File = 'tools\own_pad_test.ps1'; Args = @(); Pass = $byExit; Game = $true }
    @{ Name = 'menus'; On = $Menus; File = 'tools\menu_suite.ps1'; Args = $menuArgs; Pass = $byExit; Game = $true }
    @{ Name = 'skipintro'; On = $SkipIntro; File = 'tools\skip_intro_test.ps1'; Args = @(); Pass = $byExit; Game = $true }
    @{ Name = 'online'; On = $Online; File = 'tools\mp2.ps1'; Args = @('-Online', '-NoForm', '-Server', $ServerName, '-Ready'); Pass = $bothInLobby; Game = $true }
    @{ Name = 'lan'; On = $Lan; File = 'tools\mp2.ps1'; Args = @('-Lan', '-Ready', '-Fight'); Pass = $bothInLobby; Game = $true
       Skip = { if (-not (Get-NetIPAddress -IPAddress 10.250.0.2 -ErrorAction SilentlyContinue)) { 'the test LAN adapter is not there (tools\test_lan.ps1 adds it)' } } }
    @{ Name = 'samesave-lan'; On = $SameSave; File = 'tools\same_save_test.ps1'; Args = @('-Lan'); Pass = $passLines; Game = $true
       Skip = { if (-not (Get-NetIPAddress -IPAddress 10.250.0.2 -ErrorAction SilentlyContinue)) { 'the test LAN adapter is not there' } } }
    @{ Name = 'samesave-online'; On = $SameSave; File = 'tools\same_save_test.ps1'; Args = @('-Server', $ServerName); Pass = $passLines; Game = $true }
    @{ Name = 'fuzz'; On = $Fuzz; File = ''; Args = @(); Pass = $byExit; Skip = { 'no fuzz script in the repository yet (the old runs, work\ac4_fuzz_loop.ps1, went by address, which no longer counts)' } }
    @{ Name = 'tunnel'; On = $Tunnel; File = 'tools\test_tunnel.bat'; Args = @(); Pass = $byExit }
    @{ Name = 'https'; On = $Https; File = 'tools\test_https.bat'; Args = @(); Pass = $byExit }
    @{ Name = 'server'; On = $Server; File = 'server\test_server.py'; Args = @(); Pass = $byExit }
    @{ Name = 'server-relay'; On = $Server; File = 'server\test_relay.py'; Args = @(); Pass = $byExit }
    @{ Name = 'server-https'; On = $Server; File = 'server\test_https_keeper.py'; Args = @(); Pass = $byExit }
)
$picked = $SelfTest -or $OwnPad -or $Menus -or $SkipIntro -or $Fuzz -or $Online -or $Lan -or $SameSave -or $Tunnel -or $Https -or $Server
$run = @($tests | Where-Object { ($All -or -not $picked -or $_.On) -and (-not $Only -or $_.Name -match $Only) })
# --- the menu suite: Short or Full (tools\menu_scope.ps1) ---
# The menu code and the menu test files: a branch that changes any of them (vs main) plays the Full suite.
$menuPaths = @('ac4/src/*menu*', 'tests/menu_cases.ps1', 'tools/menu_*.ps1', 'tools/nav.ps1', 'tools/seq.ps1', 'tools/garage_goto.ps1')
$script:menuScope = $null; $script:fullRuns = "$dir\full_runs.txt"
$menusRun = @($run | Where-Object { $_.Name -eq 'menus' }) | Select-Object -First 1
if ($menusRun) {
    . "$PSScriptRoot\menu_scope.ps1"
    # (RUN_TESTS_CHANGED, RUN_TESTS_NOW: the self-tests' changed files, "a|b" or "-" for none, and time, "yyyy-MM-dd HH:mm:ss")
    $ch = if ($env:RUN_TESTS_CHANGED) { @{ Files = @(($env:RUN_TESTS_CHANGED -split '\|') | Where-Object { $_ -and $_ -ne '-' }); Error = '' } } else { Get-BranchChanges $root }
    $now = if ($env:RUN_TESTS_NOW) { [datetime]::ParseExact($env:RUN_TESTS_NOW, 'yyyy-MM-dd HH:mm:ss', [Globalization.CultureInfo]::InvariantCulture) } else { Get-Date }
    $script:menuScope = Get-MenuScope -FullAsked:$Full -OtherInputs (@(if ($Mouse) { 'mouse' }) -join '') -Changed $ch.Files -ChangeError $ch.Error -Patterns $menuPaths -Runs @(Read-FullRuns $script:fullRuns) -Now $now
    if ($Short) {   # (-Short: the short suite, asked for: it overrides the automatic pick)
        if ($Full) { throw 'give -Short or -Full, not both' }
        $script:menuScope = @{ Scope = 'Short'; Why = 'asked for with -Short' }
    }
    # (-MenuOnly / -MenuRead: the cases asked for, neither Short nor Full, and never recorded as a Full run)
    $script:suitePick = @()
    if ($MenuRead) { $script:suitePick += '-CasesFile', "$root\tests\menu_read.ps1" }
    if ($MenuOnly) { $script:suitePick += '-Only', $MenuOnly }
    if ($script:suitePick.Count) {
        $script:menuScope = @{ Scope = 'Picked'; Why = (@(if ($MenuRead) { 'the reading pass (-MenuRead)' }; if ($MenuOnly) { "the cases matching '$MenuOnly' (-MenuOnly)" }) -join ', ') }
        $menusRun.Args = @($menusRun.Args) + @($script:suitePick | ForEach-Object { if ($_ -match '[\s|]') { "`"$_`"" } else { $_ } })
    } elseif ($script:menuScope.Scope -eq 'Short') { $script:suitePick = @('-Short'); $menusRun.Args = @($menusRun.Args) + '-Short' }
}
function Command-Of($t) { if ($t.File -like '*.py') { "python -I $($t.File)" } elseif ($t.File -like '*.bat') { "cmd /c $($t.File) $($t.Args -join ' ')" } elseif ($t.File) { "powershell -File $($t.File) $($t.Args -join ' ')" } else { '(none)' } }
if ($List) { foreach ($t in $run) { '{0,-16} {1}' -f $t.Name, (Command-Of $t) }; if ($script:menuScope) { "menu suite: $($script:menuScope.Scope) ($($script:menuScope.Why))" }; return }
if (-not $run.Count) { 'no test picked'; exit 0 }

# (no lock between the games: Armored Core 4's network tests and For Answer's use addresses and ports of their own, so both
# games' runs can play every test at the same time)

function Stop-TestPads {
    foreach ($d in @(Get-ChildItem "$root\work" -Directory -Filter 'pads*' -ErrorAction SilentlyContinue)) { if (Test-Path "$($d.FullName)\slots.txt") { Set-Content "$($d.FullName)\quit" 'quit' } }
    $end = (Get-Date).AddSeconds(5); $mine = "$root\tools\pads.ps1"
    do { $left = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -and $_.CommandLine.Contains($mine) }); if ($left.Count) { Start-Sleep -Milliseconds 200 } } while ($left.Count -and (Get-Date) -lt $end)
    $left | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}

# --- the status: a file the status window reads (tools\run_tests_status.ps1) ---
$status = "$dir\status.txt"
$clock = [Diagnostics.Stopwatch]::StartNew()
$rows = [ordered]@{}; foreach ($t in $run) { $rows[$t.Name] = @{ State = 'waiting'; Time = ''; Why = '' } }
if ($script:menuScope) { $rows['menus'].Why = "$($script:menuScope.Scope): $($script:menuScope.Why)"; "menu suite: $($script:menuScope.Scope) ($($script:menuScope.Why))" }
function Write-Status([string]$now) {
    $p = @($rows.Values | Where-Object State -eq 'PASS').Count; $f = @($rows.Values | Where-Object State -eq 'FAIL').Count
    $lines = @("Armored Core 4 tests", "$now", "passed $p   failed $f   of $($rows.Count)   elapsed $([math]::Floor($clock.Elapsed.TotalMinutes)):$('{0:00}' -f $clock.Elapsed.Seconds)", '')
    foreach ($k in $rows.Keys) { $lines += '{0,-16} {1,-8} {2,7}  {3}' -f $k, $rows[$k].State, $rows[$k].Time, $rows[$k].Why }
    for ($i = 0; $i -lt 10; $i++) { try { Set-Content "$status.new" $lines -Encoding UTF8 -ErrorAction Stop; Move-Item "$status.new" $status -Force -ErrorAction Stop; break } catch { Start-Sleep -Milliseconds 50 } }
}
Write-Status 'starting'
# (one window per status file: a window an earlier run left open, still counting down or following a stopped run, is closed first)
Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match 'run_tests_status\.ps1' -and $_.CommandLine.Contains("-StatusFile `"$status`"") } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
if (-not $NoWindow) { Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSScriptRoot\run_tests_status.ps1`"", '-StatusFile', "`"$status`"", '-Title', "`"Armored Core 4 tests`"", '-Suite', "`"$PSScriptRoot\menu_suite.ps1`"", '-SuiteArgs', "`"$(if ($script:menuScope) { $script:suitePick -join "`t" })`"", '-Row', '0', '-Game', 'ac4', '-RunPid', "$PID" | Out-Null }

foreach ($t in $run) {
    $name = $t.Name
    if ($t.Skip) { $why = & $t.Skip; if ($why) { $rows[$name].State = 'SKIP'; $rows[$name].Why = $why; Write-Status "skipped $name"; "SKIP  $name : $why"; continue } }
    $rows[$name].State = 'running'; Write-Status "running $name"
    "...   $name  ($(Command-Of $t))"
    $log = "$dir\$name.txt"
    $tt = [Diagnostics.Stopwatch]::StartNew()
    $p = $null
    try {
    if ($t.File -like '*.py') {
        $p = Start-Process python -PassThru -WindowStyle Hidden -WorkingDirectory $root -RedirectStandardOutput $log -RedirectStandardError "$log.err" -ArgumentList '-I', "`"$root\$($t.File)`""
    } elseif ($t.File -like '*.bat') {
        $p = Start-Process cmd -PassThru -WindowStyle Hidden -RedirectStandardOutput $log -RedirectStandardError "$log.err" -ArgumentList (@('/c', "`"$root\$($t.File)`"") + @($t.Args | Where-Object { $_ }))
    } else {
        $p = Start-Process powershell -PassThru -WindowStyle Hidden -RedirectStandardOutput $log -RedirectStandardError "$log.err" -ArgumentList (@('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$root\$($t.File)`"") + $t.Args)
    }
    } catch { $p = $null; "$_" | Set-Content "$log.err" }
    if (-not $p) {   # (it did not start: a failure, never a pass)
        $rows[$name].State = 'FAIL'; $rows[$name].Why = "did not start: $(Get-Content "$log.err" -ErrorAction SilentlyContinue | Select-Object -First 1)"; $rows[$name].Time = '0 min'
        Write-Status "finished $name"; "FAIL  $name : $($rows[$name].Why)"; continue
    }
    $null = $p.Handle   # (without this, Windows PowerShell 5.1 forgets the exit code of a process started with -RedirectStandardOutput)
    while (-not $p.HasExited) {
        Start-Sleep -Seconds 1
        $last = Get-Content $log -Tail 1 -ErrorAction SilentlyContinue
        Write-Status "running $name ($([math]::Round($tt.Elapsed.TotalMinutes, 1)) min): $last"
    }
    $p.WaitForExit()
    # (a game test leaves no copy behind: the test copies, each started with its own pad, are closed; no other game is touched)
    if ($t.Game) { Get-CimInstance Win32_Process -Filter "Name='ac4.exe'" | Where-Object { $_.CommandLine -match '--ac4_test_pad=\d' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue } }
    # (nor any virtual pad of this repository's tools: a pad left connected holds one of Windows' four controller slots, and the next
    # test, or For Answer's, then gets none. mp2.ps1 leaves its pads up for the fight; they go here. For Answer's pads are not touched)
    if ($t.Game) { Stop-TestPads }
    $text = (@(Get-Content $log -ErrorAction SilentlyContinue) + @(Get-Content "$log.err" -ErrorAction SilentlyContinue)) -join "`n"
    $why = & $t.Pass $p.ExitCode $text
    $rows[$name].State = if ($why) { 'FAIL' } else { 'PASS' }
    if ($text -match 'game launches in this run: (\d+)') { $why = ("game launches: $($Matches[1]). " + $why).Trim() }   # (the menu suite starts its game once; again only after a crash)
    $rows[$name].Why = $why
    $rows[$name].Time = "$([math]::Round($tt.Elapsed.TotalMinutes, 1)) min"
    if ($name -eq 'menus' -and $script:menuScope) {   # (which suite, and why; a Full run is recorded with its result for the 7-day rule)
        $rows[$name].Why = ("$($script:menuScope.Scope) suite ($($script:menuScope.Why)). " + $rows[$name].Why).Trim()
        if ($script:menuScope.Scope -eq 'Full') { Add-FullRun $script:fullRuns $rows[$name].State "$(& git -C $root rev-parse --short HEAD 2>$null)" $script:menuScope.Why }
    }
    Write-Status "finished $name"
    # (each test's time, for the status window's estimate of the time left in the next runs)
    $tm = @{}; foreach ($l in @(Get-Content "$dir\times.txt" -ErrorAction SilentlyContinue)) { $q = $l -split '\s+'; if ($q.Count -ge 2) { $tm[$q[0]] = $q[1] } }
    $tm[$name] = '{0:0.00}' -f $tt.Elapsed.TotalMinutes; $tm.Keys | Sort-Object | ForEach-Object { "$_ $($tm[$_])" } | Set-Content "$dir\times.txt"
    '{0,-5} {1} ({2}){3}' -f $rows[$name].State, $name, $rows[$name].Time, $(if ($why) { " : $why" })
}
$table = @('', 'test             result     time  why', '---------------- -------- -------  ---')
foreach ($k in $rows.Keys) { $table += '{0,-16} {1,-8} {2,7}  {3}' -f $k, $rows[$k].State, $rows[$k].Time, $rows[$k].Why }
$failed = @($rows.Values | Where-Object State -eq 'FAIL').Count
if ($script:menuScope) { $table += '', "menu suite: $($script:menuScope.Scope) ($($script:menuScope.Why))" }
$table += '', "$(@($rows.Values | Where-Object State -eq 'PASS').Count) passed, $failed failed, $(@($rows.Values | Where-Object State -eq 'SKIP').Count) skipped, $([math]::Round($clock.Elapsed.TotalMinutes, 1)) min$(if ($run | Where-Object { $_.Name -match 'online' }) { "; online tests against $ServerName" })"
$table
$table | Set-Content "$dir\results.txt"
Write-Status 'done'
exit $failed

