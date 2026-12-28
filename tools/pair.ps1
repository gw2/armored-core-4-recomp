# What a match of two game copies has for itself, so that two such matches can be played at the same time (dot-sourced by tools\mp2.ps1 and
# the match tests). The test queue says which of the two a test is (TEST_PAIR, X360 decomp\tools\test_queue.ps1): 1 on Armored Core 4's own row of
# windows, 2 on the other. Without it, as by hand, it is 1.
#   Pair-Log a|b [-DefaultA]   the log of copy A or B          Pair-Prof a|b    the folder of a copy that plays from a profile of the tests' own
#   Pair-Pids                  the file with both copies' process ids
#   Pair-Ip <n>                copy n's address ONLINE         Pair-Teams       the two kept pilots of the pair, of Team1 to 4 (%USERPROFILE%\ac4_team_online\<n>)
#   Pair-Port                  the port its host asks for ONLINE (5031, 5032)
#   Pair-Name <word>           a file or folder name of the test's: the second match's end with _2
#   Room-Turn, Room-Done       one match at a time makes its room ONLINE and has its players come in
#   Ac4-TakeRoom               on MATCH LIST: this test's match, chosen with the pad (whoever else has one on the list)
$script:PairNo = if ("$env:TEST_PAIR" -eq '2') { 2 } else { 1 }
$script:PairTag = if ($script:PairNo -eq 2) { '_2' } else { '' }
$script:PairRoot = Split-Path $PSScriptRoot -Parent
function Pair-Name([string]$Word) { "$Word$script:PairTag" }
function Pair-Pids { "$script:PairRoot\work\mp2_pids$script:PairTag.txt" }
function Pair-Prof([ValidateSet('a', 'b')][string]$Copy) { "$env:USERPROFILE\ac4_prof_$($Copy.ToLower())$script:PairTag" }
function Pair-Log([ValidateSet('a', 'b')][string]$Copy, [switch]$DefaultA) { if ($Copy -eq 'b' -or $DefaultA) { "$(Pair-Prof $Copy)\$($Copy.ToLower()).log" } else { "$script:PairRoot\ac4\run$script:PairTag.log" } }
# (For Answer's matches have 127.0.0.4 to .7, the test of the sealed match its .6 with ports of its own)
function Pair-Ip([int]$n) { "127.0.0.$(if ($script:PairNo -eq 2) { 7 + $n } else { $n })" }
# (never the usual 5003: a match by SYSTEM LINK cannot do without that one, as on the console, and the game stops when a match ONLINE beside it on the
# same PC has it: 2026-12-27)
function Pair-Port { 5030 + $script:PairNo }
function Pair-Teams { if ($script:PairNo -eq 2) { 3, 4 } else { 1, 2 } }
# The second match's profile folders: made once, from the first's, without what is a copy's own (its pilot on the server, its logs, what the
# damaged-data test left).
function Pair-MakeProf([ValidateSet('a', 'b')][string]$Copy, [string]$From = "$env:USERPROFILE\ac4_prof_$Copy") {
    $to = Pair-Prof $Copy
    if ($to -eq $From -or (Test-Path -LiteralPath $to)) { return }
    $new = "$to.new"; Remove-Item -LiteralPath $new -Recurse -Force -ErrorAction SilentlyContinue   # (under its name only once it is whole)
    New-Item -ItemType Directory -Force $new | Out-Null
    Get-ChildItem -LiteralPath $From | Where-Object { $_.Name -notmatch '^(online(_key)?\.txt|same|.*\.log|fuzz_inside.*)$' } | ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $new -Recurse -ErrorAction Stop }
    Rename-Item -LiteralPath $new (Split-Path $to -Leaf)
}
# The turn for a room: held from before a match is put on the server's list until its players are in: a full match is offered to nobody else.
# (Windows gives the turn back when the test ends, however it ends)
function Room-Turn([string]$Name = 'Local\ac_test_room_ac4', [int]$Seconds = 900) {
    if ($script:RoomTurn) { return }
    $one = New-Object Threading.Mutex $false, $Name; $mine = $false
    try { $mine = $one.WaitOne(0) } catch [Threading.AbandonedMutexException] { $mine = $true }
    if (-not $mine) {
        '  waiting for the other match to be in its room' | Out-Host
        try { $mine = $one.WaitOne($Seconds * 1000) } catch [Threading.AbandonedMutexException] { $mine = $true }
    }
    if (-not $mine) { $one.Dispose(); throw "the other match was not in its room after $Seconds s" }
    $script:RoomTurn = $one
}
function Room-Done { if ($script:RoomTurn) { $script:RoomTurn.ReleaseMutex(); $script:RoomTurn.Dispose(); $script:RoomTurn = $null } }
# The matches on the server's list, as a pilot of the test is told them ($Keys: files with a pilot's key, of which the first that is there is used), and
# the one of them that the host's log $Log says was listed last (Mine, nothing if it is not there).
function Room-List([string]$Server, [string]$Log, [string[]]$Keys) {
    $said = Select-String -LiteralPath $Log -Pattern 'matchmaking: listed as (\w+) on' | Select-Object -Last 1
    $file = @($Keys | Where-Object { Test-Path -LiteralPath $_ })[0]
    if (-not $said) { throw "no match was listed by $Log" }
    if (-not $file) { throw "no pilot's key to ask the server with ($($Keys -join ', '))" }
    $key = [regex]::Match((Get-Content -LiteralPath $file -Raw), '(?m)^key=(\S+)').Groups[1].Value
    $version = [regex]::Match((Get-Content "$script:PairRoot\ac4\src\ac4_online.cpp" -Raw), 'kProtocol = "([^"]+)"').Groups[1].Value
    $all = @(Invoke-RestMethod -Uri "https://$($Server -replace '#.*$', '')/v1/matches?version=$version&game=ac4" -Headers @{ 'X-Key' = $key } -TimeoutSec 15 | ForEach-Object { $_ })
    $id = $said.Matches[0].Groups[1].Value
    @{ All = $all; Mine = ($all | Where-Object { $_.id -eq $id } | Select-Object -First 1); Id = $id }
}
# On MATCH LIST: the match that the host's log $Log says was listed, by its host's name, chosen with the pad and entered. (Of several rows with that name
# the last, the newest: a room of an earlier test, whose game is closed, may still be listed for some seconds)
function Ac4-TakeRoom([string]$Server, [string]$Log, [string[]]$Keys, [int]$Seconds = 10) {
    $pilot = (Room-List $Server $Log $Keys).Mine.host_name; if (-not $pilot) { throw 'the match of this test is not on the server''s list' }
    $row = '^MATCH LIST, row (\d+), button -?\d+, of (\d+)(?:: ''(.*)'' ''[^'']*'' ''[^'']*'')?$'
    $end = (Get-Date).AddSeconds($Seconds); while ((Get-Date) -lt $end -and (Ac4-Overlay) -notmatch $row) { Start-Sleep -Milliseconds 100 }
    if ((Ac4-Overlay) -notmatch $row) { throw "the list of matches did not come up ($(Ac4-Overlay))" }
    $last = [int]$Matches[2] - 1; $why = Ac4-OverlayTo 'down' "^MATCH LIST, row $last," ($last + 5); if ($why) { throw $why }
    $seen = @()
    for ($r = $last; $r -ge 0; $r--) {
        $why = Ac4-OverlayTo 'up' "^MATCH LIST, row $r," 3; if ($why) { throw $why }
        $name = if ((Ac4-Overlay) -match $row) { $Matches[3] } else { '' }; $seen += $name
        if ($name -ceq $pilot) { Nav-Keys 'space' | Out-Null; "  on the list of $($last + 1): the match of '$name' is taken" | Out-Host; return }
    }
    throw "the match of '$pilot' is not on the list: $($seen -join ', ')"
}
# Waits until QUICK MATCH, which takes the list's first match, whoever's it is, would be given the match of this test: before it there can be, for
# some seconds, a room whose game is closed.
function Wait-FirstRoom([string]$Server, [string]$Log, [string[]]$Keys, [int]$Seconds = 90) {
    $end = (Get-Date).AddSeconds($Seconds)
    while ($true) {
        $l = Room-List $Server $Log $Keys
        if ($l.All.Count -and $l.All[0].id -eq $l.Id) { return }
        if ((Get-Date) -gt $end) { throw "QUICK MATCH would take another match than the test's: $(@($l.All | ForEach-Object { "$($_.host_name) ($($_.id))" }) -join ', ')" }
        Start-Sleep -Seconds 2
    }
}
