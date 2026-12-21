# SYSTEM LINK with more than two players, as that many PCs on one LAN: three or four copies on the test LAN adapter, each with its own address
# (10.250.0.1 to .4), its own controller, its own copy of the test save and its own window spot. The first creates a TEAM MATCH 4 through the real
# menus, the others find it by the game's own broadcast and enter; the host picks the map where pilots who walk forward meet and the shortest time; all READY,
# and the host presses START (with three the game asks "Not all members are present yet. Begin match with these members?": OK). Then they fight, to the
# match's end, and every copy must tell the same match.
#
#   powershell -File tools\run_tests.ps1 -TeamMatch        (this file is run by it: once with three copies, once with four)
#   ... -Players 3|4 -Count   prints how many results it gives, and runs nothing
param([ValidateRange(3, 4)][int]$Players = 4, [switch]$Count, [int]$Worker = 0, [int]$CopyPid = 0)
$Declared = 10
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
        $up = $false
        for ($i = 0; $i -lt 90 -and -not $up; $i++) { Nav-Keys 'enter'; $up = Ac4-WaitLog 'skipping the Xbox Live regulation check' 1 }
        if (-not $up) { throw 'the title menu did not come up' }
        if (-not (Ac4-TitleTo '1F6')) { throw "MULTIPLAYER could not be highlighted on the title menu ($(Ac4-Title))" }
        Nav-Keys 'space'
        for ($i = 0; $i -lt 40; $i++) { $last = Select-String -Path $env:NAV_LOG -Pattern 'state: top=' | Select-Object -Last 1; if ($last -and $last.Line -match 'top_vtable=82047908') { break }; Start-Sleep -Milliseconds 250 }
        Start-Sleep -Milliseconds 500
        Go '' @('23F0') 15                                                                                  # "Load game progress data?" YES
        for ($i = 0; $i -lt 8 -and (Ac4-Focus) -ne '1B58'; $i++) { Nav-Keys 'space'; Start-Sleep -Milliseconds 2500 }   # the save, OK, OK
        if ((Ac4-Focus) -ne '1B58') { throw "MULTIPLAYER did not come up (highlight on $(Ac4-Focus))" }
        Start-Sleep -Seconds 1
        Go '1B59' @('1B78', '1B79')
        "copy ${Worker}: at SYSTEM LINK"; exit 0
    } catch { "copy ${Worker}: $_"; exit 1 }
}
$script:results = 0; $script:fails = 0
function Result([string]$name, [bool]$ok, [string]$why = '') { $script:results++; if ($ok) { "PASS  $name" } else { $script:fails++; "FAIL  $name$(if ($why) { " : $why" })" } }
. "$root\tools\ac4_pad.ps1"
$all = 1..$Players; $id = @{}
$work = "$root\work\team"; New-Item -ItemType Directory -Force $work | Out-Null
try {
    $slots = @(Nav-PadsStart $Players)
    foreach ($n in $all) {
        $dir = Nav-TestData -Copy "team$n"; Remove-Item (Log-Of $n) -ErrorAction SilentlyContinue
        New-Item -ItemType Directory -Force "$root\work\input_team$n" | Out-Null
        $p = Start-Process $exe -WorkingDirectory (Split-Path $exe) -PassThru -ArgumentList @('--fullscreen=false', '--window_width=1152', '--window_height=648', '--video_mode_width=1280', '--video_mode_height=720', '--log_level=debug',
            '--gpu_plugin=xenos', '--input_backend=xinput', '--mnk_mode=false', '--ac4_skip_intro=true', '--ac4_log_net=true', '--ac4_log_state=true', '--ac4_log_mouse_menu=true', "--ac4_net_ip=10.250.0.$n",
            "--user_data_root=$($dir -replace '\\', '/')", "--log_file=$((Log-Of $n) -replace '\\', '/')", "--ac4_test_pad=$($slots[$n - 1])", "--ac4_test_input=`"$("$root\work\input_team$n" -replace '\\', '/')`"")
        $id[$n] = $p.Id
    }
    foreach ($n in $all) { Nav-Mute $id[$n]; $h = Nav-WindowOf $id[$n]; $at = Nav-Place ($n - 1); if ($at) { Nav-PlaceVisible $h $at[0] $at[1] | Out-Null } }
    $run = @(foreach ($n in $all) { $w = Start-Process powershell -PassThru -WindowStyle Hidden -RedirectStandardOutput "$work\boot$n.txt" -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Players', $Players, '-Worker', $n, '-CopyPid', $id[$n]; $null = $w.Handle; $w })
    $run | Wait-Process -Timeout 150 -ErrorAction SilentlyContinue
    foreach ($n in $all) { Get-Content "$work\boot$n.txt" | ForEach-Object { "  $_" } }
    Result "all $Players copies reach SYSTEM LINK" (-not @($run | Where-Object { -not $_.HasExited -or $_.ExitCode }).Count)
    # --- the host: CREATE MATCH, RULES to TEAM MATCH 4, OK ---
    Use-Copy 1 $id[1]; $script:Ac4Log = Log-Of 1
    Go '1B79' @('1B81', '1B84') 30
    "  CREATE MATCH: $(Get-Content (Log-Of 1) | Select-String 'buttons: ' | Select-Object -Last 1 | ForEach-Object { $_.Line -replace '^.*buttons: ', '' })"
    $rules = ''
    foreach ($row in '1B81', '1B82', '1B83') {
        if (-not (Ac4-FocusTo $row 'down' 6)) { continue }
        for ($i = 0; $i -lt 6 -and $rules -notmatch 'TEAM MATCH 4'; $i++) { Nav-Keys 'right'; Start-Sleep -Milliseconds 700; $rules = "$(Get-Content (Log-Of 1) | Select-String "state: value $row (.*)$" | Select-Object -Last 1 | ForEach-Object { $_.Matches[0].Groups[1].Value })"; "  row ${row}: '$rules'" }
        if ($rules -match 'TEAM MATCH 4') { break }
    }
    Result 'the host sets RULES to TEAM MATCH 4' ($rules -match 'TEAM MATCH 4') "it says '$rules'"
    Go '1B84' @('1B8A') 30
    # --- the others enter, one after the other ---
    $in = @()
    foreach ($n in $all | Select-Object -Skip 1) { Use-Copy $n $id[$n]; $script:Ac4Log = Log-Of $n; try { Go '1B78' @('1B8A') 45; $in += $n; "  copy ${n}: in the lobby" } catch { "  $_" } }
    Start-Sleep -Seconds 2
    Result "all $($Players - 1) others find the match and are in its lobby" ($in.Count -eq $Players - 1) "in: $($in -join ', ')"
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
    if ($Players -lt 4) {   # (the question starts on CANCEL, 2; OK is 1, left of it)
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
    # --- to the end ---
    $over = 'match over \(SYSTEM LINK, (\d+) players: nothing reported\): slot (\d+): (win|loss|draw), AP (\d+), (\d+) s'
    $end = (Get-Date).AddMinutes(5)
    while ((Get-Date) -lt $end -and @($all | Where-Object { -not (Select-String -LiteralPath (Log-Of $_) -Pattern $over -Quiet) }).Count -and @($all | Where-Object { Get-Process -Id $id[$_] -ErrorAction SilentlyContinue }).Count -eq $Players) { Start-Sleep -Seconds 1 }
    $res = @(foreach ($n in $all) { $m = Select-String -LiteralPath (Log-Of $n) -Pattern $over | Select-Object -Last 1; if ($m) { $g = $m.Matches[0].Groups; "  copy $($n): $($g[3].Value), slot $($g[2].Value), AP $($g[4].Value), $($g[5].Value) s" | Write-Host; [pscustomobject]@{ Players = [int]$g[1].Value; Slot = [int]$g[2].Value; Outcome = $g[3].Value; Ap = [int]$g[4].Value; Seconds = [int]$g[5].Value } } })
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
    foreach ($n in $all) { Use-Copy $n $id[$n]; Nav-Shot "team\p${Players}_copy$n" | Out-Null }
    Result 'no copy closed or crashed' (@($all | Where-Object { Get-Process -Id $id[$_] -ErrorAction SilentlyContinue }).Count -eq $Players -and -not @($all | Where-Object { Select-String -LiteralPath (Log-Of $_) -Pattern '\[ac4\] crash:' -Quiet }).Count)
} catch { "stopped: $_"; if ($id[1]) { foreach ($n in $all) { Use-Copy $n $id[$n]; Nav-Shot "team\p${Players}_stuck$n" | Out-Null } } } finally {
    foreach ($n in $all) { if ($id[$n]) { Stop-Process -Id $id[$n] -Force -ErrorAction SilentlyContinue }; Copy-Item (Log-Of $n) "$work\p${Players}_copy$n.log" -ErrorAction SilentlyContinue }
    Nav-PadsStop
}
if ($script:results -ne $Declared) { "this run gave $($script:results) results, but the script declares $Declared"; exit 1000 }
exit $script:fails
