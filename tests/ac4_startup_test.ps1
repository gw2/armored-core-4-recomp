# The game started as a player starts it the first time: on its own folder in Windows' Saved Games folder, with a settings file of the
# player's and nothing downloaded yet. Four starts of one copy, one after the other, each ended as soon as its log says what is asked:
#   1  a settings file whose paths have backslashes (they make the file unreadable: the game repairs it), and a network that never answers
#      (tools\stall_server.py): the game starts on the disc's regulation file and does not wait for the download, which gives up after 5 s
#   2  the real network: the regulation file and the controller list arrive in the player's folder
#   3  everything is there: nothing is downloaded, both are used, and START reaches the title menu without a question about storage devices
#   4  with a save there (the test save): LOAD GAME loads it, and SAVE GAME writes slot 2 beside it. Then VIDEO OPTIONS, ANTI-ALIASING to FXAA and OK:
#      the game asks whether to restart, closes, and starts again by itself with the setting
#   5  SYSTEM, QUIT TO DESKTOP, answered OK: the game closes, in order
# Saved Games is a folder of the test's own (--ac4_test_saved_games, %USERPROFILE%\ac4_test_startup), never the player's; the rest of the path
# is the game's. Everything is read from the log and the files. After each start the game's folder and the program's are as they were.
#
#   powershell -File tools\run_tests.ps1 -Startup        (this file is run by it)
#   ... -Count   prints how many results it gives, and runs nothing
param([switch]$Count)
$Declared = 35
if ($Count) { $Declared; exit 0 }
$root = Split-Path $PSScriptRoot -Parent
if (-not $env:NAV_COPY) { $env:NAV_COPY = 'startup' }
. "$root\tools\nav.ps1"
$saved = "$env:USERPROFILE\ac4_test_$env:NAV_COPY"; $mine = "$saved\Armored Core 4"
$work = "$root\work\startup"; New-Item -ItemType Directory -Force $work | Out-Null
$link = "$work\game link"   # (another name of the game's folder: the log's says it was the settings file that named it)
$script:n = 0; $script:fails = 0
function Result([string]$name, [bool]$ok, [string]$why = '') { $script:n++; if ($ok) { "PASS  $name" } else { $script:fails++; "FAIL  $name$(if ($why) { " : $why" })" } }
function Look { "$(@(Get-ChildItem "$root\game" -Recurse -File | ForEach-Object { "$($_.FullName) $($_.Length) $($_.LastWriteTimeUtc.Ticks)" }) -join '|')" + "$(@(Get-ChildItem (Test-Build $script:Build) -File | ForEach-Object { "$($_.Name) $($_.Length) $($_.LastWriteTimeUtc.Ticks)" }) -join '|')" }
function The-Log { Get-ChildItem "$mine\logs" -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1 }
function Lines { $f = The-Log; if (-not $f) { return @() }
    try { $s = New-Object IO.FileStream($f.FullName, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete)); $r = New-Object IO.StreamReader($s, [Text.Encoding]::UTF8); $t = $r.ReadToEnd(); $r.Dispose(); return @($t -split "`r?`n") } catch { return @() } }
