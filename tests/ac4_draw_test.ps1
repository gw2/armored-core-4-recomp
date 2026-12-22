# A match that ends in a draw, ONLINE through the matchmaking server: two copies on the same save (two identical ACs, tools\mp2.ps1 -SameSave) go
# through the real menus into one lobby, READY, START, and then nobody touches a pad until the time, the shortest there is (3 minutes), is up. Both have all their AP: a draw.
# It must be one on both copies, both must report it, and the server must count it: one more draw for each pilot, no win and no loss, and a
# draw as the latest match on the pilot's page.
#
#   powershell -File tools\run_tests.ps1 -Draw        (this file is run by it; as long as the shortest match, 3 minutes, and the menus)
#   ... -Count   prints how many results it gives, and runs nothing
param([string]$Server = 'acmp.duckdns.org', [switch]$Count)
$Declared = 8
if ($Count) { $Declared; exit 0 }
$root = Split-Path $PSScriptRoot -Parent
$script:n = 0; $script:fails = 0
function Result([string]$name, [bool]$ok, [string]$why = '') { $script:n++; if ($ok) { "PASS  $name" } else { $script:fails++; "FAIL  $name$(if ($why) { " : $why" })" } }
. "$root\tools\ac4_match_check.ps1"
# (both pilots are called Heero: what the server answers for that name is one of the two. PLAYER MATCH is unranked: its matches are in the pilots' records,
# and on no leaderboard)
function Record { $h = Invoke-RestMethod -Uri "https://$Server/v1/pilots/Heero?limit=1&game=ac4" -TimeoutSec 15
    $rows = @(Invoke-RestMethod -Uri "https://$Server/v1/leaderboard?limit=100&game=ac4" -TimeoutSec 15 | ForEach-Object { $_ } | Where-Object { $_.name -eq 'Heero' })
    @{ Draws = $h.draws; Wins = $h.wins; Losses = $h.losses; Ranked = "$(@($rows | ForEach-Object { "$($_.rating)/$($_.battles)" }) -join ' ')" } }
function Say($r) { "$($r.Draws) draws, $($r.Wins) wins, $($r.Losses) losses, on the leaderboard '$($r.Ranked)'" }
$logs = @("$env:USERPROFILE\ac4_prof_a\a.log", "$env:USERPROFILE\ac4_prof_b\b.log"); $ids = @()
$env:NAV_PADS_OWNER = "$PID"
try {
    $was = Record
    $out = @(& powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\mp2.ps1" -SameSave -Online -Server $Server -ShortTime -Ready 2>&1); $out | ForEach-Object { "  $_" }
    $ids = @(Get-Content "$root\work\mp2_pids.txt" | ForEach-Object { [int]$_ })
    Result 'both copies are in the lobby, READY, and the match is started' ($out -match '^A: in the lobby' -and $out -match '^B: in the lobby' -and $out -match 'START pressed')
    $end = (Get-Date).AddMinutes(12)
    while ((Get-Date) -lt $end -and @($ids | Where-Object { Get-Process -Id $_ -ErrorAction SilentlyContinue }).Count -eq 2 -and -not ((Ac4-ReadResult $logs[0]) -and (Ac4-ReadResult $logs[1]))) { Start-Sleep -Seconds 1 }
    $a = Ac4-ReadResult $logs[0]; $b = Ac4-ReadResult $logs[1]
    foreach ($r in @(@('A', $a), @('B', $b))) { if ($r[1]) { "  $($r[0])'s result: $($r[1].Outcome), AP $($r[1].Ap), $($r[1].Kills) destroyed, $($r[1].Seconds) s" } }
    Result 'the match is a draw on both copies' ($a -and $b -and $a.Outcome -eq 'draw' -and $b.Outcome -eq 'draw') "A: $($a.Outcome), B: $($b.Outcome)"
    Result 'nobody was hit: both have the same AP, and nobody was destroyed' ($a -and $b -and $a.Ap -gt 0 -and $a.Ap -eq $b.Ap -and -not $a.Kills -and -not $b.Kills) "A $($a.Ap), B $($b.Ap)"
    Result 'and it lasted its whole time, 3 minutes' ($a -and $b -and $a.Seconds -ge 175 -and $a.Seconds -le 185 -and [math]::Abs($a.Seconds - $b.Seconds) -le 2) "$($a.Seconds) s and $($b.Seconds) s"
    $end = (Get-Date).AddSeconds(40)
    do { $said = @($logs | ForEach-Object { "$(Select-String -LiteralPath $_ -Pattern 'online: result \w+ reported for match.*$' | Select-Object -Last 1 | ForEach-Object { $_.Matches[0].Value })" }); if (@($said | Where-Object { $_ }).Count -eq 2) { break }; Start-Sleep -Milliseconds 500 } while ((Get-Date) -lt $end)
    Result 'both copies report a draw, and the server takes both' (@($said | Where-Object { $_ -match 'result draw reported .*status 200' }).Count -eq 2) ($said -join ' | ')
    Result 'the second report counts the match' (@($said | Where-Object { $_ -match '"counted"' }).Count -eq 1) ($said -join ' | ')
    do { $now = Record; if ($now.Draws -ge $was.Draws + 1) { break }; Start-Sleep -Seconds 2 } while ((Get-Date) -lt $end)
    Result 'the pilot''s record has one more draw, and no win or loss, and the leaderboard is as before' ($now.Draws -eq $was.Draws + 1 -and $now.Wins -eq $was.Wins -and $now.Losses -eq $was.Losses -and $now.Ranked -eq $was.Ranked) "before: $(Say $was); now: $(Say $now)"
    $page = Invoke-RestMethod -Uri "https://$Server/v1/pilots/Heero?limit=1&game=ac4" -TimeoutSec 15
    Result 'the pilot''s page has it as the latest match' ($page.draws -gt 0 -and @($page.recent)[0].outcome -eq 'draw') "$($page | ConvertTo-Json -Compress -Depth 4)"
} finally {
    if ($ids.Count) { Stop-Process -Id $ids -Force -ErrorAction SilentlyContinue }
    . "$root\tools\nav.ps1"; Nav-PadsStop
}
if ($script:n -ne $Declared) { "this run gave $($script:n) results, but the script declares $Declared"; exit 1000 }
exit $script:fails
