# Two identical pilots: both copies on the same save (mp2.ps1 -SameSave, pilot Heero Yuy), through the real menus with a virtual
# pad each, into the lobby, READY, START, a fight to the end of the match, then the results. Part of the standard multiplayer tests.
#   tools\same_save_test.ps1 -Lan                                SYSTEM LINK over the test LAN adapter (tools\test_lan.ps1)
#   tools\same_save_test.ps1 -Server acmp.duckdns.org            ONLINE through that matchmaking server; the leaderboard is read after
# Screenshots: work\same_<lobby|end>_<a|b>.png (and mp2_a / mp2_b from the lobby). It ends with PASS or FAIL lines.
param([switch]$Lan, [string]$Server = '', [int]$MatchMinutes = 7)
$root = Split-Path $PSScriptRoot -Parent
if (-not $Lan -and -not $Server) { throw 'give -Lan or -Server' }
$mp = @('-SameSave', '-Ready', '-Fight') + $(if ($Lan) { @('-Lan') } else { @('-Online', '-Server', $Server) })
$env:NAV_PADS_OWNER = "$PID"   # (mp2.ps1's pads hold the fight after mp2 has returned: they are this script's, and quit when it ends)
# (the two pilots' record on the server, "Heero" and, as a name is only given once, "Heero" with a number: PLAYER MATCH is unranked: the same after the match, which the server counts for the statistics only)
function Heero-Record { $h = @(Invoke-RestMethod -Uri "https://$Server/v1/leaderboard?limit=50&game=ac4" -TimeoutSec 15 | ForEach-Object { $_ } | Where-Object { $_.name -match '^Heero( \d+)?$' }); @{ Wins = [int]($h | Measure-Object wins -Sum).Sum; Losses = [int]($h | Measure-Object losses -Sum).Sum; Rows = $h } }
$was = if ($Server) { try { Heero-Record } catch { $null } }
$out = & powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\mp2.ps1" @mp 2>&1
$out | ForEach-Object { "  $_" }
$fail = @()
if (-not ($out -match 'A: in the lobby')) { $fail += 'A did not reach the lobby' }
if (-not ($out -match 'B: in the lobby')) { $fail += 'B did not reach the lobby' }
if (-not ($out -match 'START pressed')) { $fail += 'the match was not started' }
. "$PSScriptRoot\pair.ps1"
$ids = Get-Content (Pair-Pids)
$logs = @((Pair-Log a -DefaultA), (Pair-Log b))
. "$PSScriptRoot\ac4_pad.ps1"
if (-not $fail) {
    # (the match to its end, judged: one win and one loss, the same match time; a draw fails)
    . "$PSScriptRoot\ac4_match_check.ps1"
    $fail += @(Ac4-MatchResult $logs[0] $logs[1] -Minutes $MatchMinutes -Pids ([int[]]$ids))
}
$env:NAV_PID = $ids[0]; Nav-Shot (Pair-Name 'same_end_a') | Out-Null
$env:NAV_PID = $ids[1]; Nav-Shot (Pair-Name 'same_end_b') | Out-Null
foreach ($l in $logs) { Select-String -Path $l -Pattern 'online: (result|match of)|match over' -ErrorAction SilentlyContinue | Select-Object -Last 2 | ForEach-Object { "  $(Split-Path $l -Leaf): $($_.Line.Substring($_.Line.IndexOf('[ac4]')))" } }
if ($Server) {
    try {
        # (the server counts a match once both copies have reported it: up to 30 s)
        $end = (Get-Date).AddSeconds(30)
        do { $now = Heero-Record; $told = @($logs | ForEach-Object { "$(Select-String -LiteralPath $_ -Pattern 'online: result \w+ reported for match .*' -ErrorAction SilentlyContinue | Select-Object -Last 1 | ForEach-Object { $_.Matches[0].Value })" }); $counted = @($told -match '"counted"').Count -eq 1; if (-not $counted) { Start-Sleep -Seconds 2 } } while (-not $counted -and (Get-Date) -lt $end)
        $now.Rows | ForEach-Object { "  leaderboard: rank $($_.rank) $($_.name) rating $($_.rating) wins $($_.wins) losses $($_.losses)" }
        if (-not $was) { $fail += 'the leaderboard could not be read before the match' }
        elseif (-not $fail -and -not $counted) { $fail += "the server did not count the match: $($told -join ' | ')" }
        elseif ($now.Wins -ne $was.Wins -or $now.Losses -ne $was.Losses) { $fail += "the leaderboard counted an unranked match: wins $($was.Wins) -> $($now.Wins), losses $($was.Losses) -> $($now.Losses)" }
    } catch { $fail += "the leaderboard could not be read: $_" }
}
Stop-Process -Id $ids -Force -ErrorAction SilentlyContinue
Nav-PadsStop   # (mp2.ps1's pads, held for the fight until now: let go, so they hold no controller slot after the test)
if ($fail) { $fail | ForEach-Object { "FAIL: $_" } } else { "PASS: both copies on the same save reached the lobby and played the match to its end, with one winner$(if ($Server) { ', counted by the server' })" }
