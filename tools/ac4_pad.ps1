# Going through the menus with a virtual pad, reading where the highlight is from the game's log instead of guessing (on top of nav.ps1).
# The game must run with --ac4_log_state=true. NAV_PID and NAV_LOG name one of two copies, NAV_PAD its pad (tools\pads.ps1).
#
#   Ac4-Focus                    the id (hex) of the highlighted button of the dialog in front
#   Ac4-WaitFocus <ids> [sec]    $true once it is one of these
#   Ac4-FocusTo <id> [key]       press <key> (default down) until it is
#   Ac4-WaitLog <regex> [sec]    $true once the log has such a line
#   Ac4-LobbyRules <copies> <on> the host (the first copy) picks the map and the time for a short fight; every copy says OK to both
. "$PSScriptRoot\nav.ps1"
# A line of its own in a test's output, for whatever a test got past without failing: RETRY (something was pressed a second time because
# the game did not answer the first) and SLOW (the game answered late, or stood still). tools\run_tests.ps1 counts them for each test and
# shows them in the results. Written to the host, so a function's own result stays what it is.
function Ac4-Note([ValidateSet('RETRY', 'SLOW')][string]$Kind, [string]$What) { Write-Host ('    {0,-6} {1}' -f $Kind, $What) }
# A Windows Security question (the firewall's, say) is the user's to answer, never a test's: while one is open nothing is sent at all.
function Ac4-Guard {
    if (Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -eq 'Windows Security' }) { throw 'A Windows Security question is open. It is the user''s to answer; no input is sent while it is there.' }
}
foreach ($name in 'Nav-Keys', 'Nav-PadPress', 'Nav-PadConnect') {
    $original = (Get-Item "function:$name").ScriptBlock
    Set-Item "function:$name" ([scriptblock]::Create("Ac4-Guard; & { $original } @args"))
}
$script:Ac4Log = if ($env:NAV_LOG) { $env:NAV_LOG } else { "$script:Root\ac4\run.log" }
function Ac4-Focus {
    $line = Select-String -Path $script:Ac4Log -Pattern 'state: top=.* focus=([0-9A-F]+)' -ErrorAction SilentlyContinue | Select-Object -Last 1
    if ($line) { return $line.Matches[0].Groups[1].Value }
    return ''
}
# The title menu's highlight (title=, the test build's state line): 1F4 NEW GAME, 1F5 LOAD GAME, 1F6 MULTIPLAYER; empty before it is up.
function Ac4-Title {
    $line = Select-String -Path $script:Ac4Log -Pattern 'state: .* title=(1F[4-9A-F])\b' -ErrorAction SilentlyContinue | Select-Object -Last 1
    if ($line) { return $line.Matches[0].Groups[1].Value }
    return ''
}
# Waits for the title menu, and moves its highlight to $Id (down, one step at a time, reading it after each). $true once it is there.
function Ac4-TitleTo([string]$Id, [int]$Seconds = 30) {
    $end = (Get-Date).AddSeconds($Seconds)
    while (-not (Ac4-Title) -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 250 }
    for ($i = 0; $i -lt 8 -and (Get-Date) -lt $end; $i++) {
        if ((Ac4-Title) -eq $Id) { return $true }
        $was = Ac4-Title
        Nav-Keys 'down'
        for ($t = 0; $t -lt 12 -and (Ac4-Title) -eq $was; $t++) { Start-Sleep -Milliseconds 100 }   # (until it has moved)
    }
    return ((Ac4-Title) -eq $Id)
}
function Ac4-WaitFocus([string[]]$Ids, [int]$Seconds = 20) {
    $end = (Get-Date).AddSeconds($Seconds)
    while ((Get-Date) -lt $end) { if ($Ids -contains (Ac4-Focus)) { return $true }; Start-Sleep -Milliseconds 250 }
    return $false
}
function Ac4-FocusTo([string]$Id, [string]$Key = 'down', [int]$Max = 16) {
    for ($i = 0; $i -lt $Max; $i++) {
        if ((Ac4-Focus) -eq $Id) { return $true }
        Nav-Keys $Key
        Start-Sleep -Milliseconds 350
    }
    return ((Ac4-Focus) -eq $Id)
}
# In the lobby: the map PARABOLIC GROVE (1B90, 7 right of DESERT), where the test pilots fight, and with -Time the shortest time, 3 MIN
# (1B91, one left of 5); -NoMap: the map stays. Each change comes up on every copy, which says OK. $On makes a copy the one that is driven. Nothing is waited for longer
# than the game takes (2026-12-25: with fixed waits these two took 25 s of every match test).
function Ac4-LobbyRules([object[]]$Copies, [scriptblock]$On, [switch]$Time, [switch]$NoMap, [switch]$Regulation) {   # (-Regulation: three back from the newest, 1.60: 1.30)
    foreach ($r in @(@('1B90', 'right', 7, 'map'), @('1B91', 'left', 1, 'time'), @('1B92', 'left', 3, 'regulation')) | Where-Object { if ($_[3] -eq 'map') { -not $NoMap } elseif ($_[3] -eq 'time') { $Time } else { $Regulation } }) {
        . $On $Copies[0]
        if (-not (Ac4-FocusTo $r[0])) { throw "the host's lobby: could not reach $($r[0]) (highlight on $(Ac4-Focus))" }
        Nav-Keys 'space'
        if (-not (Ac4-WaitFocus @('1C84') 10)) { throw "the host's lobby: the list for the $($r[3]) did not come up (highlight on $(Ac4-Focus))" }
        Start-Sleep -Milliseconds 400
        foreach ($i in 1..$r[2]) { Nav-Keys $r[1]; Start-Sleep -Milliseconds 150 }
        Nav-Keys 'space'
        foreach ($c in $Copies) {
            . $On $c
            if (-not (Ac4-WaitFocus @('1') 15)) { throw "copy ${c}: no message about the new $($r[3]) (highlight on $(Ac4-Focus))" }
            Start-Sleep -Milliseconds 300
            Nav-Keys 'space'
            if (-not (Ac4-WaitFocus @('1B8A', $r[0]) 4) -and (Ac4-Focus) -eq '1') { Ac4-Note RETRY "copy ${c}: OK on the new $($r[3]) did nothing in 4 s: pressed again"; Nav-Keys 'space' }
            if (-not (Ac4-WaitFocus @('1B8A', $r[0]) 15)) { throw "copy ${c}: not back in the lobby after the new $($r[3]) (highlight on $(Ac4-Focus))" }
        }
    }
}
function Ac4-WaitLog([string]$Pattern, [int]$Seconds = 30) {
    $end = (Get-Date).AddSeconds($Seconds)
    while ((Get-Date) -lt $end) {
        if (Select-String -Path $script:Ac4Log -Pattern $Pattern -Quiet -ErrorAction SilentlyContinue) { return $true }
        Start-Sleep -Milliseconds 250
    }
    return $false
}

# Past the logos, the opening movie and PRESS START with START, as a player does (no --ac4_skip_intro). '' once the title menu is there, or what went wrong.
function Ac4-PassTitle([int]$Seconds = 150) {
    $end = (Get-Date).AddSeconds($Seconds)
    while ((Get-Date) -lt $end) {
        if (Ac4-WaitLog 'title: skipping the Xbox Live regulation check' 1) { return '' }
        if (-not (Nav-Game)) { return 'the game closed' }
        Nav-Keys 'enter' | Out-Null
    }
    return 'the title menu did not come up'
}
. "$PSScriptRoot\ac4_form.ps1"   # (the ONLINE forms and the on-screen keys, with the pad: Ac4-Form)
