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
# (both sign up as Heero; the server gives a name once: they are "Heero" and "Heero <number>", or two with a number. PLAYER MATCH is unranked: its matches are in the pilots' records,
# and on no leaderboard)
function Record { $pages = @{}   # (each one's page, by the name; none yet for who has no match)
    foreach ($name in @('Heero') + @(2..9 | ForEach-Object { "Heero $_" })) { try { $pages[$name] = Invoke-RestMethod -Uri "https://$Server/v1/pilots/$([uri]::EscapeDataString($name))?limit=1&game=ac4" -TimeoutSec 15 } catch { if ("$_" -notmatch 'no such pilot' -and $_.Exception.Response.StatusCode.value__ -ne 404) { throw } } }
    $h = @{}; foreach ($k in 'draws', 'wins', 'losses') { $h[$k] = [int]($pages.Values | Measure-Object $k -Sum).Sum }
    $rows = @(Invoke-RestMethod -Uri "https://$Server/v1/leaderboard?limit=100&game=ac4" -TimeoutSec 15 | ForEach-Object { $_ } | Where-Object { $_.name -match '^Heero( \d+)?$' })
    @{ Pages = $pages; Draws = $h.draws; Wins = $h.wins; Losses = $h.losses; Ranked = "$(@($rows | ForEach-Object { "$($_.rating)/$($_.battles)" }) -join ' ')" } }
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
    do { $now = Record; if ($now.Draws -ge $was.Draws + 2) { break }; Start-Sleep -Seconds 2 } while ((Get-Date) -lt $end)
    Result 'each pilot''s record has one more draw, and no win or loss, and the leaderboard is as before' ($now.Draws -eq $was.Draws + 2 -and $now.Wins -eq $was.Wins -and $now.Losses -eq $was.Losses -and $now.Ranked -eq $was.Ranked) "before: $(Say $was); now: $(Say $now)"
    $played = @($now.Pages.Keys | Where-Object { $now.Pages[$_].draws -eq [int]$was.Pages[$_].draws + 1 } | Sort-Object)
    Result 'they are two pilots with a name each, and both pages have it as the latest match' ($played.Count -eq 2 -and -not @($played | Where-Object { @($now.Pages[$_].recent)[0].outcome -ne 'draw' }).Count) "one draw more: $($played -join ', '); $(@($played | ForEach-Object { $now.Pages[$_] | ConvertTo-Json -Compress -Depth 4 }) -join ' | ')"
} finally {
    if ($ids.Count) { Stop-Process -Id $ids -Force -ErrorAction SilentlyContinue }
    . "$root\tools\nav.ps1"; Nav-PadsStop
}
if ($script:n -ne $Declared) { "this run gave $($script:n) results, but the script declares $Declared"; exit 1000 }
exit $script:fails
