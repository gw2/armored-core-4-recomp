# A rematch: two ONLINE matches one after the other in the same lobby, through the real menus and the matchmaking server (tools\mp2.ps1, and its
# -Next for the second). Each is fought to its end, with one winner, the same on both copies, and the server counts each of them: by its answers
# to the two reports, and by what the two pilots' pages say afterwards.
#
#   powershell -File tools\run_tests.ps1 -Rematch        (this file is run by it)
#   ... -Count   prints how many results it gives, and runs nothing
param([string]$Server = 'acmp.duckdns.org', [switch]$Count)
$Declared = 7
if ($Count) { $Declared; exit 0 }
$root = Split-Path $PSScriptRoot -Parent
. "$root\tools\pair.ps1"
. "$root\tools\ac4_match_check.ps1"
$script:n = 0; $script:fails = 0
function Result([string]$name, [bool]$ok, [string]$why = '') { $script:n++; if ($ok) { "PASS  $name$(if ($why) { "  ($why)" })" } else { $script:fails++; "FAIL  $name$(if ($why) { " : $why" })" } }
$logs = [ordered]@{ A = (Pair-Log a); B = (Pair-Log b) }; $from = @{ A = 0L; B = 0L }
function Since([string]$c) { $s = [IO.File]::Open($logs[$c], 'Open', 'Read', 'ReadWrite,Delete'); try { [void]$s.Seek([math]::Min($from[$c], $s.Length), 'Begin'); (New-Object IO.StreamReader($s, [Text.Encoding]::UTF8)).ReadToEnd() } finally { $s.Close() } }
# What the server said to both copies' results of the match in hand: the lobby's number on the server, and how often it was counted.
function Counted {
    $end = (Get-Date).AddSeconds(30)
    do { $said = @(foreach ($c in 'A', 'B') { [regex]::Matches((Since $c), 'result (?:win|loss|draw) reported for match (\w+): status (\d+) (.*)') }); if ($said.Count -ge 2) { break }; Start-Sleep -Milliseconds 500 } while ((Get-Date) -lt $end)
    $rooms = @($said | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
    [pscustomobject]@{ Room = $rooms -join ' and '; Ok = $said.Count -eq 2 -and $rooms.Count -eq 1 -and @($said | Where-Object { $_.Groups[2].Value -eq '200' }).Count -eq 2 -and @($said | Where-Object { $_.Groups[3].Value -match '"status": ?"counted"' }).Count -eq 1
                       Says = (@($said | ForEach-Object { $_.Value.Trim() }) -join ' | ') }
}
# The two pilots' matches on their pages, both together, by the names the server gave them (they stand in the lobby's list of the other copy).
$names = 'PilotA', 'PilotB'; if ($PairNo -eq 2) { $names = 'PilotC', 'PilotD' }
function Battles {
    $sum = @{ battles = 0; wins = 0; losses = 0 }
    foreach ($name in $names) { foreach ($k in @('') + @(2..9 | ForEach-Object { " $_" })) {
        try { $p = Invoke-RestMethod -Uri "https://$Server/v1/pilots/$([uri]::EscapeDataString("$name$k"))?limit=1&game=ac4" -TimeoutSec 15; foreach ($f in @($sum.Keys)) { $sum[$f] += [int]$p.$f } }
        catch { if ("$_" -notmatch 'no such pilot' -and $_.Exception.Response.StatusCode.value__ -ne 404) { throw } }
    } }
    $sum
}
$env:NAV_PADS_OWNER = "$PID"; $ids = @()
try {
    $was = Battles
    $out = @(& "$root\tools\mp2.ps1" -Online -Server $Server -Ready -Fight -Result *>&1 | ForEach-Object { "$_" }); $out | ForEach-Object { "  $_" }; $text = $out -join "`n"
    $ids = @(Get-Content (Pair-Pids) | ForEach-Object { [int]$_ })
    $ok = $text -match '(?m)^MATCH OK' -and $text -notmatch '(?m)^MATCH BAD'
    Result 'the first match is fought to its end, the same on both' $ok "$([regex]::Match($text, '(?m)^MATCH .*$').Value)"
    $one = Counted; Result 'the server counts it' $one.Ok $one.Says
    if (-not $ok) { throw 'no first match' }
    function To-Lobby {   # (both at once, through the results, as a player goes)
        $run = @(foreach ($c in 'A', 'B') { $w = Start-Process powershell -PassThru -WindowStyle Hidden -RedirectStandardOutput "$root\work\$(Pair-Name "rematch_$c").txt" -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$root\tools\mp2.ps1`"", '-Phase', 'lobby', '-Copy', $c, '-CopyPid', $ids[[int]($c -eq 'B')], '-Online'; $null = $w.Handle; $w })
        $run | Wait-Process -Timeout 120 -ErrorAction SilentlyContinue
        foreach ($c in 'A', 'B') { Get-Content "$root\work\$(Pair-Name "rematch_$c").txt" -ErrorAction SilentlyContinue | ForEach-Object { Write-Host "  $_" } }
        return -not @($run | Where-Object { -not $_.HasExited -or $_.ExitCode }).Count
    }
    if (-not (To-Lobby)) { throw 'not both copies came back to the lobby' }
    foreach ($c in 'A', 'B') { $from[$c] = (Get-Item -LiteralPath $logs[$c]).Length }
    $out = @(& "$root\tools\mp2.ps1" -Next -Online -Server $Server -Ready -Fight *>&1 | ForEach-Object { "$_" }); $out | ForEach-Object { "  $_" }; $text = $out -join "`n"
    Result 'READY on both in the same lobby, and the second match begins' ($text -match 'both pilots fly') ''
    $end = (Get-Date).AddMinutes(6)
    while ((Get-Date) -lt $end -and @($ids | Where-Object { Get-Process -Id $_ -ErrorAction SilentlyContinue }).Count -eq 2 -and -not ((Since 'A') -match 'match over.*: slot' -and (Since 'B') -match 'match over.*: slot')) { Start-Sleep -Seconds 1 }
    $two = Counted   # (its lines come after the result's, and the word about the other pilot before it)
    $part = @{}; foreach ($c in 'A', 'B') { $part[$c] = "$root\work\$(Pair-Name "rematch_$c").log"; [IO.File]::WriteAllText($part[$c], (Since $c)) }
    $bad = @(Ac4-MatchResult $part.A $part.B -Minutes 0)
    Result 'it is fought to its end too, the same on both' (-not $bad.Count) ($bad -join '; ')
    Result 'the server counts it as another match of that lobby' ($two.Ok -and $two.Room -eq $one.Room) "first $($one.Room); $($two.Says)"
    $end = (Get-Date).AddSeconds(20); do { $now = Battles; if ($now.battles -ge $was.battles + 4) { break }; Start-Sleep -Seconds 6 } while ((Get-Date) -lt $end)
    Result 'both matches are on the pilots'' pages: two more for each, two wins and two losses in all' ($now.battles -eq $was.battles + 4 -and $now.wins -eq $was.wins + 2 -and $now.losses -eq $was.losses + 2) "matches $($was.battles) -> $($now.battles), wins $($was.wins) -> $($now.wins), losses $($was.losses) -> $($now.losses)"
    $back = To-Lobby
    Result 'both are in the lobby once more, and neither crashed' ($back -and -not (Select-String -LiteralPath $logs.A, $logs.B -Pattern '\[ac4\] crash:' -Quiet)) ''
} catch { "stopped: $_" } finally {
    if ($ids.Count) { Get-Process -Id $ids -ErrorAction SilentlyContinue | Where-Object ProcessName -eq 'ac4' | Stop-Process -Force }
    . "$root\tools\nav.ps1"; Nav-PadsStop
}
if ($script:n -ne $Declared) { "this run gave $($script:n) results, but the script declares $Declared"; exit 1000 }
exit $script:fails
