# SYSTEM LINK with more than two players, as that many PCs on one LAN: three or four copies on the test LAN adapter, each with its own address
# (10.250.0.1 to .4), its own controller, its own copy of the test save and its own window spot. The first creates a TEAM MATCH 4 through the real
# menus, the others find it by the game's own broadcast and enter; the host picks the map where pilots who walk forward meet and the shortest time; all READY,
# and the host presses START (with three the game asks "Not all members are present yet. Begin match with these members?": OK). Then they fight, to the
# match's end, and every copy must tell the same match.
#
# -Online: the same through ONLINE and the matchmaking server: the first copy's CREATE MATCH puts the match on the server's list as its lobby comes up, for as
# many players as its RULES are for; the others choose it in CUSTOM MATCH. The server is asked too: how many places the match has there, that nobody
# is offered it once it is full or begun, that a player who leaves the lobby frees the place for the next one, and that it is offered again when the
# host is back in the lobby.
# -Rules 8: TEAM MATCH 8 (begun with four: this PC has room for four copies).
#
#   powershell -File tools\run_tests.ps1 -TeamMatch        (this file is run by it: SYSTEM LINK with three copies and with four; ONLINE with three, with
#                                                           four, and with four in a TEAM MATCH 8)
#   ... -Players 3|4 [-Online] -Count   prints how many results it gives, and runs nothing
param([ValidateRange(3, 4)][int]$Players = 4, [switch]$Online, [ValidateSet(4, 8)][int]$Rules = 4, [string]$Server = 'acmp.duckdns.org', [switch]$Count, [int]$Worker = 0, [int]$CopyPid = 0)
$Declared = if ($Online) { 17 } else { 10 }
if ($Count) { $Declared; exit 0 }
$root = Split-Path $PSScriptRoot -Parent
$exe = "$root\ac4\out\build\win-amd64-relwithdebinfo\ac4.exe"
function Log-Of([int]$n) { "$env:USERPROFILE\ac4_team$n.log" }
# Everything pressed from here on goes to copy $n.
function Use-Copy([int]$n, [int]$id) { $env:NAV_PID = "$id"; $env:NAV_PAD = "$n"; $env:NAV_LOG = (Log-Of $n); $script:who = "copy $n" }
function Go([string]$Id, [string[]]$Then = @(), [int]$Seconds = 20, [string]$Key = 'down') {
    if ($Id -and -not (Ac4-FocusTo $Id $Key)) { throw "$($script:who): could not reach $Id (highlight on $(Ac4-Focus))" }
    Nav-Keys 'space'
    if ($Id -and $Then -and -not (Ac4-WaitFocus $Then 6) -and (Ac4-Focus) -eq $Id) { Ac4-Note RETRY "$($script:who): A on $Id did nothing in 6 s: pressed again"; Nav-Keys 'space' }
    if ($Then -and -not (Ac4-WaitFocus $Then $Seconds)) { throw "$($script:who): after $Id the highlight is on $(Ac4-Focus), not on $Then" }
    Start-Sleep -Milliseconds 700
}
if ($Worker) {   # --- one copy's way to the SYSTEM LINK page, all copies at the same time, each in a PowerShell of its own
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
        if ($Online) { Go '1B58' @('1B6C', '1B6D'); Go '1B6D' @('1B7A', '1B76', '1B77'); "copy ${Worker}: at PLAYER MATCH"; exit 0 }
        Go '1B59' @('1B78', '1B79')
        "copy ${Worker}: at SYSTEM LINK"; exit 0
    } catch { "copy ${Worker}: $_"; exit 1 }
}
$script:results = 0; $script:fails = 0
function Result([string]$name, [bool]$ok, [string]$why = '') { $script:results++; if ($ok) { "PASS  $name" } else { $script:fails++; "FAIL  $name$(if ($why) { " : $why" })" } }
. "$root\tools\ac4_pad.ps1"
$exe = "$(Test-Build (Split-Path $exe))\ac4.exe"   # (tests run it from a fixed folder: tools\test_build.ps1)
$all = 1..$Players; $id = @{}
$tag = "p$Players$(if ($Online) { "_online_$Rules" })"
# The match as the server's list has it now, for anybody who asks (as the hostile client's kept pilot, work\hostile_pilots.json): its line, or nothing.
function On-List { $m = Select-String -LiteralPath (Log-Of 1) -Pattern 'matchmaking: listed as (\w+) on' | Select-Object -Last 1; if (-not $m) { return }
    $key = (Get-Content "$root\work\hostile_pilots.json" -Raw | ConvertFrom-Json)."${Server}:443".HostileOne
    Invoke-RestMethod -Uri "https://$Server/v1/matches?version=5" -Headers @{ 'X-Key' = $key } -TimeoutSec 15 | ForEach-Object { $_ } | Where-Object { $_.id -eq $m.Matches[0].Groups[1].Value } }
