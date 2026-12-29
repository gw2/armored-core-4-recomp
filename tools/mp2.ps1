# Two copies of the game on one PC for SYSTEM LINK tests: copy A (127.0.0.1, the real profile) creates a match and sits in the lobby,
# copy B (127.0.0.2, a copy of the profile in %USERPROFILE%\ac4_prof_b) goes to SYSTEM LINK and presses ENTER MATCH.
#   mp2.ps1            launch both and drive A to the lobby and B to ENTER MATCH
#   ... -SameSave      both copies on the same save (B's copy of the player's save: pilot Heero Yuy), so two identical pilots meet:
#                      A runs on %USERPROFILE%\ac4_prof_a (as -DefaultA) with a fresh copy of B's save folder
#   mp2.ps1 -Lan       the same as two PCs on one LAN: A 10.250.0.1, B 10.250.0.2 on the test LAN adapter (tools\test_lan.ps1), B finds A
#                      by the game's own broadcast (no peer list). With -Lan or -Online both have the same profile ID, as two PCs do
#   mp2.ps1 -Online -Server acmp.duckdns.org    the same through the ONLINE button and the matchmaking server (the only way ONLINE
#                      connects): A hosts (CREATE MATCH, listed on the server), B searches there (CUSTOM MATCH, or -Quick).
#   ... -NoForm        without the connect form (the server and port settings are used at once)
#   ... -Trust         -Server without the fingerprint: each copy answers the question about it
#   ... -Ready         then READY on both and START: the match (-Fight: both pilots fly to each other and fight once it starts, tools\pad_duel.ps1)
#   ... -ShortTime     the host sets TIME in the lobby to the shortest, 3 MIN (from 5), for a match that is to run out
#   ... -Mouse         with the mouse, for tests of the mouse: each copy's own (--ac4_test_input), never the person's pointer
#   ... -Exe <ac4.exe> [-GameArgsA <options>] [-GameArgsB <options>]   another build of the game for both copies, and options for one alone (the damaged-data and cheat tests)
#   ... -Shooter A|B   (with -Fight) only this one fires, with both weapons; the other flies there too but does not fire (-Late <damage>: and fires too, once so much was shot at it, by the other's log)
#   mp2.ps1 -Next -Online -Ready -Fight    another match of the two copies that are up, in the room they are in (the results are behind them)
# Each copy has a virtual controller of its own.
# Logs: A ac4\run.log, B %USERPROFILE%\ac4_prof_b\b.log. Two such pairs can be up at once: the second (TEST_PAIR=2, given by the test queue; tools\pair.ps1)
# has logs, saves, addresses, pilots and fixed folders of its own: A ac4\run_2.log, 127.0.0.8, PilotC, on a copy of the test save, B ac4_prof_b_2, 127.0.0.9, PilotD.
# The windows are 1152x648 (game area), side by side in the test layout's row (tools\nav.ps1), and need not be in front.
param([switch]$NoEnter, [switch]$Lan, [switch]$SameSave, [switch]$Online, [switch]$NoForm, [switch]$Quick, [int]$Port = 0, [int]$JoinPort = 0, [string]$BHost = '127.0.0.1', [string]$Server = '', [switch]$DefaultA, [string[]]$GameArgs = @(), [switch]$Mouse, [switch]$Ready, [switch]$NoDrive, [switch]$Trust, [switch]$Fight, [switch]$ShortTime, [switch]$Result, [switch]$Again, [int]$JoinWait = 30, [string]$ViaB = '', [string]$Exe = '', [string[]]$GameArgsB = @(), [string[]]$GameArgsA = @(), [string]$Shooter = '', [double]$Late = 0, [switch]$Next, [string]$Phase = '', [string]$Copy = '', [int]$CopyPid = 0)
$root = Split-Path $PSScriptRoot -Parent
if (-not $Exe) { $Exe = "$root\ac4\out\build\win-amd64-relwithdebinfo\ac4.exe" }   # (-Exe: another build of the game, the damaged-data test's, tools\fuzz_build.ps1; -GameArgsB: options for copy B only. $exe is the same variable: PowerShell does not tell capitals apart)
. "$PSScriptRoot\pair.ps1"
$logOfA = Pair-Log a -DefaultA:($DefaultA -or $SameSave); $logOfB = Pair-Log b
if ($Phase) {
    $a = [pscustomobject]@{ Id = $(if ($Copy -eq 'A') { $CopyPid } else { 0 }) }; $b = [pscustomobject]@{ Id = $(if ($Copy -eq 'B') { $CopyPid } else { 0 }) }
# What both copies do alike runs for both at the same time, each copy in a PowerShell of its own (-Phase, called by this script).
    function Use-Pad([string]$which) {
        if ($which -eq 'A') { $env:NAV_PID = "$($a.Id)"; $env:NAV_PAD = 1; $env:NAV_LOG = $logOfA }
        else { $env:NAV_PID = "$($b.Id)"; $env:NAV_PAD = 2; $env:NAV_LOG = $logOfB }
        . "$PSScriptRoot\ac4_pad.ps1"
        Nav-PadConnect
    }
    # Moves the highlight to a button, presses A, and waits for the highlight to be on one of $Then. Says what went wrong and ends the script.
    function Go([string]$Id, [string[]]$Then = @(), [int]$Seconds = 20, [string]$Key = 'down') {
        if ($Id -and -not (Ac4-FocusTo $Id $Key)) { Nav-Shot (Pair-Name "mp2_stuck_$which") | Out-Null; throw "${which}: could not reach $Id (highlight on $(Ac4-Focus), work\mp2_stuck_$which$PairTag.png)" }
        Nav-Keys 'space'
        # (a page that has just come up does not listen yet: press again if the highlight stays where it was)
        if ($Id -and $Then -and -not (Ac4-WaitFocus $Then 6) -and (Ac4-Focus) -eq $Id) { Ac4-Note RETRY "${which}: A on $Id did nothing in 6 s: pressed again"; Nav-Keys 'space' }
        if ($Then -and -not (Ac4-WaitFocus $Then $Seconds)) { Nav-Shot (Pair-Name "mp2_stuck_$which") | Out-Null; throw "${which}: after $Id the highlight is on $(Ac4-Focus), not on $Then (work\mp2_stuck_$which$PairTag.png)" }
        Start-Sleep -Milliseconds 700
    }
    # -Trust: the server has a certificate of its own and -Server names no fingerprint. Looks at the question, and answers TRUST.
    function Answer-Trust {
        if (-not (Ac4-WaitLog 'has a certificate of its own: asking' 20)) { throw "${which}: the question about the server did not come up" }
        Start-Sleep -Seconds 1
        Nav-Shot (Pair-Name "mp2_trust_$which") | Out-Null
        Nav-Keys 'left'; Start-Sleep -Milliseconds 500; Nav-Keys 'space'    # (it starts on CANCEL)
        "${which}: TRUST pressed"
    }
    $which = $Copy
    . Use-Pad $which
    try {
        if ($Phase -eq 'boot') {
            # START goes past the logos and the opening, and then past PRESS START BUTTON.
            $up = $false
            for ($i = 0; $i -lt 90 -and -not $up; $i++) { Nav-Keys 'enter'; $up = Ac4-WaitLog 'skipping the Xbox Live regulation check' 1 }
            if (-not $up) { throw "${which}: the title menu did not come up" }
            if (-not (Ac4-TitleTo '1F6')) { throw "${which}: MULTIPLAYER could not be highlighted on the title menu (highlight $(Ac4-Title))" }
            Nav-Keys 'space'                                                                            # MULTIPLAYER, "Load game progress data?"
            for ($i = 0; $i -lt 40; $i++) {   # (the question: a prompt on top, vtable 82047908)
                $last = Select-String -Path $env:NAV_LOG -Pattern 'state: top=' -ErrorAction SilentlyContinue | Select-Object -Last 1
                if ($last -and $last.Line -match 'top_vtable=82047908') { break }
                Start-Sleep -Milliseconds 250
            }
            Start-Sleep -Milliseconds 500
            Go '' @('23F0') 15                                                                          # YES: the saves, the newest first
            for ($i = 0; $i -lt 8 -and (Ac4-Focus) -ne '1B58'; $i++) { Nav-Keys 'space'; Start-Sleep -Milliseconds 2500 }   # it, OK, OK
            if ((Ac4-Focus) -ne '1B58') { throw "${which}: MULTIPLAYER did not come up (highlight on $(Ac4-Focus))" }
            Start-Sleep -Seconds 1
            "${which}: at MULTIPLAYER"
            if ($Online) { Go '1B58' @('1B6C', '1B6D'); Go '1B6D' @('1B7A', '1B76', '1B77') } else { Go '1B59' @('1B78', '1B79') }
        } elseif ($Phase -eq 'ready') { Go '1B8A' }
        elseif ($Phase -eq 'lobby') {   # (A through the results, until the highlight is on the lobby's buttons again)
            $end = (Get-Date).AddSeconds(90)
            while ((Get-Date) -lt $end -and (Ac4-Focus) -notin '1B8A', '1B90', '1B91', '1B94') { Nav-Keys 'space'; Start-Sleep -Milliseconds 1500 }
            if ((Ac4-Focus) -notin '1B8A', '1B90', '1B91', '1B94') { throw "${which}: not back in the lobby after the results (highlight on $(Ac4-Focus))" }
            "${which}: back in the lobby after the results"
        }
        exit 0
    } catch { "$_"; exit 1 }
}
if (-not $Next) {   # --- the two copies are started
. "$PSScriptRoot\test_build.ps1"; $dirA = Test-Build (Split-Path $exe); $dirB = Test-Build (Split-Path $exe) -Copy 2   # (tests run each copy from a fixed folder: tools\test_build.ps1)
# Only the copies this script started last time are stopped, never a game the player has open.
Get-Content (Pair-Pids) -ErrorAction SilentlyContinue | ForEach-Object {
    Get-Process -Id $_ -ErrorAction SilentlyContinue | Where-Object ProcessName -eq 'ac4' | Stop-Process -Force
}
# (B's save is a copy of A's, so its pilot is called the same: he gets a name of his own, as another player's has, for the lobby's list of members.
# Two places hold it, 9 letters as before; -SameSave copies B's save over A's, so there both have it)
if ($PairNo -eq 2) { Pair-MakeProf b; if ($DefaultA -or $SameSave) { Pair-MakeProf a } }
$profA = Pair-Prof a; $profB = Pair-Prof b
$game = "$profB\B13EBABEBABEBABE\465307D6\00000001\GAMEDAT0000\APGD.DAT"; $bytes = [IO.File]::ReadAllBytes($game)
$letters = [Text.Encoding]::BigEndianUnicode.GetBytes('Pilot Two'); foreach ($at in 0x64, 0x2E4C) { [Array]::Copy($letters, 0, $bytes, $at, $letters.Length) }; [IO.File]::WriteAllBytes($game, $bytes)
if ($SameSave) {   # (A's folder is a throwaway copy: B's save is copied over it each time)
    $DefaultA = $true
    Remove-Item "$profA\B13EBABEBABEBABE" -Recurse -Force -ErrorAction SilentlyContinue
    Copy-Item "$profB\B13EBABEBABEBABE" "$profA\B13EBABEBABEBABE" -Recurse
}
Start-Sleep -Seconds 1
. "$PSScriptRoot\keep_logs.ps1"; Clear-OldLog $logOfA, $logOfB
$common = '--fullscreen=false', '--window_width=1152', '--window_height=648', '--ac4_log_net=true', '--ac4_log_mouse_menu=true', '--ac4_log_state=true'
$common += $GameArgs
if ($Online -and -not $Server) { throw 'ONLINE goes through a matchmaking server: give -Server' }
if ($Lan) {
    & powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\test_lan.ps1" -Check
    if ($LASTEXITCODE) { throw 'the test LAN adapter is not there: tools\test_lan.ps1 adds it' }
} elseif (-not $Online) { $common += "--ac4_net_peers=$(Pair-Ip 1),$(Pair-Ip 2)" }
$ipA = if ($Lan) { '10.250.0.1' } else { Pair-Ip 1 }; $ipB = if ($Lan) { '10.250.0.2' } else { Pair-Ip 2 }
$extraA = @(); $extraB = @()
if ($Online -and -not $Port) { $Port = Pair-Port }
if ($Online) { $extraA += "--ac4_online_port=$Port"; $extraB += "--ac4_online_port=$Port" }   # (the form's PORT starts with it)
# (-SameSave: the server registrations of the two "Heero" pilots are kept apart from PilotA's and PilotB's, in a folder "same" of the first pair's profiles, for both
# pairs: the queue never plays two matches of theirs at once, and every new sign-up would make one more Heero)
$onlineA = $profA; $onlineB = $profB
if ($SameSave -and $Online) { foreach ($p in 'a', 'b') { $home1 = "$env:USERPROFILE\ac4_prof_$p"; New-Item -ItemType Directory -Force "$home1\same" | Out-Null; Copy-Item "$home1\online.txt" "$home1\same\" -ErrorAction SilentlyContinue; Set-Variable "online$p" "$home1\same" } }
elseif (-not $DefaultA) { $onlineA = "$env:USERPROFILE\ac4_team_online\$(if ($PairNo -eq 2) { 'pilotc' } else { 'pilota' })"; New-Item -ItemType Directory -Force $onlineA | Out-Null }   # (never the player's own pilot and server settings)
if ($Online -and -not $DefaultA -and $PairNo -eq 1) { $extraA += "--ac4_online_dir=$($onlineA -replace '\\', '/')" }
if ($Online) { $extraB += "--ac4_online_dir=$($onlineB -replace '\\', '/')" }
$extraA += $GameArgsA; $extraB += $GameArgsB
if ($Online -and $NoForm) { $extraA += '--ac4_online_ask=false'; $extraB += '--ac4_online_ask=false' }
# -Server host:port#fingerprint: MATCHMAKING. A lists its match on the server (CREATE MATCH), B's QUICK / CUSTOM MATCH takes the server's first match
# (the server brings the two together, so they listen on every address of this PC). With -NoForm the server setting is used at once, otherwise the form is used.
if ($Online -and $Server -and ($NoForm -or $Trust -or $Mouse -or $NoDrive)) { $extraA += "--ac4_online_server=$Server"; $extraB += "--ac4_online_server=$Server" }   # (otherwise the form has the server for everybody the first time, as a player's, and -Server is typed with the pad if it is another)
if ($Online -and $Server) { $extraA += "--ac4_online_name=$(if ($SameSave) { 'Heero' } elseif ($PairNo -eq 2) { 'PilotC' } else { 'PilotA' })"; $extraB += "--ac4_online_name=$(if ($SameSave) { 'Heero' } elseif ($PairNo -eq 2) { 'PilotD' } else { 'PilotB' })" }   # (-SameSave: one name for both, as two players with the same name)
# -DefaultA: copy A also runs on a default profile (%USERPROFILE%\ac4_prof_a, a copy of B's), so both start with the same preset AC (a draw test needs equal AP)
$own = '--log_level=debug', '--gpu_plugin=xenos', '--input_backend=xinput', '--video_mode_width=1280', '--video_mode_height=720'
if ($DefaultA) { $extraA += @("--user_data_root=$($profA -replace '\\', '/')", "--log_file=$($logOfA -replace '\\', '/')", "--ac4_online_dir=$($onlineA -replace '\\', '/')") + $own }
# Each copy has a virtual pad of its own and listens to no other controller (-Mouse: the old way, for tests of the mouse).
. "$PSScriptRoot\ac4_pad.ps1"
# (the second pair's A: the player's own folder is the first pair's A's, so this one has a copy of the test save, made anew each time, as the one-copy tests have)
if ($PairNo -eq 2 -and -not $DefaultA) { $extraA += @("--user_data_root=$((Nav-TestData -Copy 'mp2a_2') -replace '\\', '/')", "--ac4_online_dir=$($onlineA -replace '\\', '/')") + @($own -ne '--log_level=debug') + $(if (-not $Mouse) { '--mnk_mode=false' }) }
$extraA += Nav-GameArgs 1; $extraB += Nav-GameArgs 2   # (run_tests.ps1 -GameArgs)
# (a copy on a test profile of its own: 60 frames a second and render scale 1, not what the profile's old settings file says. 2026-12-21: with its
# 120 a second at scale 2 one copy took 60 to 70% of the graphics card. Not where the run names the option itself: the game takes none twice)
$plain = @('--resolution_scale=1', '--video_mode_refresh_rate=60')
function Plain-For([string[]]$given) { @($plain | Where-Object { $name = ($_ -split '=')[0]; -not @($given | Where-Object { $_ -like "$name=*" }).Count }) }
$extraB += Plain-For (@($common) + @($extraB)); if ($DefaultA -or $PairNo -eq 2) { $extraA += Plain-For (@($common) + @($extraA)) }
$slots = if ($Mouse) { @(-1, -1) } else { Nav-PadsStart 2 }
$extraA += "--ac4_test_pad=$($slots[0])"; $extraB += "--ac4_test_pad=$($slots[1])"
# (and a mouse and keyboard of its own, --ac4_test_input: the real ones are ignored; -Mouse drives these, never the person's pointer)
foreach ($c in 'a', 'b') { New-Item -ItemType Directory -Force "$root\work\$(Pair-Name "input_mp2$c")" | Out-Null }
$extraA += "--ac4_test_input=`"$($root -replace '\\', '/')/work/$(Pair-Name input_mp2a)`""; $extraB += "--ac4_test_input=`"$($root -replace '\\', '/')/work/$(Pair-Name input_mp2b)`""
if (-not $DefaultA) { $extraA += "--log_file=`"$($logOfA -replace '\\','/')`"", '--log_level=debug' }   # (on the player's own settings the log would be with the saves)
Start-Turn   # (never two in the same moment: tools\test_build.ps1)
$a = Start-Process -FilePath "$dirA\ac4.exe" -WorkingDirectory $dirA -PassThru -ArgumentList ($common + "--ac4_net_ip=$ipA" + $extraA)
# -ViaB a.b.c.d:port: B's UDP for the matchmaking server goes there instead (tests\tunnel\path_proxy.py: somebody on the way;
# the test setting AC_TEST_SERVER_VIA, read by tunnel.cpp, for B only; with --ac4_online_direct=false in -GameArgs)
if ($ViaB) { $env:AC_TEST_SERVER_VIA = $ViaB }
Start-Turn   # (never two in the same moment: tools\test_build.ps1)
$b = Start-Process -FilePath "$dirB\ac4.exe" -WorkingDirectory $dirB -PassThru -ArgumentList ($common + "--user_data_root=$($profB -replace '\\', '/')", "--log_file=$($logOfB -replace '\\', '/')" + $own + "--ac4_net_ip=$ipB" + $(if (-not ($Lan -or $Online)) { '--ac4_xuid_offset=1' }) + $extraB)
Remove-Item Env:AC_TEST_SERVER_VIA -ErrorAction SilentlyContinue
Keep-Log $logOfA 'A' $a.Id; Keep-Log $logOfB 'B' $b.Id   # (a failed test's logs are kept: tools\keep_logs.ps1)
"A pid $($a.Id), B pid $($b.Id)"
Set-Content (Pair-Pids) $a.Id, $b.Id
Nav-MultiLayout $a.Id, $b.Id   # (the test layout: A at the top left of the main screen, B right of it, edge to edge; tools\nav.ps1)
Nav-Mute $a.Id, $b.Id
if ($NoDrive) { return }
} else {   # (-Next: they are up already)
    . "$PSScriptRoot\ac4_pad.ps1"
    $a, $b = @(Get-Content (Pair-Pids) | ForEach-Object { Get-Process -Id ([int]$_) -ErrorAction SilentlyContinue })
    if (-not $a -or -not $b) { throw 'the two copies are not both running' }
}
if (-not $Mouse) {   # --- with the pads -------------------------------------------------------------------------------------------
# What both copies do alike runs for both at the same time, each copy in a PowerShell of its own (-Phase, called by this script).
    function Use-Pad([string]$which) {
        if ($which -eq 'A') { $env:NAV_PID = "$($a.Id)"; $env:NAV_PAD = 1; $env:NAV_LOG = $logOfA }
        else { $env:NAV_PID = "$($b.Id)"; $env:NAV_PAD = 2; $env:NAV_LOG = $logOfB }
        . "$PSScriptRoot\ac4_pad.ps1"
        Nav-PadConnect
    }
    # Moves the highlight to a button, presses A, and waits for the highlight to be on one of $Then. Says what went wrong and ends the script.
    function Go([string]$Id, [string[]]$Then = @(), [int]$Seconds = 20, [string]$Key = 'down') {
        if ($Id -and -not (Ac4-FocusTo $Id $Key)) { Nav-Shot (Pair-Name "mp2_stuck_$which") | Out-Null; throw "${which}: could not reach $Id (highlight on $(Ac4-Focus), work\mp2_stuck_$which$PairTag.png)" }
        Nav-Keys 'space'
        # (a page that has just come up does not listen yet: press again if the highlight stays where it was)
        if ($Id -and $Then -and -not (Ac4-WaitFocus $Then 6) -and (Ac4-Focus) -eq $Id) { Ac4-Note RETRY "${which}: A on $Id did nothing in 6 s: pressed again"; Nav-Keys 'space' }
        if ($Then -and -not (Ac4-WaitFocus $Then $Seconds)) { Nav-Shot (Pair-Name "mp2_stuck_$which") | Out-Null; throw "${which}: after $Id the highlight is on $(Ac4-Focus), not on $Then (work\mp2_stuck_$which$PairTag.png)" }
        Start-Sleep -Milliseconds 700
    }
    # -Trust: the server has a certificate of its own and -Server names no fingerprint. Looks at the question, and answers TRUST.
    function Answer-Trust {
        if (-not (Ac4-WaitLog 'has a certificate of its own: asking' 20)) { throw "${which}: the question about the server did not come up" }
        Start-Sleep -Seconds 1
        Nav-Shot (Pair-Name "mp2_trust_$which") | Out-Null
        Nav-Keys 'left'; Start-Sleep -Milliseconds 500; Nav-Keys 'space'    # (it starts on CANCEL)
        "${which}: TRUST pressed"
    }
    # Runs a phase in both copies at once, and says how it went; false if either failed.
    function Both([string]$Name) {
        $run = foreach ($c in @(@('A', $a.Id), @('B', $b.Id))) {
            Start-Process powershell -PassThru -WindowStyle Hidden -RedirectStandardOutput "$root\work\$(Pair-Name "mp2_$($c[0])").txt" -ArgumentList (
                @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Phase', $Name, '-Copy', $c[0], '-CopyPid', $c[1]) + $(if ($Online) { '-Online' }) + $(if ($DefaultA) { '-DefaultA' }))
        }
        $run | Wait-Process
        foreach ($c in 'A', 'B') { Get-Content "$root\work\$(Pair-Name "mp2_$c").txt" -ErrorAction SilentlyContinue | Write-Host }
        return -not ($run | Where-Object { $_.ExitCode -ne 0 })
    }
    # Buttons: MULTIPLAYER 1B58 ONLINE, 1B59 SYSTEM LINK. ONLINE 1B6D PLAYER MATCH; its page 1B7A QUICK MATCH, 1B76 CUSTOM MATCH, 1B77 CREATE MATCH.
    # The form's OK 1B84. SYSTEM LINK 1B78 ENTER MATCH, 1B79 CREATE MATCH. Lobby 1B8A READY, then START.
    # The connect form (without -NoForm): it comes up over the page, with the server used last or the one for everybody; $Server is typed with the pad if it is another, START accepts it.
    function Accept-Form([string]$name) {
        if ($Server -and -not $Trust) { Ac4-Form $(if ($name -eq 'host') { 'host' } else { 'connect' }) $Server; return }
        Start-Sleep -Seconds 2
        Nav-Shot (Pair-Name "mp2_form_$name") | Out-Null
        Nav-Keys 'enter'
        "${which}: form accepted with START (work\mp2_form_$name$PairTag.png)"
    }
    # Makes a copy the one that is driven (Use-Pad has loaded what is needed).
    $on = { param($c) $which = $c; if ($c -eq 'A') { $env:NAV_PID = "$($a.Id)"; $env:NAV_PAD = 1; $env:NAV_LOG = $logs.A } else { $env:NAV_PID = "$($b.Id)"; $env:NAV_PAD = 2; $env:NAV_LOG = $logs.B }; $script:Ac4Log = $env:NAV_LOG }
    $logs = @{ A = $logOfA; B = $logOfB }
    # READY on both, the host last, and START once it is there. $behind: how long the logs were before (another match in them is told apart by it).
    function Ready-Start {
        $script:behind = @(foreach ($c in 'A', 'B') { (Get-Item -LiteralPath $logs[$c]).Length })
        foreach ($c in 'B', 'A') { . $on $c; Go '1B8A' }
        if (-not (Ac4-WaitFocus @('1B9F') 15)) { throw "A: START did not come up after READY on both (highlight on $(Ac4-Focus))" }
        "A after READY: highlight on $(Ac4-Focus)"
        Nav-Keys 'space'     # START
        if (-not (Ac4-WaitFocus @('0') 6) -and (Ac4-Focus) -eq '1B9F') { Ac4-Note RETRY 'A: START did nothing in 6 s: pressed again'; Nav-Keys 'space' }
    }
    if (-not $Next) {   # --- from the title menu to the lobby, and its rules
    if (-not (Both 'boot')) { return }
    $asks = $Online -and -not $Trust -and $Server -notmatch '#'; $keys = "$onlineB\online_key.txt", "$onlineA\online_key.txt"   # (a server with a certificate of its own is not asked for its list: by hand only)
    try {
    foreach ($which in 'A', 'B') {   # (the host's match first: the other copy searches for it)
        . Use-Pad $which
        if ($which -eq 'A') {
            if ($Online) { Room-Turn }   # (until B is in, or the script ends: two pairs do not host and search at the same time)
            if ($Online -and -not $NoForm) {
                Go '1B77'; Accept-Form 'host'
                if (-not (Ac4-WaitFocus @('1B81', '1B84') 30)) { Nav-Shot (Pair-Name 'mp2_stuck_A') | Out-Null; throw "A: after the form the highlight is on $(Ac4-Focus) (work\mp2_stuck_A$PairTag.png)" }
            } else { Go $(if ($Online) { '1B77' } else { '1B79' }) @('1B81', '1B84') 30 }
            if ($Trust) { Go '1B84'; Answer-Trust; if (-not (Ac4-WaitFocus @('1B8A') 30)) { throw 'A: not in the lobby after TRUST' } }
            else { Go '1B84' @('1B8A') 30 }
            # (the match goes on the server's list as its lobby comes up: the other copy finds it there a moment later)
            if ($Online -and -not (Ac4-WaitLog 'matchmaking: listed as' 20)) { throw 'A: the match did not come on the server''s list' }
            "A: in the lobby"
            Nav-Shot (Pair-Name 'mp2_a') | Out-Null
        } elseif (-not $NoEnter) {
            if (-not $Online) { Start-Sleep -Seconds 2; Go '1B78' @('1B8A') 45 } else { if ($Quick -and $asks) { Wait-FirstRoom $Server $logOfA $keys }; Go $(if ($Quick) { '1B7A' } else { '1B76' }); if (-not $NoForm) { Accept-Form 'search' }; if ($Trust) { Answer-Trust } }
            if ($Server -and -not $Quick) {   # the port's list of matches: A's
                if (-not (Ac4-WaitLog 'matchmaking: \d+ matches listed' 20)) { Nav-Shot (Pair-Name 'mp2_stuck_B') | Out-Null; "B: no list of matches (work\mp2_stuck_B$PairTag.png)"; return }
                Start-Sleep -Seconds 1
                Nav-Shot (Pair-Name 'mp2_list') | Out-Null
                if ($asks) { Ac4-TakeRoom $Server $logOfA $keys } else { Nav-Keys 'space' }
            }
            if (-not (Ac4-WaitFocus @('1B8A') $JoinWait)) { Nav-Shot (Pair-Name 'mp2_stuck_B') | Out-Null; "B: not in the lobby (highlight on $(Ac4-Focus), work\mp2_stuck_B$PairTag.png)"; return }
            "B: in the lobby"
            Start-Sleep -Seconds 2
            Nav-Shot (Pair-Name 'mp2_b') | Out-Null
        }
    }
    } finally { Room-Done }
    if (-not $NoEnter -and -not $SameSave) {   # (each lobby names the other's pilot, as he is called in his own game: "[ac4] pilot: 'NAME'")
        $names = @{}
        foreach ($which in 'A', 'B') { . Use-Pad $which; $m = Select-String -LiteralPath $env:NAV_LOG -Pattern "\[ac4\] pilot: '(.+)'" | Select-Object -Last 1; $names[$which] = if ($m) { $m.Matches[0].Groups[1].Value } else { 'Unknown' } }
        foreach ($which in 'A', 'B') {
            . Use-Pad $which; $other = $names[$(if ($which -eq 'A') { 'B' } else { 'A' })]
            if ($names.A -ceq $names.B) { "NAMES: both pilots are called '$other': nothing to tell them apart by" }
            elseif (Ac4-WaitLog "\[ac4\] lobby: members .*'$([regex]::Escape($other))'" 10) { "NAMES OK: ${which}, '$($names[$which])', sees '$other' in its lobby" }
            else { "NAMES BAD: ${which}'s lobby does not name '$other'" }
        }
    }
    if (($Fight -or $ShortTime) -and -not $NoEnter) {   # (-Fight: the map the pilots fight on, and with -ShortTime the shortest time: the match's length in the results says so)
        Ac4-LobbyRules @('A', 'B') $on -Time:$ShortTime -NoMap:(-not $Fight)
        @(if ($Fight) { 'map: PARABOLIC GROVE' }; if ($ShortTime) { 'time: the shortest' }) -join ', '
    }
    } else {   # (-Next: what the lobby had to say about the last match is closed first, as a player does)
        foreach ($c in 'A', 'B') {
            . $on $c
            for ($i = 0; $i -lt 5; $i++) {
                $said = Select-String -LiteralPath $logs[$c] -Pattern '\] overlay: (.*)$' | Select-Object -Last 1
                if (-not $said -or $said.Matches[0].Groups[1].Value -like 'closed*') { break }
                Nav-Keys 'backspace'; Start-Sleep -Milliseconds 700   # (B: it has nothing to choose)
            }
            if ((Ac4-Focus) -notin '1B8A', '1B90', '1B91', '1B94') { throw "${c}: not in the lobby (highlight on $(Ac4-Focus))" }
            "${c}: in the lobby"
        }
    }
    if ($Ready -and -not $NoEnter) {
        Ready-Start
        . $on 'A'
        "both ready, START pressed"
        if ($Fight) {   # (from now tools\pad_duel.ps1 flies each copy: it turns to the other pilot, goes near and fires, until the match is over)
            foreach ($n in 1, 2) {
                $waits = $Shooter -and $Shooter -ne 'AB'[$n - 1]
                Nav-Duel $n $logs["$('AB'[$n - 1])"] ($n -eq 1 -or [bool]$Shooter) -Quiet:($waits -and -not $Late) -Wait $(if ($waits) { $Late } else { 0 }) -Behind $behind[$n - 1] -WaitLog $logs["$('BA'[$n - 1])"]
            }
            # (A fires both weapons, B one once both are hit (the shoulder buttons, as the test save has them), so that two equal ACs do not destroy
            # each other at once)
            "both pilots fly: to each other, and fire"
        }
        if ($Result) {   # (the match to its end: both must have played it, with one winner; tools\ac4_match_check.ps1)
            . "$PSScriptRoot\ac4_match_check.ps1"
            $bad = @(Ac4-MatchResult $logOfA $logOfB -Minutes 6 -Pids $a.Id, $b.Id)
            $titles = @(if ($Online) { 'PLAYER MATCH' }); $bad += @(Ac4-JudgeTitles $logOfA 'A' $titles) + @(Ac4-JudgeTitles $logOfB 'B' $titles)
            if ($Again -and -not $bad.Count) {   # (another match in the same room, until each has fired: the shots are counted from 0 again)
                $from = @{}; foreach ($n in 1, 2) { $from[$n] = @(Get-Content $logs["$('AB'[$n - 1])"]).Count }
                function New-Lines([int]$n, [string]$rx) { @(Get-Content $logs["$('AB'[$n - 1])"] | Select-Object -Skip $from[$n]) -match $rx }
                if (-not (Both 'lobby')) { $bad += 'not both copies came back to the lobby' }
                else { try { Ready-Start } catch { $bad += "READY for the second match failed: $_" } }
                $end = (Get-Date).AddSeconds(60); while ((Get-Date) -lt $end -and -not ((New-Lines 1 'state: match AP') -and (New-Lines 2 'state: match AP'))) { Start-Sleep -Milliseconds 300 }
                $end = (Get-Date).AddSeconds(45); $k = 0
                while ((Get-Date) -lt $end -and -not ((New-Lines 1 'state: shot \d+ ') -and (New-Lines 2 'state: shot \d+ '))) {
                    foreach ($hold in '0 0 0 0 0 0 RightShoulder', '0 0 0 0 0 0') { foreach ($n in 1, 2) { try { Set-Content "$script:PadsDir\$n.hold" $hold -ErrorAction Stop } catch {} }; Start-Sleep -Milliseconds 300 }
                }
                foreach ($n in 1, 2) {
                    $c = 'AB'[$n - 1]; Nav-PadHold $n '0 0 0 0 0 0'
                    $shot = [regex]::Match("$(New-Lines $n 'state: shot \d+ ' | Select-Object -First 1)", 'shot (\d+) \(weapon \d+: (\d+) left, before (\d+)'); "${c}: the second match's first count: $($shot.Value)"
                    if (-not (New-Lines $n 'state: match AP')) { $bad += "${c}: no second match" } elseif (-not $shot.Success) { $bad += "${c}: no shot in the second match" }
                    elseif ([int]$shot.Groups[1].Value -ne [int]$shot.Groups[3].Value - [int]$shot.Groups[2].Value) { $bad += "${c}: the second match's shots are not counted from 0 ($($shot.Value))" }
                }
            }
            if ($bad.Count) { "MATCH BAD: $($bad -join '; ')" } else { 'MATCH OK: played to its end, one winner' }
        }
    }
    return
}
$env:NAV_NOLAUNCH = "1"
$toMp = "title; go 642,585 300; until top dialog is now 5s; wait 700; go 546,382 300; until hiding the CHANGE STORAGE 15s; wait 500; go 640,230 400; wait 900; go 546,382 300; wait 3000; go 640,382 800"
$env:NAV_PID = "$($a.Id)"; $env:NAV_LOG = $logOfA
$press = if ($Online) { "go 210,164 1500" } else { "go 210,226 1500" }   # ONLINE or SYSTEM LINK
# ONLINE: Xbox Live menu > PLAYER MATCH > CREATE MATCH (the port then presses SYSTEM LINK and CREATE MATCH itself); SYSTEM LINK: CREATE MATCH
$aSteps = if ($Online) { "$press; go 210,222 1500; go 210,336 2000; " + $(if ($NoForm) { "wait 5000" } else { "go 344,397 6000" }) + "; go 209,636 1500; wait 4000; shot mp2_a" } else { "$press; go 210,250 2500; go 209,636 1500; wait 4000; shot mp2_a" }
& powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\seq.ps1" -Steps "$toMp; $aSteps"
$env:NAV_PID = "$($b.Id)"; $env:NAV_LOG = $logOfB
$enter = if ($NoEnter) { "" } elseif ($Online) { "; $press; go 210,222 1500; go 210,$(if ($Quick) { 182 } else { 259 }) 2000; " + $(if ($NoForm) { "wait 7000" } else { "go 344,333 9000" }) + "; shot mp2_b" } else { "; $press; go 210,171 6000; shot mp2_b" }   # (ONLINE: PLAYER MATCH > CUSTOM MATCH: the port asks / uses the address, presses SYSTEM LINK and ENTER MATCH)
& powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\seq.ps1" -Steps "$toMp$enter"
