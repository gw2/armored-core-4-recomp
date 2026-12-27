# ONLINE > TRADE between two copies, through the real menus and the matchmaking server: copy 1 opens a trade and waits in the game's trade
# screen, copy 2 finds it in TRADE's list and joins it. Each offers a schematic, both press OK, and each copy must have saved what the other
# offered (its log counts the pilot's schematics and images before and after). Then a match's lobby: TRADE there, the other pilot chosen, the
# invitation accepted, a second schematic each, and both are back in the lobby, still in the match. The port copy 1 hosts on is taken by
# this test all along (one of its own, not the usual 5003, which the match beside it may host on and leave at any time): the trade and the match have to be on a free port, by themselves, and the other copy has to come in all the same.
#
#   powershell -File tools\run_tests.ps1 -Trade        (this file is run by it)
#   ... -Count   prints how many results it gives, and runs nothing
param([string]$Server = 'acmp.duckdns.org', [switch]$Count, [int]$Worker = 0, [int]$CopyPid = 0)
$Declared = 17
if ($Count) { $Declared; exit 0 }
$root = Split-Path $PSScriptRoot -Parent
$exe = "$root\ac4\out\build\win-amd64-relwithdebinfo\ac4.exe"
function Log-Of([int]$n) { "$env:USERPROFILE\ac4_trade$n.log" }
function Use-Copy([int]$n, [int]$id) { $env:NAV_PID = "$id"; $env:NAV_PAD = "$n"; $env:NAV_LOG = (Log-Of $n); $script:Ac4Log = $env:NAV_LOG; $script:who = "copy $n" }
function Go([string]$Id, [string[]]$Then = @(), [int]$Seconds = 20, [string]$Key = 'down') {
    if ($Id -and -not (Ac4-FocusTo $Id $Key)) { throw "$($script:who): could not reach $Id (highlight on $(Ac4-Focus))" }
    Nav-Keys 'space'
    if ($Then -and -not (Ac4-WaitFocus $Then $Seconds)) { throw "$($script:who): after $Id the highlight is on $(Ac4-Focus), not on $Then" }
    Start-Sleep -Milliseconds 700
}
if ($Worker) {   # --- one copy's way to the ONLINE menu, both at the same time
    Use-Copy $Worker $CopyPid
    . "$root\tools\ac4_pad.ps1"; Nav-PadConnect
    try {
        $why = Ac4-PassTitle; if ($why) { throw $why }
        if (-not (Ac4-TitleTo '1F6')) { throw "MULTIPLAYER could not be highlighted on the title menu ($(Ac4-Title))" }
        Nav-Keys 'space'
        for ($i = 0; $i -lt 40; $i++) { $last = Select-String -Path $env:NAV_LOG -Pattern 'state: top=' | Select-Object -Last 1; if ($last -and $last.Line -match 'top_vtable=82047908') { break }; Start-Sleep -Milliseconds 250 }
        Start-Sleep -Milliseconds 500
        Go '' @('23F0') 15                                                                                  # "Load game progress data?" YES
        for ($i = 0; $i -lt 8 -and (Ac4-Focus) -ne '1B58'; $i++) { Nav-Keys 'space'; Start-Sleep -Milliseconds 2500 }   # the save, OK, OK
        if ((Ac4-Focus) -ne '1B58') { throw "MULTIPLAYER did not come up (highlight on $(Ac4-Focus))" }
        Start-Sleep -Seconds 1
        Go '1B58' @('1B6C', '1B6D')
        "copy ${Worker}: at the ONLINE menu"; exit 0
    } catch { "copy ${Worker}: $_"; exit 1 }
}
$script:results = 0; $script:fails = 0
function Result([string]$name, [bool]$ok, [string]$why = '') { $script:results++; if ($ok) { "PASS  $name" } else { $script:fails++; "FAIL  $name$(if ($why) { " : $why" })" } }
. "$root\tools\ac4_pad.ps1"
. "$root\tools\pair.ps1"; $team = @{ 1 = (Pair-Teams)[0]; 2 = (Pair-Teams)[1] }   # (which of the two matches that can be up at once this is: its addresses, and its two of the kept pilots Team1 to 4)
$dirs = @{}; foreach ($n in 1, 2) { $dirs[$n] = Test-Build (Split-Path $exe) -Copy $n }   # (tests run each copy from a fixed folder: tools\test_build.ps1)
$all = 1, 2; $id = @{}
$gives = @{ 1 = 'FROM ONE', 'ONE AGAIN'; 2 = 'FROM TWO', 'TWO AGAIN' }   # (the schematics each copy trades: from the menu, from the lobby)
$work = "$root\work\trade"; New-Item -ItemType Directory -Force $work | Out-Null
# The trades the server lists, for anybody who asks (as the hostile client's kept pilot, work\hostile_pilots.json).
function On-List([string]$version) {
    $m = Select-String -LiteralPath (Log-Of 1) -Pattern 'matchmaking: listed as (\w+) on' | Select-Object -Last 1; if (-not $m) { return }
    $key = (Get-Content "$root\work\hostile_pilots.json" -Raw | ConvertFrom-Json)."${Server}:443".HostileOne
    Invoke-RestMethod -Uri "https://$Server/v1/matches?version=$version" -Headers @{ 'X-Key' = $key } -TimeoutSec 15 | ForEach-Object { $_ } | Where-Object { $_.id -eq $m.Matches[0].Groups[1].Value } }
