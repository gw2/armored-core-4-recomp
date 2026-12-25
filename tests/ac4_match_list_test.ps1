# ONLINE > PLAYER MATCH > CUSTOM MATCH: the list of matches, through the real menus and the matchmaking server. Copy A hosts a match (CREATE MATCH);
# two more are put on the server's list beside it (tests\list_rooms.py), so there is something to choose from; copy B opens the list and goes
# through it with its pad, its mouse with the wheel, and its keyboard: the rows, REFRESH, BACK, and JOIN, which brings it into A's lobby.
# Each row shows the ping of the match's host to the server: A's own, the 9999 ms one of the two says (its host has the widest name there can be: 24 times W), and "-" for the other, which says none.
# Every screen says its state in the log ("overlay: match list, row 1, button -1"). The two pads, mice and keyboards are the copies' own.
#
#   powershell -File tools\run_tests.ps1 -MatchList        (this file is run by it)
#   ... -Count   prints how many results it gives, and runs nothing
param([string]$Server = 'acmp.duckdns.org', [switch]$Count)
$Declared = 29
if ($Count) { $Declared; exit 0 }
$root = Split-Path $PSScriptRoot -Parent
$script:n = 0; $script:fails = 0
function Result([string]$name, [bool]$ok, [string]$why = '') { $script:n++; if ($ok) { "PASS  $name" } else { $script:fails++; "FAIL  $name$(if ($why) { " : $why" })" } }
$work = "$root\work\match_list"; New-Item -ItemType Directory -Force $work | Out-Null
$rooms = "$work\rooms.txt"; Set-Content $rooms '2' -Encoding ascii
$env:NAV_PADS_OWNER = "$PID"   # (mp2.ps1's pads stay when it has returned)
$helper = $null; $ids = @()
try {
    # --- A in its lobby, B on the PLAYER MATCH page ---
    $out = @(& powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\mp2.ps1" -Online -Server $Server -NoEnter 2>&1); $out | ForEach-Object { "  $_" }
    $ids = @(Get-Content "$root\work\mp2_pids.txt" | ForEach-Object { [int]$_ })
    Result 'A hosts a match and is in its lobby' ([bool]($out -match '^A: in the lobby'))
    $helper = Start-Process python -PassThru -WindowStyle Hidden -RedirectStandardOutput "$work\rooms.log" -RedirectStandardError "$work\rooms.err" -ArgumentList '-I', "`"$root\tests\list_rooms.py`"", $Server, "`"$rooms`""
    $end = (Get-Date).AddSeconds(20); while (@(Get-Content "$work\rooms.log" -ErrorAction SilentlyContinue | Where-Object { $_ -match '^listed' }).Count -lt 2 -and -not $helper.HasExited -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 200 }
    $env:NAV_PID = "$($ids[1])"; $env:NAV_PAD = '2'; $env:NAV_LOG = "$env:USERPROFILE\ac4_prof_b\b.log"
    . "$root\tools\ac4_pad.ps1"
    Nav-PadConnect
    $script:mark = 0
    function New-Lines { @(Get-Content $env:NAV_LOG | Select-Object -Skip $script:mark) }
    function Mark { $script:mark = @(Get-Content $env:NAV_LOG).Count }
    function Wait-New([string]$Rx, [int]$Seconds = 6) { $end = (Get-Date).AddSeconds($Seconds); do { if (@(New-Lines) -match $Rx) { return $true }; Start-Sleep -Milliseconds 150 } while ((Get-Date) -lt $end); return $false }
    function Last-Overlay { "$(@(New-Lines) -match '\[ac4\] overlay: ' | Select-Object -Last 1)" -replace '^.*\[ac4\] ', '' }
    # One step: does it, and wants this line of the log after it.
    function Step([string]$Name, [scriptblock]$Do, [string]$Rx, [int]$Seconds = 6) { Mark; & $Do | Out-Null; $ok = Wait-New $Rx $Seconds; Result $Name $ok "wanted '$Rx', the list says: $(Last-Overlay)" }
    function Row([int]$r, [string]$b = '-1') { "overlay: MATCH LIST, row $r, button $b, of " }
    # The ping the row chosen last shows, and the ones A measured (when it was listed, and with every heartbeat).
    function Row-Ping { if ((Last-Overlay) -match ", of \d+: '.*' '([^']*)' '[^']*'$") { $Matches[1] } }
    function A-Pings { @(Select-String -LiteralPath "$root\ac4\run.log" -Pattern "matchmaking: this host's ping to the server is (\d+) ms" | ForEach-Object { "$($_.Matches[0].Groups[1].Value) ms" }) }
    $anyRow = 'overlay: MATCH LIST, row \d+, button -?\d+'
    function Point([double]$x, [double]$y) { $p = Nav-ClientPoint $x $y; "move $($p[0]) $($p[1])" }
    $rowY = { param($i) 236 + 48 * $i }; $btnX = @{ JOIN = 344; REFRESH = 564; BACK = 784 }; $btnY = 593

    # --- the pad ---
    $null = Ac4-FocusTo '1B76'
    Step 'CUSTOM MATCH asks for the server, with the connect form' { Nav-Keys 'space' } 'overlay: connect form, row' 10
    Start-Sleep -Milliseconds 800
    Step 'pad: the server typed on it, START shows the server''s three matches' { Ac4-Form 'connect' $Server } 'matchmaking: 3 matches listed' 20
    $up = Wait-New (Row 0)
    Result 'pad: the list opens on its first row' $up (Last-Overlay)
    $p = Row-Ping; $of = A-Pings
    Result 'the row of A''s match shows the ping A measured to the server' ($p -and $of -contains $p) "the row shows '$p', A measured: $($of -join ', ')"
    Result 'its texts are in the game''s own font' (Wait-New 'overlay font: match list: [1-9]\d* texts in the game''s font, 0 in another') "$(@(New-Lines) -match 'overlay font')"
    Step 'pad: down goes to the second' { Nav-Keys 'down' } (Row 1)
    $p = Row-Ping; Result 'a host that says 9999 ms is shown with 9999 ms' ($p -ceq '9999 ms') "the row shows '$p'"
    $fit = @(Get-Content $env:NAV_LOG) -match "overlay fit: 'W{24}' drawn ([\d.]+) wide, its column is ([\d.]+)" | Select-Object -Last 1
    $ok = "$fit" -match "drawn ([\d.]+) wide, its column is ([\d.]+)"
    Result 'the widest name is shown whole and ends before the ping' ($ok -and [double]$Matches[1] -gt 0 -and [double]$Matches[1] -le [double]$Matches[2] + 0.5) "the log says: '$fit'"
    Step 'pad: down goes to the third' { Nav-Keys 'down' } (Row 2)
    $p = Row-Ping; Result 'a host whose game sends no ping is shown with -' ($p -ceq '-') "the row shows '$p'"
    Mark; Nav-Keys 'down'; Start-Sleep -Milliseconds 700
    Result 'pad: down on the last row stays there' (-not (@(New-Lines) -match '\[ac4\] overlay: ')) (Last-Overlay)
    Step 'pad: up goes back' { Nav-Keys 'up' } (Row 1)

    # --- the mouse ---
    Step 'mouse: pointing at the third row chooses it' { Nav-Input @('focus', (Point 640 (& $rowY 2))) } (Row 2)
    Step 'mouse: the wheel up goes one row up' { Nav-Input @('wheel 1') } (Row 1)
    Step 'mouse: the wheel up again goes to the first' { Nav-Input @('wheel 1') } (Row 0)
    Step 'mouse: the wheel down goes one row down' { Nav-Input @('wheel -1') } (Row 1)

    # --- REFRESH, with one match gone from the server ---
    Set-Content $rooms '1' -Encoding ascii
    $end = (Get-Date).AddSeconds(15); while (-not @(Get-Content "$work\rooms.log" | Where-Object { $_ -match '^removed' }).Count -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 200 }
    Step 'mouse: REFRESH asks the server again: two matches are left' { Nav-Input @((Point $btnX.REFRESH $btnY), 'wait 300', 'click left') } 'matchmaking: 2 matches listed' 15
    $null = Wait-New $anyRow
    Step 'pad: X refreshes too' { Nav-Keys 'l' } 'matchmaking: 2 matches listed' 15
    $null = Wait-New $anyRow

    # --- BACK, by the mouse, the pad and the keyboard ---
    Step 'mouse: BACK closes the list and shows the connect form' { Nav-Input @((Point $btnX.BACK $btnY), 'wait 300', 'click left') } 'overlay: connect form, row' 10
    Result 'the form''s texts are in the game''s own font' (Wait-New 'overlay font: connect form: [1-9]\d* texts in the game''s font, 0 in another') "$(@(New-Lines) -match 'overlay font')"
    Step 'pad: START on the form shows the list again' { Nav-Keys 'enter' } 'matchmaking: 2 matches listed' 15
    $null = Wait-New $anyRow
    Step 'pad: B goes back' { Nav-Keys 'backspace' } 'overlay: connect form, row' 10
    Step 'and START shows the list again' { Nav-Keys 'enter' } 'matchmaking: 2 matches listed' 15
    $null = Wait-New $anyRow
    Step 'keyboard: the down arrow goes to the second row' { Nav-Keys 'kb:down' } (Row 1)
    Step 'keyboard: F5 refreshes, with only A''s match left' { Set-Content $rooms '0' -Encoding ascii; $null = $helper.WaitForExit(15000); Nav-Keys 'kb:f5' } 'matchmaking: 1 matches listed' 15
    $null = Wait-New $anyRow

    # --- JOIN ---
    Step 'mouse: JOIN takes the match' { Nav-Input @((Point 640 (& $rowY 0)), 'wait 300', (Point $btnX.JOIN $btnY), 'wait 300', 'click left') } 'online: matchmaking: match [0-9a-f]+' 10
    Result 'and B is in A''s lobby' (Ac4-WaitFocus @('1B8A') 45) "highlight on $(Ac4-Focus)"
    foreach ($c in 'A', 'B') { Copy-Item $(if ($c -eq 'A') { "$root\ac4\run.log" } else { $env:NAV_LOG }) "$work\$c.log" }
    Result 'neither copy crashed' (@($ids | Where-Object { Get-Process -Id $_ -ErrorAction SilentlyContinue }).Count -eq 2 -and -not (Select-String -LiteralPath "$work\A.log", "$work\B.log" -Pattern '\[ac4\] crash:' -Quiet))
} finally {
    Set-Content $rooms '0' -Encoding ascii
    if ($ids.Count) { Stop-Process -Id $ids -Force -ErrorAction SilentlyContinue }
    if ($helper -and -not $helper.WaitForExit(10000)) { Stop-Process -Id $helper.Id -Force -ErrorAction SilentlyContinue }
    . "$root\tools\nav.ps1"; Nav-PadsStop
}
if ($script:n -ne $Declared) { "this run gave $($script:n) results, but the script declares $Declared"; exit 1000 }
exit $script:fails
