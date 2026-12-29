# ONLINE's RANKED MATCH: two or four copies on this PC through the real menus and the matchmaking server, each with its own controller, folder, pilot
# (Team1 to 4, kept from run to run; marked on the server as test pilots, server/README.md: their matches count from one address) and window spot. All choose RANKED MATCH; the server puts them together, one hosts, the others enter by
# themselves; they fight; the result counts for one leaderboard and not for the other, and for the pilots' statistics (shots, parts, schematic); then
# LEADERBOARDS shows it in the game. Everything is judged by the copies' logs and by what the server says when it is asked.
#   -Kind duel   1 VS 1            -Kind four   4 PILOTS (a TEAM MATCH 4), for the leaderboard of matches with more than two pilots
#   -Kind points    one of the matches of tests\ac4_ranked_points_test.ps1, which starts this file for each: 1 VS 1 between Rival1 to 4, the two of -Pair
#   -Kind address   1 VS 1 between two pilots who are not marked as test pilots (House1 and 2, kept too), as two players in one house: the server counts
#                   it in their statistics, says that it is not rated, and neither leaderboard changes
#
#   powershell -File tools\run_tests.ps1 -Ranked        (this file is run by it, once for each kind)
#   ... -Count   prints how many results it gives, and runs nothing
param([ValidateSet('duel', 'four', 'address', 'points')][string]$Kind = 'duel', [string]$Pair = '', [string]$Server = 'acmp.duckdns.org', [switch]$Count, [int]$Worker = 0, [int]$CopyPid = 0)
$Declared = @{ duel = 15; four = 13; address = 12; points = 13 }[$Kind]
if ($Count) { $Declared; exit 0 }
$root = Split-Path $PSScriptRoot -Parent
$exe = "$root\ac4\out\build\win-amd64-relwithdebinfo\ac4.exe"
$Players = if ($Kind -eq 'four') { 4 } else { 2 }
$match = if ($Kind -eq 'four') { '4 PILOTS' } else { '1 VS 1' }
$board = if ($Kind -eq 'four') { 'multi' } else { 'duel' }; $other = if ($Kind -eq 'four') { 'duel' } else { 'multi' }
# (the pilots and the copies' folders: Team1 to 4 and Rival1 to 4 are marked on the server as test pilots; House1 and 2 are not, so the server treats them as any two players)
$crew = @{ address = 'house'; points = 'rival' }[$Kind]; if (-not $crew) { $crew = 'team' }; 
. "$root\tools\pair.ps1"   # (which of the two matches that can be up at once this is: its addresses, and for a duel its two of Team1 to 4. -Pair: these pilots instead)
if (-not $Pair) { $Pair = $(if ($Kind -eq 'duel') { Pair-Teams } else { 1..4 }) -join ',' }; $numbers = @($Pair -split ',' | ForEach-Object { [int]$_ })
function Name-Of([int]$n) { "$((Get-Culture).TextInfo.ToTitleCase($crew))$($numbers[$n - 1])" }
function Kept-Of([int]$n) { "$env:USERPROFILE\ac4_team_online\$(if ($crew -ne 'team') { $crew })$($numbers[$n - 1])" }   # (where a pilot's key is kept, for both games)
. "$root\tools\ac4_match_check.ps1"
function Log-Of([int]$n) { "$env:USERPROFILE\ac4_$crew$n.log" }
# Everything pressed from here on goes to copy $n.
function Use-Copy([int]$n, [int]$id) { $env:NAV_PID = "$id"; $env:NAV_PAD = "$n"; $env:NAV_LOG = (Log-Of $n); $script:who = "copy $n" }
function Go([string]$Id, [string[]]$Then = @(), [int]$Seconds = 20, [string]$Key = 'down') {
    if ($Id -and -not (Ac4-FocusTo $Id $Key)) { throw "$($script:who): could not reach $Id (highlight on $(Ac4-Focus))" }
    Nav-Keys 'space'
    if ($Id -and $Then -and -not (Ac4-WaitFocus $Then 6) -and (Ac4-Focus) -eq $Id) { Ac4-Note RETRY "$($script:who): A on $Id did nothing in 6 s: pressed again"; Nav-Keys 'space' }
    if ($Then -and -not (Ac4-WaitFocus $Then $Seconds)) { throw "$($script:who): after $Id the highlight is on $(Ac4-Focus), not on $Then" }
    Start-Sleep -Milliseconds 700
}
if ($Worker) {   # --- one copy's way to ONLINE's menu, all copies at the same time, each in a PowerShell of its own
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
        "copy ${Worker}: at ONLINE"; exit 0
    } catch { "copy ${Worker}: $_"; exit 1 }
}
$script:results = 0; $script:fails = 0
function Result([string]$name, [bool]$ok, [string]$why = '') { $script:results++; if ($ok) { "PASS  $name" } else { $script:fails++; "FAIL  $name$(if ($why) { " : $why" })" } }
. "$root\tools\ac4_pad.ps1"
$all = 1..$Players; $id = @{}
$dirs = @{}; foreach ($n in $all) { $dirs[$n] = Test-Build (Split-Path $exe) -Copy $n }   # (tests run each copy from a fixed folder: tools\test_build.ps1)
$work = "$root\work\ranked"; New-Item -ItemType Directory -Force $work | Out-Null
function On-Copy([int]$n) { Use-Copy $n $id[$n]; $script:Ac4Log = Log-Of $n }
function Last-In([int]$n, [string]$rx) { Select-String -LiteralPath (Log-Of $n) -Pattern $rx | Select-Object -Last 1 | ForEach-Object { $_.Matches[0] } }
function Wait-In([int]$n, [string]$rx, [int]$Seconds) { $end = (Get-Date).AddSeconds($Seconds); do { $m = Last-In $n $rx; if ($m) { return $m }; Start-Sleep -Milliseconds 300 } while ((Get-Date) -lt $end); $null }
function Key-Of([int]$n) { [regex]::Match((Get-Content "$(Kept-Of $n)\online_key.txt" -Raw), '[A-Za-z0-9_-]{32}').Value }
function Ask([string]$path) { try { Invoke-RestMethod -Uri "https://$Server$path" -Headers @{ 'X-Key' = (Key-Of 2) } -TimeoutSec 15 | ForEach-Object { $_ } } catch { "  asking for ${path}: $_" | Write-Host; $null } }
# How many results each pilot has on a leaderboard, as the server has it now.
function Sums([string]$which) { $rows = @(Ask "/v1/leaderboard?game=ac4&limit=100&board=$which"); $s = @($all | ForEach-Object { $n = $_; $r = $rows | Where-Object { $_.name -eq (Name-Of $n) } | Select-Object -First 1; [int]$r.wins + [int]$r.losses + [int]$r.draws }); ,$s }
# The same pilots' points and results on both leaderboards, in one line; nothing if the server did not answer.
function Points { $s = @(foreach ($which in $board, $other) { $rows = @(Ask "/v1/leaderboard?game=ac4&limit=100&board=$which"); if (-not $rows.Count) { return '' }; foreach ($n in $all) { $r = $rows | Where-Object { $_.name -eq (Name-Of $n) } | Select-Object -First 1; "$which $(Name-Of $n): $(if ($r) { "$($r.rating) points, $($r.wins)/$($r.losses)/$($r.draws)" } else { 'not on it' })" } }); $s -join ', ' }
# The ranked form: the server typed on it if it is not there yet; MATCH is its second row, right on it goes to the next kind.
function Ranked-Form {
    $end = (Get-Date).AddSeconds(15); while ((Get-Date) -lt $end -and (Ac4-Overlay) -notmatch '^ranked form, row') { Start-Sleep -Milliseconds 100 }
    if ((Ac4-Overlay) -notmatch '^ranked form, row') { throw "$($script:who): RANKED MATCH's form did not come up ($(Ac4-Overlay))" }
    Start-Sleep -Milliseconds 500
    if ((Ac4-FormServer) -cne $Server) {
        $why = Ac4-OverlayTo 'up' 'row 0 '; if ($why) { throw $why }
        if (-not (Ac4-OverlayPress 'space')) { throw 'A on SERVER did not open the keyboard' }
        if ((Ac4-Overlay) -notmatch "text ''") { $why = Ac4-OverlayKey 'DELETE'; if ($why) { throw $why }; $why = Ac4-OverlayTo 'space' "text ''" 60; if ($why) { throw $why } }
        foreach ($c in $Server.ToCharArray()) { $why = Ac4-OverlayKey "$c"; if ($why) { throw $why }; if (-not (Ac4-OverlayPress 'space')) { throw "A on the key $c typed nothing ($(Ac4-Overlay))" } }
        $why = Ac4-OverlayKey 'OK'; if ($why) { throw $why }; [void](Ac4-OverlayPress 'space')
        if ((Ac4-FormServer) -cne $Server) { throw "the form does not have the server that was typed ($(Ac4-Overlay))" }
    }
    $why = Ac4-OverlayTo 'up' 'row 0 '; if ($why) { throw $why }
    $why = Ac4-OverlayTo 'down' 'row 1 '; if ($why) { throw $why }
    $why = Ac4-OverlayTo 'right' "match '$match'"; if ($why) { throw $why }
}
try {
    $slots = @(Nav-PadsStart $Players)
    foreach ($n in $all) {
        $dir = Nav-TestData -Copy "$crew$n"; Remove-Item (Log-Of $n) -ErrorAction SilentlyContinue
        New-Item -ItemType Directory -Force "$root\work\input_$crew$n" | Out-Null
        Start-Turn   # (never two in the same moment: tools\test_build.ps1)
        $p = Start-Process "$($dirs[$n])\ac4.exe" -WorkingDirectory $dirs[$n] -PassThru -ArgumentList (@('--fullscreen=false', '--window_width=1152', '--window_height=648', '--video_mode_width=1280', '--video_mode_height=720', '--log_level=debug',
            '--gpu_plugin=xenos', '--input_backend=xinput', '--mnk_mode=false', '--ac4_log_net=true', '--ac4_log_state=true', '--ac4_log_mouse_menu=true', "--ac4_net_ip=$(Pair-Ip $n)",
            "--user_data_root=$($dir -replace '\\', '/')", "--log_file=$((Log-Of $n) -replace '\\', '/')", "--ac4_test_pad=$($slots[$n - 1])", "--ac4_test_input=`"$("$root\work\input_$crew$n" -replace '\\', '/')`"") + $(
            # (each copy its own pilot on the server, signed up once and kept: Team1 to 4)
            New-Item -ItemType Directory -Force (Kept-Of $n) | Out-Null
            "--ac4_online_port=$(Pair-Port)", "--ac4_online_name=$(Name-Of $n)", "--ac4_online_dir=$((Kept-Of $n) -replace '\\', '/')"))
        $id[$n] = $p.Id; Keep-Log (Log-Of $n) "$crew$n" $p.Id   # (a failed test's logs are kept: tools\keep_logs.ps1)
    }
    foreach ($n in $all) { Nav-Mute $id[$n]; $h = Nav-WindowOf $id[$n]; $at = Nav-Place ($n - 1); if ($at) { Nav-PlaceVisible $h $at[0] $at[1] | Out-Null } }
    $run = @(foreach ($n in $all) { $w = Start-Process powershell -PassThru -WindowStyle Hidden -RedirectStandardOutput "$work\boot$n.txt" -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Kind', $Kind, '-Pair', $Pair, '-Worker', $n, '-CopyPid', $id[$n]; $null = $w.Handle; $w })
    $run | Wait-Process -Timeout 150 -ErrorAction SilentlyContinue
    foreach ($n in $all) { Get-Content "$work\boot$n.txt" | ForEach-Object { "  $_" } }
    Result "all $Players copies reach ONLINE" (-not @($run | Where-Object { -not $_.HasExited -or $_.ExitCode }).Count)
    $points = Points; $before = @{ $board = (Sums $board); $other = (Sums $other) }; "  results on the server before: $board $($before[$board] -join ' '), $other $($before[$other] -join ' ')"
    # --- all choose RANKED MATCH ---
    foreach ($n in $all) { On-Copy $n; Go '1B6C' @() 20 'up'; Ranked-Form; "  copy ${n}: $(Ac4-Overlay)" }
    foreach ($n in $all) { On-Copy $n; Nav-Keys 'enter'; if ($n -lt $Players) { $null = Wait-In $n 'ranked: waiting for a match of' 20 } }
    $waiting = @($all | Where-Object { Wait-In $_ "ranked: waiting for a match of $Players on" 20 })
    Result "every copy waits on the server for a match of $Players" ($waiting.Count -eq $Players) "waiting: $($waiting -join ', ')"
    $till = (Get-Date).AddSeconds(30); $roles = @(foreach ($n in $all) { $m = Wait-In $n 'ranked: opponents found: this copy (hosts|joins)' ([math]::Max(1, ($till - (Get-Date)).TotalSeconds)); if ($m) { $m.Groups[1].Value } else { '-' } })
    Result 'the server puts them together: one hosts, the others join' (@($roles -eq 'hosts').Count -eq 1 -and @($roles -eq 'joins').Count -eq $Players - 1) ($roles -join ', ')
    $hostCopy = [array]::IndexOf($roles, 'hosts') + 1; if (-not $hostCopy -or $roles -contains '-') { throw 'the copies were not put together' }
    $till = (Get-Date).AddSeconds(90); $in = @(foreach ($n in $all) { On-Copy $n; if (Ac4-WaitFocus @('1B8A') ([math]::Max(1, ($till - (Get-Date)).TotalSeconds))) { $n } })
    Result 'all are in the lobby, without choosing anything' ($in.Count -eq $Players) "in: $($in -join ', ')"
    $listed = Wait-In $hostCopy 'matchmaking: listed as (\w+) on' 5; $room = if ($listed) { $listed.Groups[1].Value } else { '' }
    $public = @(Ask '/v1/matches?version=5' | Where-Object { $_.id -eq $room })
    Result 'the room is on nobody else''s list' ($room -and -not $public.Count) "room '$room'"
    if ($in.Count -ne $Players) { throw 'not everybody is in the lobby' }
    # --- the map (PARABOLIC GROVE, 7 right of DESERT) and the time (3 MIN, one left of 5): each change asks for OK on every copy ---
    Ac4-LobbyRules (@($hostCopy) + @($all | Where-Object { $_ -ne $hostCopy })) { param($n) Use-Copy $n $id[$n]; $script:Ac4Log = Log-Of $n } -Time
    # --- READY on all, START on the host ---
    foreach ($n in $all) { On-Copy $n; Go '1B8A'; Start-Sleep -Milliseconds 500; "  copy $n after READY: highlight on $(Ac4-Focus)" }
    On-Copy $hostCopy; Start-Sleep -Seconds 2; Nav-Keys 'space'
    # (the fight, tools\pad_duel.ps1: each turns to the nearest enemy, goes there and fires until the match is over; every other copy with both weapons)
    foreach ($n in $all) { Nav-Duel $n (Log-Of $n) ([bool]($n % 2)) }
    # --- to the end ---
    $over = 'online: match over: slot (\d+) of (\d+): (win|loss|draw), AP (\d+), (\d+) destroyed, (\d+) s'; $end = (Get-Date).AddMinutes(5)
    while ((Get-Date) -lt $end -and @($all | Where-Object { -not (Last-In $_ $over) }).Count -and @($all | Where-Object { Get-Process -Id $id[$_] -ErrorAction SilentlyContinue }).Count -eq $Players) { Start-Sleep -Seconds 1 }
    $res = @(foreach ($n in $all) { $m = Last-In $n $over; "  copy ${n}: $($m.Value)" | Write-Host; if ($m) { $m.Groups[3].Value } })
    # (and shots decided it, not the clock: every pilot who lost was shot down)
    $wrong = @(Ac4-JudgeShotDown @($all | ForEach-Object { Log-Of $_ }))
    Result 'shots decide the match, not the clock, and every copy has a result that fits' (-not $wrong.Count -and $res.Count -eq $Players -and ((@($res -eq 'win').Count -eq $Players / 2 -and @($res -eq 'loss').Count -eq $Players / 2) -or @($res -eq 'draw').Count -eq $Players)) "$($res -join ', '); $($wrong -join '; ')"
    $knows = @($all | ForEach-Object { Last-In $_ "the server knows the $Players pilots of match \d+: status 200" }).Count; $saw = @($all | Where-Object { (Last-In $_ 'match over: the others: (.*)$').Value -match "^match over: the others: (win|loss|draw) \d+(, (win|loss|draw) \d+){$($Players - 2)}\s*$" })
    Result 'the host tells the server who plays, and every copy says what it saw of the others' ($knows -eq 1 -and $saw.Count -eq $Players) "copies that told the server: $knows; copies that saw all the others: $($saw -join ', ')"
    $told = @(foreach ($n in $all) { "$((Wait-In $n 'online: result \w+ reported for match .*$' 40).Value)" })
    $counts = if ($Kind -eq 'address') { '"counted, but not rated: pilots on one address"' } else { '"counted"' }
    Result "every copy reports it, and the server counts it once$(if ($Kind -eq 'address') { ', but does not rate it: the pilots are on one address' })" (@($told -match 'status 200').Count -eq $Players -and @($told -match $counts).Count -eq 1) ($told -join ' | ')
    $after = @{ $board = (Sums $board); $other = (Sums $other) }; "  results on the server after: $board $($after[$board] -join ' '), $other $($after[$other] -join ' ')"
    if ($Kind -eq 'address') {
        $now = Points; "  points before: $points"; "  points after:  $now"
        Result 'neither leaderboard has a result or a point more' ($now -and $now -ceq $points) "before $points; after $now"
    } else {
    $one = @($all | Where-Object { $after[$board][$_ - 1] -eq $before[$board][$_ - 1] + 1 })
    Result "each pilot has one result more on the $match leaderboard" ($one.Count -eq $Players) "before $($before[$board] -join ' '), after $($after[$board] -join ' ')"
    Result 'and none on the other' (-not (Compare-Object $before[$other] $after[$other] -SyncWindow 0)) "before $($before[$other] -join ' '), after $($after[$other] -join ' ')"
    }
    # --- the statistics: the shots each copy says it counted, and what it flew ---
    $bad = @(foreach ($n in $all) {
        $f = Last-In $n "match over: flown '([^']*)', (\d+) shots, (\d+) parts: (.*)$"
        $said = @(Select-String -LiteralPath (Log-Of $n) -Pattern 'state: shot (\d+) ').Count
        "  copy ${n}: $($f.Value)" | Write-Host
        $s = Ask "/v1/pilots/$(Name-Of $n)/statistics?game=ac4"
        if (-not $f) { "copy ${n}: nothing flown" } elseif ([int]$f.Groups[2].Value -lt 1 -or -not $said) { "copy ${n}: $($f.Groups[2].Value) shots" }
        elseif ([int]$f.Groups[3].Value -lt 11) { "copy ${n}: $($f.Groups[3].Value) parts" }
        elseif (-not $s -or $s.shots -lt [int]$f.Groups[2].Value -or -not @($s.parts).Count -or @($s.schematics | ForEach-Object { $_.name }) -cnotcontains $f.Groups[1].Value) { "copy ${n}: the server has $($s | ConvertTo-Json -Compress -Depth 4)" }
    })
    Result 'the pilots'' statistics have the shots, the parts and the schematic of the match' (-not $bad.Count) ($bad -join ' | ')
    if ($Kind -eq 'duel') {
        # --- the results (A goes on) to the lobby, the notice, out of it, LEADERBOARDS, 1 VS 1 ---
        $end = (Get-Date).AddSeconds(90); $note = @()
        while ($note.Count -lt 2 -and (Get-Date) -lt $end) {
            foreach ($n in $all | Where-Object { $_ -notin $note }) { On-Copy $n; if (Last-In $n 'overlay: RANKED MATCH, row') { $note += $n } elseif ((Ac4-Focus) -notin '1B8A', '1B9F', '1BA0') { Nav-Keys 'space' } }
            Start-Sleep -Seconds 1
        }
        Result 'both are told in the lobby that the match is over' ($note.Count -eq 2) "told: $($note -join ', ')"
        On-Copy 1; Start-Sleep -Milliseconds 700; Nav-Keys 'backspace'; Start-Sleep -Seconds 1; $end = (Get-Date).AddSeconds(60); $left = $false
        while ((Ac4-Focus) -notin '1B6C', '1B6D', '1B6E', '1B6F' -and (Get-Date) -lt $end) {   # (RETURN, its question, and up to ONLINE's menu)
            $f = Ac4-Focus; "  copy 1 goes back: highlight on $f"
            if ($f -in '1B8A', '1B8F', '1B90', '1B91', '1B9F', '1BA0' -and -not $left) { $null = Ac4-FocusTo '1B94'; Nav-Keys 'space'; $left = $true } elseif ($f -in '2', '7') { Nav-Keys 'left'; Start-Sleep -Milliseconds 400; Nav-Keys 'space' }
            elseif ($f -in '1', '6') { Nav-Keys 'space' } elseif ($f -in '1B58', '1B59', '1B5B') { $null = Ac4-FocusTo '1B58' 'up'; Nav-Keys 'space' } elseif ($f -in '1B78', '1B79', '1B7A', '1B76', '1B77') { Nav-Keys 'backspace' } else { $left = $false }
            Start-Sleep -Milliseconds 1200
        }
        Start-Sleep -Milliseconds 800; Go '1B6F'
        $end = (Get-Date).AddSeconds(10); while ((Get-Date) -lt $end -and (Ac4-Overlay) -notmatch '^LEADERBOARDS, row 0') { Start-Sleep -Milliseconds 100 }
        Start-Sleep -Milliseconds 500; $two = Ac4-Overlay; Nav-Keys 'space'
        $rows = Wait-In 1 'online: the ranking: ([1-9]\d*) rows from' 20
        $listed_rows = @(Ask '/v1/leaderboard?game=ac4&limit=100&board=duel').Count
        Result 'LEADERBOARDS asks which, and 1 VS 1 shows the server''s rows' ($two -match '^LEADERBOARDS, row 0' -and $rows -and [int]$rows.Groups[1].Value -eq $listed_rows) "'$two'; $($rows.Value), the server has $listed_rows"
        Start-Sleep -Seconds 2; Nav-Shot 'ranked\board' | Out-Null
    }
    $titles = @($all | ForEach-Object { Ac4-JudgeTitles (Log-Of $_) "copy $_" 'RANKED MATCH' })
    Result 'the screens on the way say RANKED MATCH, not SYSTEM LINK' (-not $titles.Count) ($titles -join '; ')
    Result 'no copy closed or crashed' (@($all | Where-Object { Get-Process -Id $id[$_] -ErrorAction SilentlyContinue }).Count -eq $Players -and -not @($all | Where-Object { Select-String -LiteralPath (Log-Of $_) -Pattern '\[ac4\] crash:' -Quiet }).Count)
} catch { "stopped: $_"; foreach ($n in $all) { if ($id[$n]) { On-Copy $n; Nav-Shot "ranked\${Kind}_stuck$n" | Out-Null } } } finally {
    foreach ($n in $all) { if ($id[$n]) { Stop-Process -Id $id[$n] -Force -ErrorAction SilentlyContinue }; Copy-Item (Log-Of $n) "$work\${Kind}_copy$n.log" -ErrorAction SilentlyContinue }
    Nav-PadsStop
}
if ($script:results -ne $Declared) { "this run gave $($script:results) results, but the script declares $Declared"; exit 1000 }
exit $script:fails