$work = "$root\work\team"; New-Item -ItemType Directory -Force $work | Out-Null
try {
    $slots = @(Nav-PadsStart $Players)
    foreach ($n in $all) {
        $dir = Nav-TestData -Copy "team$n"; Remove-Item (Log-Of $n) -ErrorAction SilentlyContinue
        New-Item -ItemType Directory -Force "$root\work\input_team$n" | Out-Null
        Start-Turn   # (never two in the same moment: tools\test_build.ps1)
        $p = Start-Process $exe -WorkingDirectory (Split-Path $exe) -PassThru -ArgumentList (@('--fullscreen=false', '--window_width=1152', '--window_height=648', '--video_mode_width=1280', '--video_mode_height=720', '--log_level=debug',
            '--gpu_plugin=xenos', '--input_backend=xinput', '--mnk_mode=false', '--ac4_log_net=true', '--ac4_log_state=true', '--ac4_log_mouse_menu=true', "--ac4_net_ip=$(if ($Online) { "127.0.0.$n" } else { "10.250.0.$n" })",
            "--user_data_root=$($dir -replace '\\', '/')", "--log_file=$((Log-Of $n) -replace '\\', '/')", "--ac4_test_pad=$($slots[$n - 1])", "--ac4_test_input=`"$("$root\work\input_team$n" -replace '\\', '/')`"") + $(if ($Online) {
            # (each copy its own pilot on the server, signed up once and kept: Team1 to Team4)
            New-Item -ItemType Directory -Force "$env:USERPROFILE\ac4_team_online\$n" | Out-Null
            "--ac4_online_name=Team$n", "--ac4_online_dir=$($env:USERPROFILE -replace '\\', '/')/ac4_team_online/$n" }) + @(Nav-GameArgs $n))   # (run_tests.ps1 -GameArgs)
        $id[$n] = $p.Id; Keep-Log (Log-Of $n) "team$n" $p.Id   # (a failed test's logs are kept: tools\keep_logs.ps1)
    }
    foreach ($n in $all) { Nav-Mute $id[$n]; $h = Nav-WindowOf $id[$n]; $at = Nav-Place ($n - 1); if ($at) { Nav-PlaceVisible $h $at[0] $at[1] | Out-Null } }
    $run = @(foreach ($n in $all) { $w = Start-Process powershell -PassThru -WindowStyle Hidden -RedirectStandardOutput "$work\boot$n.txt" -ArgumentList (@('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Players', $Players, '-Worker', $n, '-CopyPid', $id[$n]) + $(if ($Online) { '-Online' })); $null = $w.Handle; $w })
    $run | Wait-Process -Timeout 150 -ErrorAction SilentlyContinue
    foreach ($n in $all) { Get-Content "$work\boot$n.txt" | ForEach-Object { "  $_" } }
    Result "all $Players copies reach $(if ($Online) { 'ONLINE, PLAYER MATCH' } else { 'SYSTEM LINK' })" (-not @($run | Where-Object { -not $_.HasExited -or $_.ExitCode }).Count)
    # --- the host: CREATE MATCH, RULES to TEAM MATCH 4, OK ---
    Use-Copy 1 $id[1]; $script:Ac4Log = Log-Of 1
    if ($Online) { Go '1B77'; Ac4-Form 'host' $Server; if (-not (Ac4-WaitFocus @('1B81', '1B84') 30)) { throw "copy 1: after the form the highlight is on $(Ac4-Focus)" } } else { Go '1B79' @('1B81', '1B84') 30 }
    "  CREATE MATCH: $(Get-Content (Log-Of 1) | Select-String 'buttons: ' | Select-Object -Last 1 | ForEach-Object { $_.Line -replace '^.*buttons: ', '' })"
    $chosen = ''
    foreach ($row in '1B81', '1B82', '1B83') {
        if (-not (Ac4-FocusTo $row 'down' 6)) { continue }
        for ($i = 0; $i -lt 6 -and $chosen -notmatch "TEAM MATCH $Rules"; $i++) { Nav-Keys 'right'; Start-Sleep -Milliseconds 700; $chosen = "$(Get-Content (Log-Of 1) | Select-String "state: value $row (.*)$" | Select-Object -Last 1 | ForEach-Object { $_.Matches[0].Groups[1].Value })"; "  row ${row}: '$chosen'" }
        if ($chosen -match "TEAM MATCH $Rules") { break }
    }
    Result "the host sets RULES to TEAM MATCH $Rules" ($chosen -match "TEAM MATCH $Rules") "it says '$chosen'"
    Go '1B84' @('1B8A') 30
    if ($Online) {
        $null = Ac4-WaitLog 'matchmaking: listed as' 20; $on = On-List
        Result "the match is on the server's list for $Rules players" ($on -and $on.max_players -eq $Rules -and $on.players -eq 1) "the list has: $($on | ConvertTo-Json -Compress)"
    }
    # --- the others enter, one after the other ---
    function Enter-Match([int]$n) {
        Use-Copy $n $id[$n]; $script:Ac4Log = Log-Of $n
        if (-not $Online) { Go '1B78' @('1B8A') 45; return }
        $lists = @(Select-String -LiteralPath (Log-Of $n) -Pattern 'matchmaking: (\d+) matches listed').Count
        Go '1B76'; Ac4-Form 'connect' $Server | Out-Host; $end = (Get-Date).AddSeconds(20)
        do { $m = @(Select-String -LiteralPath (Log-Of $n) -Pattern 'matchmaking: (\d+) matches listed'); if ($m.Count -gt $lists) { break }; Start-Sleep -Milliseconds 200 } while ((Get-Date) -lt $end)
        if ($m.Count -le $lists) { throw "copy ${n}: no list of matches" }
        if ($m[-1].Matches[0].Groups[1].Value -ne '1') { throw "copy ${n}: other matches are on the server's list now" }
        Start-Sleep -Milliseconds 1200; Nav-Keys 'space'
        if (-not (Ac4-WaitFocus @('1B8A') 45)) { throw "copy ${n}: not in the lobby (highlight on $(Ac4-Focus))" }
    }
    # What the list says of the match, once it says it (the host tells the server within a second); $want: players, or 0 for "not offered".
    function Wait-List([int]$want) { $end = (Get-Date).AddSeconds(10); do { $o = On-List; if ($(if ($want) { $o -and $o.players -eq $want } else { -not $o })) { break }; Start-Sleep -Milliseconds 500 } while ((Get-Date) -lt $end); $o }
    $in = @()
    foreach ($n in $all | Select-Object -Skip 1) { try { Enter-Match $n; $in += $n; "  copy ${n}: in the lobby" } catch { "  $_" } }
    Start-Sleep -Seconds 2
    Result "all $($Players - 1) others find the match and are in its lobby" ($in.Count -eq $Players - 1) "in: $($in -join ', ')"
    if ($Online) {
        $wants = if ($Players -lt $Rules) { $Players } else { 0 }; $says = if ($wants) { "the list shows $Players of $Rules, and still offers the match" } else { 'the match is full, and the list offers it to nobody' }
        $on = Wait-List $wants
        Result $says ([bool]$on -eq [bool]$wants -and (-not $wants -or $on.players -eq $wants)) "the list has: $($on | ConvertTo-Json -Compress)"
        # --- the last one leaves (RETURN), and comes back ---
        $n = $Players; Use-Copy $n $id[$n]; $script:Ac4Log = Log-Of $n
        Go '1B94'
        $end = (Get-Date).AddSeconds(25)   # (a question may come up, on CANCEL or NO: its other button is left of it)
        while ((Ac4-Focus) -notin '1B78', '1B79', '1B58', '1B7A', '1B76', '1B77' -and (Get-Date) -lt $end) { $f = Ac4-Focus; "  copy $n leaves: highlight on $f"; if ($f -in '2', '7') { Nav-Keys 'left'; Start-Sleep -Milliseconds 400 }; if ($f -in '1', '2', '6', '7') { Nav-Keys 'space' }; Start-Sleep -Milliseconds 800 }
        # (the others are told that somebody has left: OK)
        foreach ($o in $all | Where-Object { $_ -ne $n }) { Use-Copy $o $id[$o]; $script:Ac4Log = Log-Of $o; if (Ac4-WaitFocus @('1') 4) { Start-Sleep -Milliseconds 500; Go '1' @('1B8A', '1B90', '1B91', '1B94') 10 } }
        Use-Copy $n $id[$n]; $script:Ac4Log = Log-Of $n
        $on = Wait-List ($Players - 1)
        Result "a player leaves the lobby: the list shows $($Players - 1) of $Rules and offers the place" ($on -and $on.players -eq $Players - 1 -and $on.max_players -eq $Rules) "the list has: $($on | ConvertTo-Json -Compress)"
        $end = (Get-Date).AddSeconds(30)
        while ((Ac4-Focus) -notin '1B7A', '1B76', '1B77' -and (Get-Date) -lt $end) { $f = Ac4-Focus; "  copy $n goes back: highlight on $f"; if ($f -in '1B58', '1B59', '1B5B') { Go '1B58' @('1B6C', '1B6D'); Go '1B6D' @('1B7A', '1B76', '1B77') } elseif ($f -in '1B6C', '1B6D', '1B6E', '1B6F') { Go '1B6D' @('1B7A', '1B76', '1B77') } elseif ($f -in '1B78', '1B79') { Nav-Keys 'backspace' }; Start-Sleep -Milliseconds 900 }
        $back = ''; try { Enter-Match $n } catch { $back = "$_" }
        $on = Wait-List $wants
        Result 'and takes it again: the list is as it was before' (-not $back -and [bool]$on -eq [bool]$wants -and (-not $wants -or $on.players -eq $wants)) "$back; the list has: $($on | ConvertTo-Json -Compress)"
    }
    # --- the map (PARABOLIC GROVE, 7 right of DESERT) and the time (3 MIN, one left of 5): each change asks for OK on every copy ---
    foreach ($c in @(@('1B90', 'right', 7), @('1B91', 'left', 1))) {
        Use-Copy 1 $id[1]; $script:Ac4Log = Log-Of 1
        Go $c[0]; Start-Sleep -Seconds 1
        foreach ($i in 1..$c[2]) { Nav-Keys $c[1]; Start-Sleep -Milliseconds 500 }
        Nav-Keys 'space'
        foreach ($n in $all) { Use-Copy $n $id[$n]; $script:Ac4Log = Log-Of $n; if (-not (Ac4-WaitFocus @('1') 15)) { throw "copy ${n}: no message about the changed rules (highlight on $(Ac4-Focus))" }; Start-Sleep -Milliseconds 700; Go '1' @('1B8A', '1B90', '1B91') 15 }
    }
    # --- READY on all, START on the host ---
    foreach ($n in $all) { Use-Copy $n $id[$n]; $script:Ac4Log = Log-Of $n; Go '1B8A'; Start-Sleep -Milliseconds 500; "  copy $n after READY: highlight on $(Ac4-Focus)" }
    Use-Copy 1 $id[1]; $script:Ac4Log = Log-Of 1; Start-Sleep -Seconds 2
    "  the host's buttons: $(Get-Content (Log-Of 1) | Select-String 'buttons: ' | Select-Object -Last 1 | ForEach-Object { $_.Line -replace '^.*buttons: ', '' })"
    Nav-Keys 'space'
    if ($Players -lt $Rules) {   # (the question starts on CANCEL, 2; OK is 1, left of it)
        $asks = Ac4-WaitFocus @('2') 10
        Result 'START with a player missing asks whether to begin without' $asks "highlight on $(Ac4-Focus)"
        Start-Sleep -Milliseconds 500; $null = Ac4-FocusTo '1' 'left' 4; Nav-Keys 'space'
    } else { Start-Sleep -Seconds 3; Result 'START with all players asks nothing' ((Ac4-Focus) -ne '2') "highlight on $(Ac4-Focus)" }
    # (the fight, tools\mp2.ps1's: forward until they stand in front of each other, then firing; each pad is let go when its match is over)
    foreach ($n in $all) {
        Use-Copy $n $id[$n]; $fire = if ($n % 2) { 'RightShoulder,LeftShoulder' } else { 'RightShoulder' }
        Nav-PadHold $n '0 32767 0 0 0 0' @($all | ForEach-Object { Log-Of $_ }) 'match over' -InMatch -Seconds 330 -Then "0 0 0 0 0 0 $fire pulse @34; 0 0 0 0 0 0 A,X @0.35; 0 0 0 0 0 0 @1.5; 0 0 0 0 0 0 $fire pulse" -After 43
    }
    Use-Copy 1 $id[1]
    $end = (Get-Date).AddSeconds(60); $ap = 'state: match AP((?: \d+)+)\s*$'
    do { $pilots = @(foreach ($n in $all) { $m = Select-String -LiteralPath (Log-Of $n) -Pattern $ap | Select-Object -Last 1; if ($m) { @($m.Matches[0].Groups[1].Value.Trim() -split ' ').Count } else { 0 } }); if (-not @($pilots | Where-Object { $_ -ne $Players }).Count) { break }; Start-Sleep -Milliseconds 500 } while ((Get-Date) -lt $end)
    Result 'the match starts on every copy' (-not @($all | Where-Object { -not (Select-String -LiteralPath (Log-Of $_) -Pattern 'picture: gameplay' -Quiet) }).Count) "highlight on the host: $(Ac4-Focus)"
    Result "and every copy has all $Players pilots in it" (-not @($pilots | Where-Object { $_ -ne $Players }).Count) "pilots seen by each copy: $($pilots -join ', ')"
    if ($Online) {
        $shut = Select-String -LiteralPath (Log-Of 1) -Pattern 'matchmaking: listing \w+ closed, the match begins: status 200' -Quiet
        Result 'once the match has begun the list offers it to nobody' ($shut -and -not (On-List)) "told the server: $shut; the list has: $(On-List | ConvertTo-Json -Compress)"
    }
    # --- to the end ---
    $over = 'match over.*: slot (\d+) of (\d+): (win|loss|draw), AP (\d+), \d+ destroyed, (\d+) s'
    $end = (Get-Date).AddMinutes(5)
    while ((Get-Date) -lt $end -and @($all | Where-Object { -not (Select-String -LiteralPath (Log-Of $_) -Pattern $over -Quiet) }).Count -and @($all | Where-Object { Get-Process -Id $id[$_] -ErrorAction SilentlyContinue }).Count -eq $Players) { Start-Sleep -Seconds 1 }
    $res = @(foreach ($n in $all) { $m = Select-String -LiteralPath (Log-Of $n) -Pattern $over | Select-Object -Last 1; if ($m) { $g = $m.Matches[0].Groups; "  copy $($n): $($g[3].Value), slot $($g[1].Value), AP $($g[4].Value), $($g[5].Value) s" | Write-Host; [pscustomobject]@{ Players = [int]$g[2].Value; Slot = [int]$g[1].Value; Outcome = $g[3].Value; Ap = [int]$g[4].Value; Seconds = [int]$g[5].Value } } })
    Result 'the match is played to its end on every copy, in the same time' ($res.Count -eq $Players -and ($res.Seconds | Measure-Object -Minimum).Minimum -ge 20 -and (($res.Seconds | Measure-Object -Maximum).Maximum - ($res.Seconds | Measure-Object -Minimum).Minimum) -le 2) "$($res.Count) results, seconds: $($res.Seconds -join ', ')"
    # (the game puts them in two teams by turns as they come in: copies 1 and 3 against 2 and 4)
    $one = @(@($res)[0].Outcome, @($res)[2].Outcome | Sort-Object -Unique); $two = @(@($res)[1].Outcome, $(if ($Players -eq 4) { @($res)[3].Outcome }) | Where-Object { $_ } | Sort-Object -Unique)
    Result 'the results fit each other: the partners have the same, the other team the opposite, or it is a draw for all' ($res.Count -eq $Players -and $one.Count -eq 1 -and $two.Count -eq 1 -and "$one $two" -in 'win loss', 'loss win', 'draw draw') "copies 1 to $($Players): $($res.Outcome -join ', ')"
    # (what each copy saw of the fight: the last AP of every pilot, and who was hit)
    $saw = @(foreach ($n in $all) { # (a copy names itself first, then the others in their order: put in the order of the copies)
        $at = @($all | ForEach-Object { if ($_ -eq $n) { 0 } elseif ($_ -lt $n) { $_ } else { $_ - 1 } })
        $l = @(Select-String -LiteralPath (Log-Of $n) -Pattern $ap | ForEach-Object { $v = @($_.Matches[0].Groups[1].Value.Trim() -split ' '); , @($at | ForEach-Object { [int]$v[$_] }) }); "  copy $n saw: $($l[0] -join ' ') -> $($l[-1] -join ' ')" | Write-Host
        [pscustomobject]@{ Hit = (@(0..($Players - 1) | Where-Object { $l[-1][$_] -lt $l[0][$_] }) -join ' '); Down = (@(0..($Players - 1) | Where-Object { $l[-1][$_] -le 0 }) -join ' ') } })
    Result 'pilots were hit, and every copy saw the same ones hit and destroyed' ($saw[0].Hit -and @($saw | ForEach-Object { "$($_.Hit)/$($_.Down)" } | Sort-Object -Unique).Count -eq 1) "$(($saw | ForEach-Object { "hit $($_.Hit), down $($_.Down)" }) -join ' | ')"
    foreach ($n in $all) { Use-Copy $n $id[$n]; Nav-Shot "team\${tag}_copy$n" | Out-Null }
    if ($Online) {   # (the results: A goes on, on every copy, back to the lobby)
        $knows = @($all | ForEach-Object { Select-String -LiteralPath (Log-Of $_) -Pattern "the server knows the $Players pilots of match \d+: status 200" | Select-Object -Last 1 }).Count; $saw = @($all | Where-Object { "$(Select-String -LiteralPath (Log-Of $_) -Pattern 'match over: the others: ' | Select-Object -Last 1 | ForEach-Object Line)" -match "match over: the others: (win|loss|draw) \d+(, (win|loss|draw) \d+){$($Players - 2)}\s*$" })
        Result 'the host tells the server who plays, and every copy says what it saw of the others' ($knows -eq 1 -and $saw.Count -eq $Players) "copies that told the server: $knows; copies that saw all the others: $($saw -join ', ')"
        $again = $false; $end = (Get-Date).AddSeconds(90)
        while (-not $again -and (Get-Date) -lt $end) { foreach ($n in $all) { Use-Copy $n $id[$n]; $script:Ac4Log = Log-Of $n; if ((Ac4-Focus) -notin '1B8A', '1B9F', '1BA0') { Nav-Keys 'space' } }; Start-Sleep -Seconds 1; $again = Select-String -LiteralPath (Log-Of 1) -Pattern 'matchmaking: listing \w+ open again, in the lobby: status 200' -Quiet }
        $on = On-List
        Result 'back in the lobby after the match, the list is as it was before it' ($again -and [bool]$on -eq ($Players -lt $Rules)) "told the server: $again; the list has: $($on | ConvertTo-Json -Compress); highlight on the host: $(& { $script:Ac4Log = Log-Of 1; Ac4-Focus })"
    }
    Result 'no copy closed or crashed' (@($all | Where-Object { Get-Process -Id $id[$_] -ErrorAction SilentlyContinue }).Count -eq $Players -and -not @($all | Where-Object { Select-String -LiteralPath (Log-Of $_) -Pattern '\[ac4\] crash:' -Quiet }).Count)
} catch { "stopped: $_"; if ($id[1]) { foreach ($n in $all) { Use-Copy $n $id[$n]; Nav-Shot "team\${tag}_stuck$n" | Out-Null } } } finally {
    foreach ($n in $all) { if ($id[$n]) { Stop-Process -Id $id[$n] -Force -ErrorAction SilentlyContinue }; Copy-Item (Log-Of $n) "$work\${tag}_copy$n.log" -ErrorAction SilentlyContinue }
    Nav-PadsStop
}
if ($script:results -ne $Declared) { "this run gave $($script:results) results, but the script declares $Declared"; exit 1000 }
exit $script:fails
