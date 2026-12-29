# The result of a multiplayer match, from both copies' logs (dot-sourced by the multiplayer tests). A match counts as played only when
# both copies show gameplay, both reach MATCH RESULTS, and the results fit each other: two pilots, one win and one loss (a draw fails:
# on 2026-12-15 a match ended at once as a 0:00 draw, and a test that only waited for "match over" passed it), the winner with more AP
# than the loser, and the same match time on both, of at least -MinSeconds.
#
#   Ac4-MatchResult $logA $logB [-Minutes 6] [-Pids a, b]   waits for both results; returns what is wrong (nothing: a real match)
#   Ac4-ReadResult $log     one copy's result: @{ Outcome; Ap; Kills; Deaths; Seconds; Pilots }, or $null
#   Ac4-ReadAp $log         the AP lines of one copy's match: @{ Mine; Other }, lists, the first to the last
#   Ac4-JudgeFight $a $b    what is wrong with the fight by both copies' AP lines: both pilots hit, and one shot down step by step (a pilot who
#                           walks off the battlefield goes from the AP they have to 0 at once; every match until 2026-12-19 ended so)
#   Ac4-JudgeShotDown $l    what is wrong with a match of any number of pilots by all its copies' logs: every pilot who lost was shot down. (A match that
#                           ran out the clock has a winner too, the team with more AP: one passed the team test on 2026-12-26)
#   Ac4-JudgeWatch $log 'A' what is wrong with the cheat detection's word about the other pilots, who are honest
#   Ac4-JudgeTitles $log 'A' 'PLAYER MATCH'[, ...]   what is wrong with the titles of the two screens ONLINE shares with SYSTEM LINK (ENTER MATCH / CREATE
#                           MATCH, and CREATE MATCH's RULES): these with ONLINE, each at least once; SYSTEM LINK without it
#   Ac4-JudgeSeen $log 'A'  what is wrong with how the copy drew the other AC: it is on the screen whenever the own AC faces it
#   Ac4-JudgeResults $a $b  what is wrong with two results (no game: tests\run_tests_selftest.ps1 tries it)
# The game's line (ac4\src\ac4_online.cpp): "match over...: slot 0 of 2: win, AP 31692, 1 destroyed, 142 s", ONLINE always, SYSTEM LINK with
# ac4_log_state.
function Ac4-ReadResult([string]$Log) {
    $m = Select-String -LiteralPath $Log -Pattern 'match over.*: slot (\d+) of (\d+): (win|loss|draw), AP (\d+), (\d+) destroyed, (\d+) s' -ErrorAction SilentlyContinue | Select-Object -Last 1
    if (-not $m) { return $null }
    $g = $m.Matches[0].Groups
    return @{ Pilots = [int]$g[2].Value; Outcome = $g[3].Value; Ap = [int64]$g[4].Value; Kills = [int]$g[5].Value; Seconds = [int]$g[6].Value }
}
function Ac4-JudgeResults($A, $B, [int]$MinSeconds = 5) {
    if (-not $A) { 'A has no match result' }
    if (-not $B) { 'B has no match result' }
    if (-not $A -or -not $B) { return }
    if ($A.Pilots -ne 2 -or $B.Pilots -ne 2) { "the match had $($A.Pilots) pilots for A and $($B.Pilots) for B, not 2" }
    if (((@($A.Outcome, $B.Outcome) | Sort-Object) -join ' ') -ne 'loss win') { "the results are $($A.Outcome) (A) and $($B.Outcome) (B), not one win and one loss" }
    else {
        $w, $l = if ($A.Outcome -eq 'win') { $A, $B } else { $B, $A }
        if ($w.Ap -le $l.Ap) { "the winner has AP $($w.Ap), the loser $($l.Ap)" }
    }
    if ($A.Seconds -lt $MinSeconds -or $B.Seconds -lt $MinSeconds) { "the match took $($A.Seconds) s (A) and $($B.Seconds) s (B): no real match" }
    if ([math]::Abs($A.Seconds - $B.Seconds) -gt 2) { "the match time is $($A.Seconds) s on A and $($B.Seconds) s on B" }
}
function Ac4-ReadAp([string]$Log) {
    $res = Select-String -LiteralPath $Log -Pattern 'match over.*: slot (\d+) of' -ErrorAction SilentlyContinue | Select-Object -Last 1
    $me = if ($res) { [int]$res.Matches[0].Groups[1].Value } else { 0 }
    $ap = @(Select-String -LiteralPath $Log -Pattern 'state: match AP (\d+) (\d+)\s*$' -ErrorAction SilentlyContinue | ForEach-Object { , @([int]$_.Matches[0].Groups[1].Value, [int]$_.Matches[0].Groups[2].Value) })
    # (up to the moment a pilot is down: the match is decided then. Shots still in the air can destroy the winner too a second later, 2026-12-20)
    for ($i = 0; $i -lt $ap.Count; $i++) { if ($ap[$i][0] -le 0 -or $ap[$i][1] -le 0) { $ap = @($ap[0..$i]); break } }
    return @{ Mine = @($ap | ForEach-Object { $_[$me] }); Other = @($ap | ForEach-Object { $_[1 - $me] }) }
}
function Ac4-JudgeFight($A, $B) {
    foreach ($c in @(@('A', $A, 'A', 'B'), @('B', $B, 'B', 'A'))) {   # (each copy saw both pilots)
        $sides = @(@($c[2], @($c[1].Mine)), @($c[3], @($c[1].Other)))
        $down = 0
        foreach ($s in $sides) {
            $list = @($s[1])
            if ($list.Count -lt 2) { "$($c[0])'s log has no AP of pilot $($s[0]) during the match"; continue }
            $full = $list[0]
            $hits = 0; for ($i = 1; $i -lt $list.Count; $i++) { if ($list[$i] -lt $list[$i - 1] -and $list[$i] -gt 0) { $hits++ } }
            if (-not $hits) { "pilot $($s[0]) was never hit by a shot (by $($c[0])'s log)" }
            $left = @($list | Where-Object { $_ -gt 0 })
            if ($list[-1] -le 0) {
                $down++
                if ($left[-1] -gt $full / 2) { "pilot $($s[0]) went from AP $($left[-1]) of $full to 0 at once: not shot down (by $($c[0])'s log)" }
            }
        }
        if ($down -ne 1) { "$down pilots were destroyed by $($c[0])'s log, not 1" }
    }
}
function Ac4-JudgeShotDown([string[]]$Logs) {   # (the logs of all copies, in the order of the copies: a copy's AP line has its own pilot at its slot, the others in their order)
    $res = @(foreach ($l in $Logs) { $r = Select-String -LiteralPath $l -Pattern 'match over.*: slot (\d+) of (\d+): (win|loss|draw), AP (\d+), \d+ destroyed, (\d+) s' -ErrorAction SilentlyContinue | Select-Object -Last 1; if ($r) { , $r.Matches[0].Groups } else { , $null } })
    if (@($res | Where-Object { $_ }).Count -ne $Logs.Count) { 'not every copy has a match result'; return }
    $lost = @(0..($Logs.Count - 1) | Where-Object { $res[$_][3].Value -ne 'win' })
    for ($n = 0; $n -lt $Logs.Count; $n++) {
        $line = Select-String -LiteralPath $Logs[$n] -Pattern 'state: match AP((?: -?\d+)+)' -ErrorAction SilentlyContinue | Select-Object -Last 1
        if (-not $line) { "copy $($n + 1) has no AP of the match"; continue }
        $ap = @($line.Matches[0].Groups[1].Value.Trim() -split ' ' | ForEach-Object { [int]$_ }); $me = [int]$res[$n][1].Value
        if ($ap.Count -ne $Logs.Count) { "copy $($n + 1) has the AP of $($ap.Count) pilots, not $($Logs.Count)"; continue }
        $others = @(0..($ap.Count - 1) | Where-Object { $_ -ne $me }); $k = 0
        $of = @(for ($i = 0; $i -lt $ap.Count; $i++) { if ($i -eq $n) { $ap[$me] } else { $ap[$others[$k]]; $k++ } })
        $up = @($lost | Where-Object { $of[$_] -gt 0 })
        if ($up.Count) { "by copy $($n + 1)'s log the match took $($res[$n][5].Value) s and pilots who did not win were never shot down: $(($up | ForEach-Object { "copy $($_ + 1) with AP $($of[$_])" }) -join ', ')" }
    }
}
function Ac4-JudgeWatch([string]$Log, [string]$Copy) {   # (the cheat detection, on honest pilots: it must have watched, and seen nothing wrong)
    $w = @(Select-String -LiteralPath $Log -Pattern 'watch: the pilot at \d+: .*' -ErrorAction SilentlyContinue | ForEach-Object { $_.Matches[0].Value })
    if (-not $w.Count) { "$Copy did not watch the other pilot for cheating" }
    foreach ($l in @($w | Where-Object { $_ -match 'CHEATING' })) { "$Copy says an honest pilot cheats: $l" }
}
function Ac4-JudgeTitles([string]$Log, [string]$Copy, [string[]]$Online = @()) {   # (the game's lines: which title is drawn on page 3 and 6, when it changes; and the page that is up)
    $title = @{}; $page = ''; $on = $false; $seen = @(); $wrong = @()
    foreach ($l in @(Select-String -LiteralPath $Log -Pattern "state: title of page (\d) '([^']*)'", 'online: scene \w+ state: page (\d+) ', 'online: (hosting on port|searching through the server|opening a trade|ranked: opponents found)', 'online: left' -ErrorAction SilentlyContinue)) {
        $g = $l.Matches[0].Groups; $told = $l.Matches[0].Value
        if ($told -eq 'online: left') { $on = $false; continue }
        if ($told -notlike '*page*') { $on = $true; continue }
        if ($told -like 'state: title*') { $title[$g[1].Value] = $g[2].Value; if ($page -ne $g[1].Value) { continue } } else { $page = $g[1].Value }
        if ($page -notin '3', '6') { continue }
        $now = "$($title[$page])"; $seen += $now
        if ($now -notin $(if ($on) { $Online } else { 'SYSTEM LINK' })) { $wrong += "$Copy's page $page has the title '$now' $(if ($on) { 'with ONLINE' } else { 'without ONLINE' })" }
    }
    $wrong | Select-Object -Unique
    foreach ($t in $(if ($Online) { $Online } else { 'SYSTEM LINK' })) { if ($seen -notcontains $t) { "$Copy never showed the title $t" } }
}
# The game's line, five times a second (ac4\src\ac4_online.cpp): "state: enemy drawn <models> at <x> <y>, <metres> m, <degrees>": how many of the other
# AC's models the game drew in the picture the player sees, and how far to the side of straight ahead it is. While the other AC is beside the picture
# (the camera turns ahead of the AC) the line is "state: enemy outside the picture, ...", which counts for nothing here.
function Ac4-JudgeSeen([string]$Log, [string]$Copy) {
    $ahead = @(Select-String -LiteralPath $Log -Pattern 'state: enemy drawn (\d+)(?: at -?\d+ -?\d+)?, (\d+) m, (-?\d+)\s*$' -ErrorAction SilentlyContinue | ForEach-Object { , $_.Matches[0].Groups } | Where-Object { [math]::Abs([int]$_[3].Value) -le 20 })
    $seen = @($ahead | Where-Object { [int]$_[1].Value -gt 0 })
    if ($ahead.Count -lt 5) { "$Copy faced the other AC only $($ahead.Count) times by its log: no saying whether it was on the screen" }
    elseif ($seen.Count -lt $ahead.Count / 2) { "$Copy faced the other AC $($ahead.Count) times, and it was on the screen only $($seen.Count) times" }
}
function Ac4-MatchResult([string]$LogA, [string]$LogB, [int]$Minutes = 6, [int[]]$Pids = @()) {
    $has = { param($log, $what) [bool](Select-String -LiteralPath $log -SimpleMatch $what -Quiet -ErrorAction SilentlyContinue) }
    $end = (Get-Date).AddMinutes($Minutes); $gone = $false
    # (ends as soon as both have a result, or a copy is gone)
    while ((Get-Date) -lt $end -and -not $gone -and -not ((& $has $LogA 'match over') -and (& $has $LogB 'match over'))) {
        if ($Pids.Count) { $gone = @($Pids | Where-Object { Get-Process -Id $_ -ErrorAction SilentlyContinue }).Count -lt $Pids.Count }
        Start-Sleep -Seconds 1
    }
    if ($gone) { 'a copy closed during the match' }
    foreach ($c in @(@('A', $LogA), @('B', $LogB))) { if (-not (& $has $c[1] 'picture: gameplay')) { "$($c[0]) never showed the match" } }
    $a = Ac4-ReadResult $LogA; $b = Ac4-ReadResult $LogB
    foreach ($r in @(@('A', $a), @('B', $b))) { if ($r[1]) { Write-Host "  $($r[0])'s result: $($r[1].Outcome), AP $($r[1].Ap), $($r[1].Kills) destroyed, $($r[1].Seconds) s" } }
    $wrong = @(Ac4-JudgeResults $a $b) + @(Ac4-JudgeFight (Ac4-ReadAp $LogA) (Ac4-ReadAp $LogB)) + @(Ac4-JudgeWatch $LogA 'A') + @(Ac4-JudgeWatch $LogB 'B') + @(Ac4-JudgeSeen $LogA 'A') + @(Ac4-JudgeSeen $LogB 'B')
    if ($wrong.Count) { $t = Get-Date -Format HHmmss; Copy-Item $LogA "$PSScriptRoot\..\work\bad_match_${t}_A.log"; Copy-Item $LogB "$PSScriptRoot\..\work\bad_match_${t}_B.log" }   # (for the cause: the next start of the game deletes them)
    $wrong
}
