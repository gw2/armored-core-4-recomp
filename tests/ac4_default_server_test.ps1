# The server for everybody: a player who has never named a server gets it on every ONLINE form and in LEADERBOARDS, and one who names or picks another
# keeps that one. Three starts of one copy, through the real menus with the pad, against the real server; nothing is changed on it:
#   1  a new player (no online.txt): LEADERBOARDS, the four forms, and START on one without typing anything. Then another server is typed
#      (a name that can never exist, so nobody else's server is asked): the game says that it was not found
#   2  the game started again: that other server is still the player's, for LEADERBOARDS too. SERVER LIST brings the server for everybody back
#   3  an online.txt with an empty server, as versions before this one could leave it: that player gets the server for everybody too
#
#   powershell -File tools\run_tests.ps1 -DefaultServer        (this file is run by it)
#   ... -Count   prints how many results it gives, and runs nothing
param([switch]$Count)
$Declared = 15
if ($Count) { $Declared; exit 0 }
$central = 'acmp.duckdns.org'; $rx = [regex]::Escape($central); $other = 'other.invalid'   # (.invalid: a name nobody can ever have)
$root = Split-Path $PSScriptRoot -Parent
if (-not $env:NAV_COPY) { $env:NAV_COPY = 'defserver' }
$env:NAV_LOG = "$env:USERPROFILE\ac4_default_server_test.log"
. "$root\tools\ac4_pad.ps1"
$dir = "$env:USERPROFILE\ac4_test_$env:NAV_COPY"; $kept = "$dir\online.txt"
$script:n = 0; $script:fails = 0; $script:mark = 0; $script:crashed = $false
function Result([string]$name, [bool]$ok, [string]$why = '') { $script:n++; if ($ok) { "PASS  $name" } else { $script:fails++; "FAIL  $name$(if ($why) { " : $why" })" } }
function New-Lines { @(Get-Content $env:NAV_LOG | Select-Object -Skip $script:mark) }
function Mark { $script:mark = @(Get-Content $env:NAV_LOG).Count }
function Wait-New([string]$Rx, [int]$Seconds = 10) { $end = (Get-Date).AddSeconds($Seconds); do { if (@(New-Lines) -match $Rx) { return $true }; Start-Sleep -Milliseconds 150 } while ((Get-Date) -lt $end); return $false }
function Said { "$(@(New-Lines) -match '\[ac4\] (overlay|online): ' | Select-Object -Last 3)" }
function Step([string]$Name, [scriptblock]$Do, [string]$Rx, [int]$Seconds = 10) { Mark; & $Do | Out-Null; $ok = Wait-New $Rx $Seconds; Result $Name $ok "wanted '$Rx', the game says: $(Said)" }
function Go([string]$Id, [string[]]$Then = @(), [int]$Seconds = 20) {
    if ($Id -and -not (Ac4-FocusTo $Id)) { throw "could not reach $Id (highlight on $(Ac4-Focus))" }
    Nav-Keys 'space'
    if ($Id -and $Then -and -not (Ac4-WaitFocus $Then 6) -and (Ac4-Focus) -eq $Id) { Ac4-Note RETRY "A on $Id did nothing in 6 s: pressed again"; Nav-Keys 'space' }
    if ($Then -and -not (Ac4-WaitFocus $Then $Seconds)) { throw "after $Id the highlight is on $(Ac4-Focus), not on $Then" }
    Start-Sleep -Milliseconds 700
}
$online = @('1B6C', '1B6D', '1B6E', '1B6F'); $page = @('1B76', '1B77', '1B7A')
# Starts the copy (-Keep: on its folder as the last start left it) and goes to ONLINE's menu, as a player does.
function To-Online([switch]$Keep) {
    if ($Keep) { $env:NAV_KEEP_DATA = '1' }
    try { Remove-Item $env:NAV_LOG -ErrorAction SilentlyContinue
        Nav-Launch @("--log_file=$($env:NAV_LOG -replace '\\', '/')", '--ac4_log_state=true', '--ac4_log_mouse_menu=true')
    } finally { Remove-Item Env:NAV_KEEP_DATA -ErrorAction SilentlyContinue }
    $why = Ac4-PassTitle; if ($why) { throw $why }
    if (-not (Ac4-TitleTo '1F6')) { throw "MULTIPLAYER could not be highlighted on the title menu ($(Ac4-Title))" }
    Nav-Keys 'space'
    for ($i = 0; $i -lt 40; $i++) { $last = Select-String -Path $env:NAV_LOG -Pattern 'state: top=' | Select-Object -Last 1; if ($last -and $last.Line -match 'top_vtable=82047908') { break }; Start-Sleep -Milliseconds 250 }
    Start-Sleep -Milliseconds 500
    Go '' @('23F0') 15                                                                                  # "Load game progress data?" YES
    for ($i = 0; $i -lt 8 -and (Ac4-Focus) -ne '1B58'; $i++) { Nav-Keys 'space'; Start-Sleep -Milliseconds 2500 }   # the save, OK, OK
    if ((Ac4-Focus) -ne '1B58') { throw "MULTIPLAYER did not come up (highlight on $(Ac4-Focus))" }
    Start-Sleep -Seconds 1
    Go '1B58' $online
}
function Stop-Copy { if (-not (Nav-Game) -or (Select-String -LiteralPath $env:NAV_LOG -Pattern '\[ac4\] crash:' -Quiet)) { $script:crashed = $true }; Nav-Stop; Start-Sleep -Milliseconds 800 }
# LEADERBOARDS, its first ranking (1 VS 1).
function Open-Board { if (-not (Ac4-FocusTo '1B6F')) { throw "LEADERBOARDS could not be reached (highlight on $(Ac4-Focus))" }; Nav-Keys 'space'; $null = Wait-New 'overlay: LEADERBOARDS, row 0' 10; Start-Sleep -Milliseconds 700; Nav-Keys 'space' }
# The overlay on top closed with B, as often as it takes (the match list goes back to its form).
function Close-Overlay { for ($i = 0; $i -lt 3 -and (Ac4-Overlay) -notmatch '^closed'; $i++) { Start-Sleep -Milliseconds 800; [void](Ac4-OverlayPress 'backspace') }; if ((Ac4-Overlay) -notmatch '^closed') { throw "B did not close it ($(Ac4-Overlay))" }; Start-Sleep -Milliseconds 1200 }
# A button that brings up a form: the server on it, with nothing typed. Then B.
function Form-Has([string]$Name, [string]$Id, [string]$Kind) { if (-not (Ac4-FocusTo $Id)) { throw "could not reach $Id (highlight on $(Ac4-Focus))" }; Step $Name { Nav-Keys 'space' } "overlay: $Kind form, row \d col \d, server '$rx'"; Close-Overlay }
$answered = "matchmaking: (\d+|No) matches listed"
try {
    # --- 1: a new player ---
    $env:NAV_ONLINE_KEY = "$env:USERPROFILE\ac4_team_online\1\online_key.txt"   # (the pilot this copy signs in as is kept, not signed up anew each time)
    To-Online
    Result 'start 1: the player has never named a server' (-not (Test-Path $kept)) "online.txt: $(Get-Content $kept -ErrorAction SilentlyContinue)"
    Step 'start 1: LEADERBOARDS opens the ranking of the server for everybody' { Open-Board } "online: the ranking: \d+ rows from https://$rx" 20
    Start-Sleep -Seconds 3; Nav-Keys 'backspace'; if (-not (Ac4-WaitFocus @('1B58') 15)) { throw "B did not leave the ranking (highlight on $(Ac4-Focus))" }
    Start-Sleep -Seconds 1; Go '1B58' $online
    Form-Has 'start 1: RANKED MATCH''s form has it' '1B6C' 'ranked'
    Form-Has 'start 1: TRADE''s form has it' '1B6E' 'connect'
    Go '1B6D' $page
    Form-Has 'start 1: CREATE MATCH''s form has it' '1B77' 'host'
    if (-not (Ac4-FocusTo '1B76')) { throw "CUSTOM MATCH could not be reached (highlight on $(Ac4-Focus))" }
    Step 'start 1: CUSTOM MATCH''s form has it' { Nav-Keys 'space' } "overlay: connect form, row \d col \d, server '$rx'"
    Start-Sleep -Milliseconds 800
    Step 'start 1: START on that form, nothing typed: the server answers' { Nav-Keys 'enter' } $answered 30
    Start-Sleep -Seconds 1; Close-Overlay
    # (another server, typed on the on-screen keys)
    if (-not (Ac4-FocusTo '1B76')) { throw "CUSTOM MATCH could not be reached (highlight on $(Ac4-Focus))" }
    Step 'start 1: another server typed there is the one asked, and the form says that its name was not found' { Nav-Keys 'space'; $null = Wait-New 'overlay: connect form'; Ac4-Form 'connect' $other } "overlay: connect form, row \d col \d, server '$([regex]::Escape($other))', port \d+, error 'The server's name was not found" 30
    Stop-Copy; Copy-Item $env:NAV_LOG "$root\work\default_server1.log"

    # --- 2: the other server stays the player's ---
    To-Online -Keep
    Step 'start 2: LEADERBOARDS asks the player''s own server, not the one for everybody' { Open-Board } "online: leaderboards: 0 rows: The server's name was not found" 30
    $null = Wait-New 'overlay: leaderboard'; Close-Overlay
    Go '1B6D' $page
    if (-not (Ac4-FocusTo '1B76')) { throw "CUSTOM MATCH could not be reached (highlight on $(Ac4-Focus))" }
    Step 'start 2: the form has the player''s own server' { Nav-Keys 'space' } "overlay: connect form, row \d col \d, server '$([regex]::Escape($other))'"
    Start-Sleep -Milliseconds 800
    $why = Ac4-OverlayTo 'down' 'row 1 '; if (-not $why) { $why = Ac4-OverlayTo 'right' 'col 2' }; if ($why) { throw $why }
    Mark; Nav-Keys 'space'; $null = Wait-New 'overlay: SERVER LIST, row 0' 20
    $there = "SERVER LIST, row \d+, .*: '[^']*' '$rx' '\d+ ms'"
    for ($i = 0; $i -lt 50 -and (Ac4-Overlay) -notmatch $there; $i++) { if (-not (Ac4-OverlayPress 'down')) { break } }
    Result 'start 2: SERVER LIST has the server for everybody, with its ping' ((Ac4-Overlay) -match $there) (Ac4-Overlay)
    Start-Sleep -Milliseconds 500
    Step 'start 2: chosen there, it is on the form' { Nav-Keys 'space' } "overlay: connect form, row \d col \d, server '$rx'"
    Start-Sleep -Milliseconds 800
    Step 'start 2: START: it answers' { Nav-Keys 'enter' } $answered 30
    Stop-Copy; Copy-Item $env:NAV_LOG "$root\work\default_server2.log"

    # --- 3: an empty server in the file ---
    Set-Content $kept "port=5003`nserver=" -Encoding ascii
    To-Online -Keep
    Step 'start 3: with an empty server in online.txt LEADERBOARDS opens the ranking of the server for everybody' { Open-Board } "online: the ranking: \d+ rows from https://$rx" 20
    Stop-Copy; Copy-Item $env:NAV_LOG "$root\work\default_server3.log"
    Result 'nothing crashed' (-not $script:crashed)
} finally { Nav-Stop; Nav-PadsStop }
if ($script:n -ne $Declared) { "this run gave $($script:n) results, but the script declares $Declared"; exit 1000 }
exit $script:fails