# TRADE pressed on the ONLINE menu, the form filled in: TRADE's list is there.
function Open-Trades([int]$n) { Use-Copy $n $id[$n]; Go '1B6E'; Ac4-Form 'connect' $Server | Out-Host; if (-not (Ac4-WaitLog 'matchmaking: \d+ trades listed' 20)) { throw "copy ${n}: no list of trades ($(Ac4-Overlay))" }; Start-Sleep -Milliseconds 1200 }
# Takes a UDP port, as another program on this PC would, before a copy hosts on it: with a server set the game has to host on a free one by itself.
function Take-Port([int]$port) {
    $s = New-Object Net.Sockets.Socket ([Net.Sockets.AddressFamily]::InterNetwork), ([Net.Sockets.SocketType]::Dgram), ([Net.Sockets.ProtocolType]::Udp)
    $s.ExclusiveAddressUse = $true
    $s.Bind((New-Object Net.IPEndPoint ([Net.IPAddress]::Any), $port)); "  port $port is taken by this test" | Write-Host
    $s
}
# Copy 1 hosts on another port than the taken one: what the game wrote of it since line $from of its log.
function Free-Port([string]$what, [int]$from) {
    $new = @(Get-Content (Log-Of 1) | Select-Object -Skip $from); $m = @($new | Select-String "\[tunnel\] port $port is taken: hosting on the free port (\d+)")[-1]; $h = @($new | Select-String "online: $what on port (\d+)")[-1]
    $free = if ($m) { $m.Matches[0].Groups[1].Value } else { '' }; Result "${what}: the port is taken, and the game takes a free one" ($free -and $h -and [int]$free -ne $port -and $h.Matches[0].Groups[1].Value -eq $free) "$($m.Line) / $($h.Line)"
}
function Lines-Of([int]$n, [string]$pattern) { @(Select-String -LiteralPath (Log-Of $n) -Pattern $pattern) }
# Both in the trade screen with a partner: each offers its schematic $k (A on the first slot, SCHEMATICS, A on the k-th of the list), then OK on both.
function Trade-Schematics([int]$k) {
    $from = if ($k) { ', from the lobby' } else { '' }; $before = @{}; foreach ($n in $all) { $before[$n] = (Lines-Of $n 'trade: saved:').Count }
    foreach ($n in $all) {
        $o = 3 - $n; Use-Copy $n $id[$n]; $offer = "trade: the partner offers a schematic in slot 0: $($gives[$n][$k])"
        # (short messages come and go over the screen at first, and take a press: wait until none has been up for a second and a half)
        $end = (Get-Date).AddSeconds(15); $since = Get-Date; while ((Get-Date) -lt $end -and ((Get-Date) - $since).TotalMilliseconds -lt 1500) { if ((Ac4-Focus) -ne '1BF2') { $since = Get-Date }; Start-Sleep -Milliseconds 100 }
        Go '1BF2' @('1BF9') 10; Go '1BF9'; Start-Sleep -Seconds 2; "  copy $n in the list: highlight on $(Ac4-Focus)"
        for ($i = 0; $i -lt $k; $i++) { Nav-Keys 'down'; Start-Sleep -Milliseconds 600 }
        Nav-Shot "trade\3_choose$n$k" | Out-Null
        for ($i = 0; $i -lt 3 -and -not (Lines-Of $o $offer).Count; $i++) { Nav-Keys 'space'; $end = (Get-Date).AddSeconds(6); while (-not (Lines-Of $o $offer).Count -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 200 } }
        Result "copy $n offers a schematic, and copy $o gets its name$from" ([bool](Lines-Of $o $offer).Count) "highlight on $(Ac4-Focus)"
    }
    # (OK on both; "Proceed with this trade?" YES)
    foreach ($n in $all) { Use-Copy $n $id[$n]; Go '1BF6'; Start-Sleep -Milliseconds 1500; "  copy $n after OK: highlight on $(Ac4-Focus)"; Nav-Shot "trade\5_ok$n$k" | Out-Null
        if ((Ac4-Focus) -in '2', '7') { Nav-Keys 'left'; Start-Sleep -Milliseconds 500 }; if ((Ac4-Focus) -in '1', '6') { Nav-Keys 'space'; Start-Sleep -Milliseconds 800 } }
    $saved = @{}; $end = (Get-Date).AddSeconds(20)
    foreach ($n in $all) {
        while ((Lines-Of $n 'trade: saved:').Count -le $before[$n] -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 200 }
        if ((Lines-Of $n 'trade: saved:').Count -gt $before[$n]) { $saved[$n] = "$((Lines-Of $n 'trade: received (.*)')[-1].Matches[0].Value); $((Lines-Of $n 'trade: saved: .*')[-1].Matches[0].Value)" }; "  copy ${n}: $($saved[$n])"
    }
    $good = $true; foreach ($n in $all) { if ($saved[$n] -notmatch "the schematic $($gives[3 - $n][$k]);.*had (\d+) schematics, (\d+) images, now (\d+) schematics, (\d+) images" -or [int]$Matches[3] -ne [int]$Matches[1] + 1 -or $Matches[4] -ne $Matches[2]) { $good = $false } }
    Result "both have what the other offered: one schematic more$from" $good "copy 1: $($saved[1]); copy 2: $($saved[2])"
    Start-Sleep -Seconds 3
    foreach ($n in $all) { Use-Copy $n $id[$n]; Nav-Shot "trade\6_after$n$k" | Out-Null; "  copy $n after the trade: highlight on $(Ac4-Focus)" }
}
$port = 5040 + $PairNo; $form = "$env:USERPROFILE\ac4_team_online\$($team[1])\online.txt"; $was = if (Test-Path $form) { [IO.File]::ReadAllText($form) }   # (what the host form keeps: the port, the server)
try {
    New-Item -ItemType Directory -Force (Split-Path $form) | Out-Null; Set-Content $form "port=$port`nserver=$Server" -Encoding ascii
    $slots = @(Nav-PadsStart 2)
    foreach ($n in $all) {
        $dir = Nav-TestData -Copy "trade$n"; Remove-Item (Log-Of $n) -ErrorAction SilentlyContinue
        # (the test save's first two schematics under names of the copy's own, 24 letters from the 8th byte on, 0x1EB0 bytes each: a schematic the
        # other pilot has already is not saved)
        $file = "$dir\B13EBABEBABEBABE\465307D6\00000001\ASSMBLY0000\DESDOC.DAT"; $bytes = [IO.File]::ReadAllBytes($file)
        foreach ($k in 0, 1) { $at = 8 + 0x1EB0 * $k; [Array]::Clear($bytes, $at, 48); $letters = [Text.Encoding]::BigEndianUnicode.GetBytes($gives[$n][$k]); [Array]::Copy($letters, 0, $bytes, $at, $letters.Length) }
        [IO.File]::WriteAllBytes($file, $bytes)
        New-Item -ItemType Directory -Force "$root\work\input_trade$n", "$env:USERPROFILE\ac4_team_online\$($team[$n])" | Out-Null
        Start-Turn   # (never two in the same moment: tools\test_build.ps1)
        $p = Start-Process "$($dirs[$n])\ac4.exe" -WorkingDirectory $dirs[$n] -PassThru -ArgumentList '--fullscreen=false', '--window_width=1152', '--window_height=648', '--video_mode_width=1280', '--video_mode_height=720', '--log_level=debug',
            '--gpu_plugin=xenos', '--input_backend=xinput', '--mnk_mode=false', '--ac4_log_net=true', '--ac4_log_state=true', '--ac4_log_mouse_menu=true', "--ac4_net_ip=$(Pair-Ip $n)",
            "--user_data_root=$($dir -replace '\\', '/')", "--log_file=$((Log-Of $n) -replace '\\', '/')", "--ac4_test_pad=$($slots[$n - 1])", "--ac4_test_input=`"$("$root\work\input_trade$n" -replace '\\', '/')`"",
            "--ac4_online_name=Team$($team[$n])", "--ac4_online_dir=$($env:USERPROFILE -replace '\\', '/')/ac4_team_online/$($team[$n])"   # (the kept pilots of the team test)
        $id[$n] = $p.Id; Keep-Log (Log-Of $n) "trade$n" $p.Id   # (a failed test's logs are kept: tools\keep_logs.ps1)
    }
    Nav-MultiLayout $id[1], $id[2]; Nav-Mute $id[1], $id[2]
    $run = @(foreach ($n in $all) { $w = Start-Process powershell -PassThru -WindowStyle Hidden -RedirectStandardOutput "$work\boot$n.txt" -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Worker', $n, '-CopyPid', $id[$n]; $null = $w.Handle; $w })
    $run | Wait-Process -Timeout 150 -ErrorAction SilentlyContinue
    foreach ($n in $all) { Get-Content "$work\boot$n.txt" | ForEach-Object { "  $_" } }
    Result 'both copies reach the ONLINE menu' (-not @($run | Where-Object { -not $_.HasExited -or $_.ExitCode }).Count)

    # --- copy 1 opens a trade ---
    $taken = Take-Port $port; $from = @(Get-Content (Log-Of 1)).Count
    Open-Trades 1
    Nav-Keys 'space'
    $there = Ac4-WaitLog 'went to the trade screen' 20
    $listed = $there -and (Ac4-WaitLog 'matchmaking: listed as \w+ on .*, a trade for 2 players' 25)
    Result 'OPEN YOUR OWN TRADE brings the game''s trade screen, and the trade is on the server''s list' $listed "highlight on $(Ac4-Focus)"
    Free-Port 'opening a trade' $from
    $t = On-List '5-trade'; $m = On-List '5'
    Result 'the server lists it among the trades, not among the matches' ($t -and $t.players -eq 1 -and $t.max_players -eq 2 -and -not $m) "trades: $($t | ConvertTo-Json -Compress); matches: $($m | ConvertTo-Json -Compress)"
    Nav-Shot 'trade\1_waiting' | Out-Null

    # --- copy 2 joins it ---
    Open-Trades 2
    Nav-Keys 'down'; Start-Sleep -Milliseconds 400; Nav-Keys 'space'
    $met = $true; foreach ($n in $all) { Use-Copy $n $id[$n]; if (-not (Ac4-WaitLog 'trade: a partner came' 45)) { $met = $false; "  copy ${n}: no partner (highlight on $(Ac4-Focus))" } }
    Result 'the other copy finds it, and both are in the trade screen with a partner' $met
    if (-not $met) { throw 'no trade to go on with' }
    foreach ($n in $all) { Use-Copy $n $id[$n]; Nav-Shot "trade\2_met$n" | Out-Null; "  copy ${n}: highlight on $(Ac4-Focus)" }
    $end = (Get-Date).AddSeconds(10); while ((On-List '5-trade') -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 500 }
    Result 'the list offers the trade to nobody else' (-not (On-List '5-trade'))

    Trade-Schematics 0

    # --- and back in the menus ---
    $back = $true
    foreach ($n in $all) { Use-Copy $n $id[$n]; $end = (Get-Date).AddSeconds(30); while ((Ac4-Focus) -notin '1B58', '1B59', '1B6C', '1B6D', '1B6E' -and (Get-Date) -lt $end) { Nav-Keys 'space'; Start-Sleep -Seconds 1; "  copy ${n}: highlight on $(Ac4-Focus)" }; if ((Ac4-Focus) -notin '1B58', '1B59', '1B6C', '1B6D', '1B6E') { $back = $false } }
    Result 'after it both are back in the MULTIPLAYER menus' $back
    if (-not $back) { throw 'not in the menus' }

    # --- a match's lobby: copy 1 hosts, copy 2 comes by CUSTOM MATCH ---
    foreach ($n in $all) { Use-Copy $n $id[$n]; Start-Sleep -Milliseconds 800; if ((Ac4-Focus) -in '1B58', '1B59', '1B5B') { Go '1B58' @('1B6C', '1B6D', '1B6E') }; $null = Ac4-FocusTo '1B6D' 'up'; Go '1B6D' @('1B7A', '1B76', '1B77') }
    $from = @(Get-Content (Log-Of 1)).Count
    Room-Turn   # (until copy 2 is in: the other match does not host and search meanwhile)
    Use-Copy 1 $id[1]; Go '1B77'; Ac4-Form 'host' $Server | Out-Host; if (-not (Ac4-WaitFocus @('1B81', '1B84') 30)) { throw "copy 1: after the form the highlight is on $(Ac4-Focus)" }
    Go '1B84' @('1B8A') 30; $null = Ac4-WaitLog 'matchmaking: listed as \w+ on .*, for 2 players' 20
    Free-Port 'hosting' $from
    Use-Copy 2 $id[2]; Go '1B76'; Ac4-Form 'connect' $Server | Out-Host; if (-not (Ac4-WaitLog 'matchmaking: \d+ matches listed' 20)) { throw 'copy 2: no list of matches' }
    Start-Sleep -Milliseconds 1200; Ac4-TakeRoom $Server (Log-Of 1) "$env:USERPROFILE\ac4_team_online\$($team[2])\online_key.txt"
    if (-not (Ac4-WaitFocus @('1B8A') 45)) { throw "copy 2: not in the lobby (highlight on $(Ac4-Focus))" }
    Room-Done
    Start-Sleep -Seconds 2
    # --- TRADE there: copy 1 chooses the other pilot, who is asked, and says YES ---
    $came = @{}; foreach ($n in $all) { $came[$n] = (Lines-Of $n 'trade: connected').Count }
    Use-Copy 1 $id[1]; Go '1B8D'; Start-Sleep -Milliseconds 1500; Nav-Keys 'down'; Start-Sleep -Milliseconds 800; "  copy 1 after TRADE and down (from himself to the other pilot): highlight on $(Ac4-Focus)"; Nav-Shot 'trade\7_lobby1' | Out-Null
    Nav-Keys 'space'; Start-Sleep -Milliseconds 1500; "  copy 1 after A: highlight on $(Ac4-Focus)"; Nav-Shot 'trade\7_asks1' | Out-Null
    Use-Copy 2 $id[2]; $asked = Ac4-WaitFocus @('1', '2', '6', '7') 15; "  copy 2: highlight on $(Ac4-Focus)"; Nav-Shot 'trade\7_asked2' | Out-Null
    Result 'TRADE in the lobby asks the pilot chosen there' $asked "copy 2: highlight on $(Ac4-Focus)"
    Start-Sleep -Milliseconds 500; if ((Ac4-Focus) -in '2', '7') { Nav-Keys 'left'; Start-Sleep -Milliseconds 500 }; Nav-Keys 'space'
    $met = $true; $end = (Get-Date).AddSeconds(30)
    foreach ($n in $all) { while ((Lines-Of $n 'trade: connected').Count -le $came[$n] -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 200 }; if ((Lines-Of $n 'trade: connected').Count -le $came[$n]) { $met = $false }; Use-Copy $n $id[$n]; Nav-Shot "trade\8_met$n" | Out-Null; "  copy ${n}: highlight on $(Ac4-Focus)" }
    Result 'YES brings both to the trade screen' $met
    if (-not $met) { throw 'no trade from the lobby' }
    Trade-Schematics 1
    $lobby = '1B8A', '1B8D', '1B90', '1B91', '1B94'; $back = $true
    foreach ($n in $all) { Use-Copy $n $id[$n]; $end = (Get-Date).AddSeconds(20); while ((Ac4-Focus) -notin $lobby -and (Get-Date) -lt $end) { if ((Ac4-Focus) -in '1', '6') { Nav-Keys 'space' }; Start-Sleep -Seconds 1; "  copy ${n}: highlight on $(Ac4-Focus)" }; Nav-Shot "trade\9_back$n" | Out-Null; if ((Ac4-Focus) -notin $lobby) { $back = $false } }
    $crash = @($all | Where-Object { -not (Get-Process -Id $id[$_] -ErrorAction SilentlyContinue) -or (Select-String -LiteralPath (Log-Of $_) -Pattern '\[ac4\] crash:' -Quiet) })
    Result 'after it both are back in the lobby, and neither copy closed or crashed' ($back -and -not $crash.Count)
} catch { "stopped: $_"; foreach ($n in $all) { if ($id[$n]) { Use-Copy $n $id[$n]; Nav-Shot "trade\stuck$n" | Out-Null } } } finally {
    if ($taken) { $taken.Close() }
    Room-Done
    foreach ($n in $all) { if ($id[$n]) { Stop-Process -Id $id[$n] -Force -ErrorAction SilentlyContinue }; Copy-Item (Log-Of $n) "$work\copy$n.log" -ErrorAction SilentlyContinue }
    if ($null -ne $was) { [IO.File]::WriteAllText($form, $was) } else { Remove-Item $form -ErrorAction SilentlyContinue }   # (the copies are gone and write it no more)
    Nav-PadsStop
}
if ($script:results -ne $Declared) { "this run gave $($script:results) results, but the script declares $Declared"; exit 1000 }
exit $script:fails