function At([string[]]$l, [string]$rx) { for ($i = 0; $i -lt $l.Count; $i++) { if ($l[$i] -match $rx) { return $i } }; return -1 }
function Back([string[]]$l) { @($l | ForEach-Object { $_ -replace '/', '\' }) }   # (the log's paths have either slash)
function Time-Of([string]$line) { if ($line -match '^\[(\S+ [\d:.]+)\]') { [datetime]::ParseExact($Matches[1], 'yyyy-MM-dd HH:mm:ss.fff', [Globalization.CultureInfo]::InvariantCulture) } }
# Starts the copy and waits until the log has every one of $Until (or the copy is gone, or the time is up). Returns the log's lines.
function Start-Copy([string[]]$Until, [string[]]$More = @(), [int]$Seconds = 60) {
    Nav-Stop
    Remove-Item "$mine\logs" -Recurse -Force -ErrorAction SilentlyContinue
    $in = "$root\work\input_$env:NAV_COPY"; New-Item -ItemType Directory -Force $in | Out-Null
    $script:Build = Test-Build $script:Build   # (tests run it from a fixed folder: tools\test_build.ps1. Asked at every start: the helpers, read in again on the way, name the build's own folder again)
    Start-Turn   # (never two in the same moment: tools\test_build.ps1)
    $script:p = Start-Process "$script:Build\ac4.exe" -WorkingDirectory $script:Build -PassThru -ArgumentList (@("--ac4_test_saved_games=`"$($saved -replace '\\', '/')`"", "--ac4_test_pad=$($slots[0])", "--ac4_test_input=`"$($in -replace '\\', '/')`"") + $More)
    Keep-Log "$mine\logs" $env:NAV_COPY $script:p.Id -Folder   # (a failed test's logs are kept: tools\keep_logs.ps1)
    Nav-Mute $script:p.Id; Nav-PlaceOnce $script:p.Id
    $end = (Get-Date).AddSeconds($Seconds)
    $pressed = Get-Date
    do { Start-Sleep -Milliseconds 200; $l = Lines
        # (START goes past the logos and the opening movie, as a player's does)
        if ((At $l 'title: scene state 0\b') -lt 0 -and (At $l 'movie open: caller=8233D0D4') -ge 0 -and ((Get-Date) - $pressed).TotalSeconds -gt 1) { Nav-Keys 'enter' | Out-Null; $pressed = Get-Date }
        $miss = @($Until | Where-Object { (At $l $_) -lt 0 }) } while ($miss.Count -and -not $script:p.HasExited -and (Get-Date) -lt $end)
    return $l
}
$slots = @(Nav-PadsStart 1); $env:NAV_PAD = '1'
$stall = $null; $script:p = $null
try {
    Remove-Item $saved -Recurse -Force -ErrorAction SilentlyContinue; New-Item -ItemType Directory -Force $mine | Out-Null
    if (Test-Path $link) { [IO.Directory]::Delete($link) }
    New-Item -ItemType Junction -Path $link -Target (Get-Item "$root\game").FullName | Out-Null
    $before = Look
    # (backslashes, as the settings overlay writes them: such a file does not load)
    [IO.File]::WriteAllText("$mine\ac4.toml", (@("game_data_root = `"$link`"", 'ac4_list_settings = true', 'log_level = "debug"', 'fullscreen = false', 'window_width = 1152', 'window_height = 648', 'video_mode_width = 1280', 'video_mode_height = 720') -join "`n") + "`n")

    # --- 1: a settings file to repair, and a network that never answers ---
    $port = 0; $tcp = New-Object Net.Sockets.TcpListener([Net.IPAddress]::Loopback, 0); $tcp.Start(); $port = $tcp.LocalEndpoint.Port; $tcp.Stop()
    $stall = Start-Process python -PassThru -WindowStyle Hidden -ArgumentList '-I', "`"$root\tools\stall_server.py`"", $port
    $l = Start-Copy @('title: scene state 0\b', 'Could not download regulations', 'could not download the mapping list') @("--ac4_regulations_url=http://127.0.0.1:$port/r", "--ac4_controller_db_url=http://127.0.0.1:$port/c") 60
    Set-Content "$work\start1.log" $l
    Result 'start 1: the player''s folder is "Armored Core 4" in Saved Games' ((At (Back $l) ('player data folder: ' + [regex]::Escape($mine) + '\s*$')) -ge 0) "$($l | Where-Object { $_ -match 'player data folder' })"
    Result 'start 1: its log is in logs\ there' ($l.Count -gt 50) "$($l.Count) lines"
    $toml = [IO.File]::ReadAllText("$mine\ac4.toml")
    Result 'start 1: the backslash paths in ac4.toml are repaired, and the log says so' ($toml -match [regex]::Escape("game_data_root = `"$($link -replace '\\', '/')`"") -and $toml -notmatch '\\' -and (At $l 'settings: rewrote backslash paths') -ge 0) $toml
    # (settings_list.txt: every setting as the game has it, written because this very file asks for it)
    $now = "$(Get-Content "$mine\settings_list.txt" -ErrorAction SilentlyContinue | Where-Object { $_ -match '\| game_data_root \|' })"
    Result 'start 1: and the settings in it are used' ($now -match [regex]::Escape("| now $($link -replace '\\', '/') |")) "the game has: $now"
    # (the two graphics settings the game adds to a file that does not name them, ac4_app.h)
    $graphics = @('clear_memory_page_state', 'd3d12_submit_on_primary_buffer_end')
    $list = @(Get-Content "$mine\settings_list.txt" -ErrorAction SilentlyContinue)
    $now = @($graphics | Where-Object { $toml -match "(?m)^$_ = false\s*$" -and @($list -match "\| $_ \|.*\| now false \|").Count })
    Result 'start 1: the two graphics settings that waste the card are added to it, off, and the game has them off' ($now.Count -eq 2) "right: $($now -join ', '); the game has: $($list -match ($graphics -join '|') -join ' / ')"
    $asked = At $l 'Downloading the complete archive'; $loaded = At $l 'game loaded the regulation file'; $ended = At $l 'Could not download regulations'; $title = At $l 'title: scene state 0\b'
    Result 'start 1: a network that never answers does not hold up the start: the game loads the disc''s regulations while the download waits' ($asked -ge 0 -and $loaded -gt $asked -and $ended -gt $loaded) "asked line $asked, loaded $loaded, given up $ended"
    $took = if ($asked -ge 0 -and $ended -ge 0) { ((Time-Of $l[$ended - 1]) - (Time-Of $l[$asked])).TotalSeconds } else { -1 }
    Result 'start 1: the download gives up after 5 s' ($took -ge 4.5 -and $took -le 6 -and $l[$ended] -match 'timed out') "after $took s: $(if ($ended -ge 0) { $l[$ended] })"
    Result 'start 1: the game goes on to PRESS START' ($title -ge 0) "$($l.Count) lines"
    # (what the same start uses without the test's folder: asked of Windows by the game, and here by the shell)
    $windows = (New-Object -ComObject Shell.Application).NameSpace('shell:SavedGames').Self.Path
    Result 'start 1: without the test''s folder it is "Armored Core 4" in Windows'' own Saved Games' ($windows -and (At (Back $l) ('player data folder: a test''s; without it: ' + [regex]::Escape("$windows\Armored Core 4") + '\s*$')) -ge 0) "Windows says $windows; the log: $($l | Where-Object { $_ -match 'without it' })"
    Result 'start 1: nothing half downloaded is left' (-not @(Get-ChildItem $mine -Recurse -File | Where-Object { $_.Name -match '\.download$|^regulation\.bin$|^gamecontrollerdb\.txt$' }).Count)
    Stop-Process -Id $stall.Id -Force; $stall = $null

    # --- 2: the real network ---
    # (one of them turned on again by the player: it stays on)
    [IO.File]::WriteAllText("$mine\ac4.toml", ($toml -replace '(?m)^clear_memory_page_state = false', 'clear_memory_page_state = true'))
    $l = Start-Copy @('title: scene state 0\b', 'regulations: now loading from|Could not download regulations', 'downloaded and installed the mapping list|could not download the mapping list') @('--ac4_regulations_timeout=60') 100
    Set-Content "$work\start2.log" $l
    $bin = "$mine\regulations\regulation.bin"
    Result 'start 2: the regulation file (1.00 to 1.60) is downloaded into the player''s folder' ((Test-Path $bin) -and (Get-FileHash $bin -Algorithm MD5).Hash -eq 'D1AB372E1DEBFD53952058D1FBAAD234') "$($l | Where-Object { $_ -match 'regulations: ' } | Select-Object -Last 2)"
    Result 'start 2: and swapped in while the game runs' ((At $l 'regulations: now loading from .*swapped in while running') -ge 0)
    Result 'start 2: the controller list is downloaded into the player''s folder' ((At $l 'controllers: downloaded and installed the mapping list') -ge 0 -and (Test-Path "$mine\gamecontrollerdb.txt")) "$($l | Where-Object { $_ -match 'controllers: .*list' } | Select-Object -Last 1)"
    Result 'start 2: nothing to repair in ac4.toml a second time' ((At $l 'settings: rewrote') -lt 0)
    $toml = [IO.File]::ReadAllText("$mine\ac4.toml"); $now = "$(Get-Content "$mine\settings_list.txt" -ErrorAction SilentlyContinue | Where-Object { $_ -match '\| clear_memory_page_state \|' })"
    Result 'start 2: a graphics setting the player turned on again stays on' ($toml -match '(?m)^clear_memory_page_state = true\s*$' -and @([regex]::Matches($toml, 'clear_memory_page_state')).Count -eq 1 -and $now -match '\| now true \|') "the game has: $now"
    [IO.File]::WriteAllText("$mine\ac4.toml", ($toml -replace '(?m)^clear_memory_page_state = true', 'clear_memory_page_state = false'))

    # --- 3: everything is there ---
    $l = Start-Copy @('title: scene state 0\b') @() 60
    $end = (Get-Date).AddSeconds(40)
    while ((At $l 'title: scene state 8\b') -lt 0 -and (Get-Date) -lt $end -and -not $script:p.HasExited) { Nav-Keys 'enter' | Out-Null; Start-Sleep -Milliseconds 800; $l = Lines }
    Set-Content "$work\start3.log" $l
    Result 'start 3: nothing is downloaded again' ((At $l 'already installed') -ge 0 -and (At $l 'Downloading') -lt 0)
    Result 'start 3: the game loads its regulations from the player''s folder' ((At (Back $l) ('regulations: loading from ' + [regex]::Escape($bin))) -ge 0 -and (At $l 'game loaded the regulation file .*-> 1') -ge 0)
    $map = [regex]::Match(($l -join "`n"), 'SDL GameControllerDB: loaded (\d+) mappings')
    $here = @(Get-Content "$mine\gamecontrollerdb.txt" -ErrorAction SilentlyContinue | Where-Object { $_ -match 'platform:Windows' }).Count
    Result 'start 3: the controllers get the button mappings of the downloaded list' ($map.Success -and $here -gt 100 -and [int]$map.Groups[1].Value -gt 100) "new to the game '$($map.Groups[1].Value)', the list has $here for Windows"
    Result 'start 3: START reaches the title menu' ((At $l 'title: scene state 8\b') -ge 0)
    Result 'start 3: without the question about a storage device' ((At $l 'title: skipping the storage device notice') -ge 0)

    # --- 4: with a save ---
    Nav-Stop; Start-Sleep -Milliseconds 800
    Copy-Item "$script:TestSeed\B13EBABE*" $mine -Recurse
    $slot2 = "$mine\B13EBABEBABEBABE\465307D6\00000001\GAMEDAT0001"
    $had = Test-Path $slot2
    $env:NAV_LOG = "$saved\start4.log"
    $said = & powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\menu_test.ps1" -Tag startup -KeepRunning -GameArgs "--ac4_test_saved_games=$($saved -replace '\\', '/'),--ac4_test_pad=$($slots[0]),--log_file=$($env:NAV_LOG -replace '\\', '/'),--log_level=debug,--ac4_log_state=true,--ac4_log_mouse_menu=true" 2>&1 | Out-String
    . "$root\tools\ac4_pad.ps1"
    Result 'start 4: LOAD GAME loads the save in the player''s folder (the mission menu is up)' (Ac4-WaitLog 'buttons: .*(^|\s)BC2@' 20) $said.Trim()
    Start-Sleep -Seconds 5   # (the mission menu takes no input for a few seconds after it appears)
    & powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\seq.ps1" -Steps 'go 1118,605 3500; go 210,162 2500' | Out-Null
    for ($i = 0; $i -lt 12 -and (Get-Content $env:NAV_LOG | Select-String 'state: list 23F0 row (\d+)' | Select-Object -Last 1).Matches.Groups[1].Value -ne '1'; $i++) { Nav-Keys 'down'; Start-Sleep -Milliseconds 700 }
    Nav-Keys 'space'; $null = Ac4-WaitFocus @('1') 8; Start-Sleep -Milliseconds 500; Nav-Keys 'space'
    $end = (Get-Date).AddSeconds(12); while (-not (Test-Path $slot2) -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 250 }
    Result 'start 4: SAVE GAME writes slot 2 there' (-not $had -and (Test-Path $slot2)) "highlight on $(Ac4-Focus)"
    # (B, until the SYSTEM menu is there again; then VIDEO OPTIONS with the pad)
    for ($i = 0; $i -lt 6 -and (Ac4-Focus) -notin '2328', '2400', '2401'; $i++) { Start-Sleep -Milliseconds 1200; Nav-Keys $(if ((Ac4-Focus) -in '1', '2') { 'space' } else { 'backspace' }) }
    Start-Sleep -Seconds 1; $null = Ac4-FocusTo '2401'; Nav-Keys 'space'; $null = Ac4-WaitFocus @('2410') 8; Start-Sleep -Milliseconds 700
    $null = Ac4-FocusTo '2415' 'down'; Nav-Keys 'right'; $fx = Ac4-WaitLog 'value 2415 FXAA\s*$' 5
    $null = Ac4-FocusTo '232F' 'up'; Nav-Keys 'space'
    $asks = Ac4-WaitLog 'a setting needs a restart; asking' 8; $null = Ac4-WaitFocus @('1', '2') 8; Start-Sleep -Milliseconds 700
    Result 'start 4: ANTI-ALIASING to FXAA and OK: the game asks whether to restart' ($fx -and $asks -and (Ac4-Focus) -in '1', '2') "FXAA: $fx, asked: $asks, highlight on $(Ac4-Focus)"
    Copy-Item $env:NAV_LOG "$work\start4.log"; Keep-Log $env:NAV_LOG "${env:NAV_COPY}_before_restart" -Copy2
    $old = Nav-Game; $null = $old.Handle; $null = Ac4-FocusTo '1' 'left' 3; Nav-Keys 'space'
    $gone = $old.WaitForExit(20000); $new = $null; $end = (Get-Date).AddSeconds(30); while (-not $new -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 300; $new = Nav-Game }
    if ($new) { Keep-Log $env:NAV_LOG "${env:NAV_COPY}_restarted" $new.Id; Nav-Mute $new.Id; Nav-PlaceOnce $new.Id }
    Result 'start 4: OK closes it in order (exit code 0), and it starts again by itself' ($gone -and $old.ExitCode -eq 0 -and $new -and $new.Id -ne $old.Id) "closed: $gone, exit code $(if ($gone) { $old.ExitCode }), again: $([bool]$new)"
    $why = Ac4-PassTitle 90
    Result 'and it is at the title menu again, with FXAA kept' (-not $why -and (Get-Content "$mine\ac4.toml" -Raw) -match '(?m)^swap_post_effect\s*=\s*"fxaa"') "$why; $(Get-Content "$mine\ac4.toml" | Where-Object { $_ -match 'swap_post' })"

    # --- 5: QUIT TO DESKTOP ---
    Nav-Stop; Start-Sleep -Milliseconds 800
    $env:NAV_LOG = "$saved\start5.log"; $script:Ac4Log = $env:NAV_LOG
    & powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\menu_test.ps1" -Tag startup -KeepRunning -GameArgs "--ac4_test_saved_games=$($saved -replace '\\', '/'),--ac4_test_pad=$($slots[0]),--log_file=$($env:NAV_LOG -replace '\\', '/'),--log_level=debug,--ac4_log_state=true,--ac4_log_mouse_menu=true" 2>&1 | Out-Null
    $null = Ac4-WaitLog 'buttons: .*(^|\s)BC2@' 20; Start-Sleep -Seconds 5
    & powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\seq.ps1" -Steps 'go 1118,605 3500' | Out-Null
    $null = Ac4-FocusTo '2400'; Nav-Keys 'space'; $asks = Ac4-WaitLog 'QUIT TO DESKTOP selected; asking' 8; $null = Ac4-WaitFocus @('1', '2') 8; Start-Sleep -Milliseconds 700
    Result 'start 5: QUIT TO DESKTOP asks first' ($asks -and (Ac4-Focus) -in '1', '2') "asked: $asks, highlight on $(Ac4-Focus)"
    $old = Nav-Game; if ($old) { $null = $old.Handle; $null = Ac4-FocusTo '1' 'left' 3; Nav-Keys 'space'; $gone = $old.WaitForExit(20000) } else { $gone = $false }
    Result 'start 5: OK closes the game, in order (exit code 0)' ($old -and $gone -and $old.ExitCode -eq 0) "closed: $gone, exit code $(if ($gone) { $old.ExitCode })"
    Copy-Item $env:NAV_LOG "$work\start5.log"
    Result 'and nothing goes to Documents\ac4, the folder of the first versions' (-not (Test-Path (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'ac4')))
    Result 'no start had the "bad protection bits" memory error' (-not @(1..5 | Where-Object { Select-String -LiteralPath "$work\start$_.log" -SimpleMatch 'bad protection bits' -Quiet }).Count)
    Nav-Stop; Start-Sleep -Milliseconds 800
    # (the menus' pictures the port changes: the title strip that says ONLINE, tests\title_strip_check.py)
    $o = @(& python -I "$root\tests\title_strip_check.py" "$root\game\bind\us\lang\us\menu" "$mine\cache\title_cache\bind\us\lang\us\menu" 2>&1 | ForEach-Object { "$_" }); $o
    $script:n += @($o -match '^(PASS|FAIL)').Count; $script:fails += @($o -match '^FAIL').Count
    Result 'the menus'' cache is in the player''s folder' ((Test-Path "$mine\cache\title_cache") -and @(Get-ChildItem "$mine\cache" -Recurse -File).Count -gt 0) "$((Get-ChildItem $mine | ForEach-Object Name) -join ', ')"
    Result 'the game''s folder and the program''s are as they were' ((Look) -eq $before)
    Result 'the disc''s regulation file is still the disc''s (1.00)' ([Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes("$root\game\param\regulation.bin")[4..10]) -eq 'ver100x')
} finally {
    Nav-Stop; Nav-PadsStop
    if ($stall) { Stop-Process -Id $stall.Id -Force -ErrorAction SilentlyContinue }
    if (Test-Path $link) { [IO.Directory]::Delete($link) }   # (the link alone: what it points to stays)
}
if ($script:n -ne $Declared) { "this run gave $($script:n) results, but the script declares $Declared"; exit 1000 }
exit $script:fails
