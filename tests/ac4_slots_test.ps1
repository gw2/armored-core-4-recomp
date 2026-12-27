# Players on other controllers than the first. The game takes all four: whoever presses START at PRESS START is its first player, and whoever else
# presses START in SPLIT-SCREEN is the second. Each has the saves, the name and the network ID of their own controller. Every copy here has four
# controllers (private ones), of which only the players' are pressed, and saves for these players only, each pilot named after his controller.
#   -Kind split -First 3 -Second 4   one copy: the first player on controller 3, SPLIT-SCREEN with the second on 4: the saves of both, SYSTEM by the
#                                    second player, a match started, ended by its pause menu, and the setup page again. The two saves have
#                                    different control settings (the first: vibration off; the second: 70 and the look up and down inverted), and
#                                    each player plays with their own
#   -Kind online                     two copies through the matchmaking server: a pilot on controller 4 hosts, one on controller 2 finds the match
#                                    (the ONLINE forms with these controllers too), and they fight it out
#   -Kind lan -First 4 -Second 2     the same by SYSTEM LINK, each copy with an address of its own on the test LAN (tools\test_lan.ps1): the pilot on
#                                    the first controller creates the match, the one on the second enters it
#
#   powershell -File tools\run_tests.ps1 -Slots        (this file is run by it)
#   ... -Count   prints how many results it gives, and runs nothing
param([ValidateSet('split', 'online', 'lan')][string]$Kind = 'split', [ValidateRange(1, 4)][int]$First = 3, [ValidateRange(1, 4)][int]$Second = 4,
      [string]$Server = 'acmp.duckdns.org', [switch]$Count, [int]$Worker = 0, [int]$CopyPid = 0, [int]$Slot = 0)
$Declared = if ($Kind -eq 'split') { 11 } else { 7 }
if ($Kind -eq 'online') { $First = 4; $Second = 2 }
if ($Count) { $Declared; exit 0 }
$root = Split-Path $PSScriptRoot -Parent
$tag = if ($Kind -eq 'split') { "slots$First$Second" } elseif ($Kind -eq 'lan') { "slotslan$First$Second" } else { 'slotson' }
function Log-Of([int]$n) { "$env:USERPROFILE\ac4_$tag$n.log" }
# The copy the presses go to, and the controller (1 to 4) of it they come from.
function Use-Copy([int]$n, [int]$id, [int]$controller) { $env:NAV_PID = "$id"; $env:NAV_PAD = "$controller"; $env:NAV_LOG = (Log-Of $n); $script:Ac4Log = $env:NAV_LOG; $script:who = "copy $n" }
function Go([string]$Id, [string[]]$Then = @(), [int]$Seconds = 20, [string]$Key = 'down') {
    if ($Id -and -not (Ac4-FocusTo $Id $Key)) { throw "$($script:who): could not reach $Id (highlight on $(Ac4-Focus))" }
    Nav-Keys 'space'
    if ($Then -and -not (Ac4-WaitFocus $Then $Seconds)) { throw "$($script:who): after $Id the highlight is on $(Ac4-Focus), not on $Then" }
    Start-Sleep -Milliseconds 700
}
if ($Worker) {   # --- one copy's way to the MULTIPLAYER menu, with its player's controller alone
    Use-Copy $Worker $CopyPid $Slot
    . "$root\tools\ac4_pad.ps1"; Nav-PadConnect
    try {
        $why = Ac4-PassTitle; if ($why) { throw $why }
        if (-not (Ac4-TitleTo '1F6')) { throw "MULTIPLAYER could not be highlighted on the title menu ($(Ac4-Title))" }
        Nav-Keys 'space'
        for ($i = 0; $i -lt 40; $i++) { $last = Select-String -Path $env:NAV_LOG -Pattern 'state: top=' | Select-Object -Last 1; if ($last -and $last.Line -match 'top_vtable=82047908') { break }; Start-Sleep -Milliseconds 250 }
        Start-Sleep -Milliseconds 500
        Go '' @('23F0') 15                                                                                  # "Load game progress data?" YES
        for ($i = 0; $i -lt 8 -and (Ac4-Focus) -ne '1B58'; $i++) { Nav-Keys 'space'; Start-Sleep -Milliseconds 2500 }   # the save, OK, OK
        if ((Ac4-Focus) -ne '1B58') { throw "MULTIPLAYER did not come up (highlight on $(Ac4-Focus))" }
        "copy ${Worker}: at the MULTIPLAYER menu"; exit 0
    } catch { "copy ${Worker}: $_"; exit 1 }
}
$script:results = 0; $script:fails = 0
function Result([string]$name, [bool]$ok, [string]$why = '') { $script:results++; if ($ok) { "PASS  $name" } else { $script:fails++; "FAIL  $name$(if ($why) { " : $why" })" } }
. "$root\tools\ac4_pad.ps1"
. "$root\tools\pair.ps1"   # (which of the two matches that can be up at once this is: its addresses, and its two of the kept pilots Team1 to 4)
$work = "$root\work\$tag"; New-Item -ItemType Directory -Force $work | Out-Null
$copies = @(if ($Kind -eq 'split') { @{ N = 1; Players = @($First, $Second) } } else { @{ N = 1; Players = @($First) }; @{ N = 2; Players = @($Second) } })
$dirs = @{}; foreach ($c in $copies) { $dirs[$c.N] = Test-Build "$root\ac4\out\build\win-amd64-relwithdebinfo" -Copy $c.N }   # (tests run each copy from a fixed folder: tools\test_build.ps1)
$id = @{}; $shake = @{ $First = 0; $Second = 70 }; $look = @{ $First = @(4, 5); $Second = @(5, 4) }
function Pilot([int]$controller) { "Pilot No$controller" }
function Lines-Of([int]$n, [string]$pattern) { @(Select-String -LiteralPath (Log-Of $n) -Pattern $pattern | ForEach-Object Line) }
# The saves of a copy: the test save once for each of its players, in the folder of their controller's profile, and none for another. The pilot's
# name is in two places of a save, 9 letters as in the test save.
function Make-Saves([string]$dir, [int[]]$players) {
    $ids = 'B13EBABEBABEBABE', 'B13EBABEBABEBABF', 'B13EBABEBABEBAC0', 'B13EBABEBABEBAC1'
    $keep = "$dir\save"; Move-Item "$dir\$($ids[0])" $keep
    Get-ChildItem $dir -Directory -Filter 'B13EBABE*' | Remove-Item -Recurse -Force
    foreach ($p in $players) {
        Copy-Item $keep "$dir\$($ids[$p - 1])" -Recurse
        foreach ($f in Get-ChildItem "$dir\$($ids[$p - 1])" -Recurse -Filter 'APGD.DAT') {
            $bytes = [IO.File]::ReadAllBytes($f.FullName); $letters = [Text.Encoding]::BigEndianUnicode.GetBytes((Pilot $p) + "`0")
            foreach ($at in 0x64, 0x2E4C) { [Array]::Copy($letters, 0, $bytes, $at, $letters.Length) }
            # (CONTROL OPTIONS, from 0x2DBC: the controls are one's own (2), the vibration, and at + 4 the buttons, of which 6 and 7 are the look up and down)
            if ($Kind -eq 'split') { $bytes[0x2DBC] = 2; $bytes[0x2DBD] = $shake[$p]; $bytes[0x2DC6], $bytes[0x2DC7] = $look[$p] }
            [IO.File]::WriteAllBytes($f.FullName, $bytes)
        }
    }
    Remove-Item $keep -Recurse -Force
}
# The saves that were opened, by user (0 to 3), as "0 2".
function Opened([int]$n) { (@(Lines-Of $n 'users: ContentOpen\(user \d.*-> 0\s*$' | ForEach-Object { [regex]::Match($_, 'user (\d)').Groups[1].Value }) | Sort-Object -Unique) -join ' ' }
try {
    $slots = @(Nav-PadsStart (4 * $copies.Count))
    foreach ($c in $copies) {
        $n = $c.N; $dir = Nav-TestData -Copy "$tag$n"; Make-Saves $dir $c.Players; Remove-Item (Log-Of $n) -ErrorAction SilentlyContinue
        $c.Base = 4 * ($n - 1)   # (its controllers among the test's)
        $in = "$root\work\input_$tag$n"; New-Item -ItemType Directory -Force $in | Out-Null
        $more = @(if ($Kind -eq 'online') {   # (the kept pilots of the four-player test)
            $kept = "$env:USERPROFILE\ac4_team_online\$((Pair-Teams)[$n - 1])"; New-Item -ItemType Directory -Force $kept | Out-Null
            "--ac4_net_ip=$(Pair-Ip $n)", "--ac4_online_port=$(Pair-Port)", "--ac4_online_name=Team$((Pair-Teams)[$n - 1])", "--ac4_online_dir=$($kept -replace '\\', '/')" } elseif ($Kind -eq 'lan') { "--ac4_net_ip=10.250.0.$n" })
        Start-Turn   # (never two in the same moment: tools\test_build.ps1)
        $p = Start-Process "$($dirs[$n])\ac4.exe" -WorkingDirectory $dirs[$n] -PassThru -ArgumentList (@('--fullscreen=false', '--window_width=1152', '--window_height=648', '--video_mode_width=1280', '--video_mode_height=720', '--log_level=debug',
            '--gpu_plugin=xenos', '--input_backend=xinput', '--mnk_mode=false', '--ac4_log_net=true', '--ac4_log_state=true', '--ac4_log_mouse_menu=true', '--ac4_log_users=true',
            "--user_data_root=$($dir -replace '\\', '/')", "--log_file=$((Log-Of $n) -replace '\\', '/')", "--ac4_test_input=`"$($in -replace '\\', '/')`"",
            "--ac4_test_pad=$($slots[$c.Base])", "--ac4_test_pad2=$($slots[$c.Base + 1])", "--ac4_test_pad3=$($slots[$c.Base + 2])", "--ac4_test_pad4=$($slots[$c.Base + 3])") + $more + @(Nav-GameArgs $n))   # (run_tests.ps1 -GameArgs)
        $id[$n] = $p.Id; Keep-Log (Log-Of $n) "$tag$n" $p.Id   # (a failed test's logs are kept: tools\keep_logs.ps1)
    }
    if ($copies.Count -eq 2) { Nav-MultiLayout $id[1], $id[2] } else { Nav-PlaceOnce $id[1] }
    Nav-Mute @($id.Values)
    $run = @(foreach ($c in $copies) { $w = Start-Process powershell -PassThru -WindowStyle Hidden -RedirectStandardOutput "$work\boot$($c.N).txt" -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Kind', $Kind, '-First', $First, '-Second', $Second, '-Worker', $c.N, '-CopyPid', $id[$c.N], '-Slot', ($c.Base + $c.Players[0]); $null = $w.Handle; $w })
    $run | Wait-Process -Timeout 200 -ErrorAction SilentlyContinue
    foreach ($c in $copies) { Get-Content "$work\boot$($c.N).txt" | ForEach-Object { "  $_" } }
    $there = -not @($run | Where-Object { -not $_.HasExited -or $_.ExitCode }).Count
    Result "START and the menus to MULTIPLAYER with controller $(@($copies | ForEach-Object { $_.Players[0] }) -join ' and ')" $there
    if (-not $there) { throw 'not at the MULTIPLAYER menu' }
    $right = @($copies | Where-Object { (Opened $_.N) -ne "$($_.Players[0] - 1)" })
    Result 'the save that was loaded is that controller''s' (-not $right.Count) "users whose saves were opened: $(@($copies | ForEach-Object { "copy $($_.N): $(Opened $_.N)" }) -join '; ')"

    if ($Kind -eq 'split') {
        Use-Copy 1 $id[1] $First; Start-Sleep -Seconds 1
        $null = Ac4-FocusTo '1B5A'; Go '1B5A'; Start-Sleep -Milliseconds 1800
        $env:NAV_PAD = "$Second"; Nav-Keys 'enter'   # ("press START": the second player's controller)
        Result "SPLIT-SCREEN: START on controller $Second makes it the second player's, and the setup page comes up" (Ac4-WaitFocus @('1C2A') 15) "highlight on $(Ac4-Focus)"
        $done = Ac4-WaitLog 'split: both loaded:' 40; $said = "$(Lines-Of 1 'split: both loaded:' | Select-Object -Last 1)"
        Result 'each player has the pilot of their own controller''s save' ($done -and $said -match [regex]::Escape("player 1 is '$(Pilot $First)' (user $($First - 1)), player 2 is '$(Pilot $Second)' (user $($Second - 1))")) $said
        $opened = Opened 1; $want = (@(($First - 1), ($Second - 1)) | Sort-Object) -join ' '
        $asked = "$(Lines-Of 1 'split: asking for player 2''s storage device' | Select-Object -Last 1)"
        Result 'no save of another controller was opened, and the storage device was asked for the second player' ($opened -eq $want -and $asked -match "\(user $($Second - 1)\)") "users whose saves were opened: $opened; $asked"
        # --- SYSTEM, PLAYER 02: the second player's own menu, by their controller
        if (-not (Ac4-WaitFocus @('1C2A') 15)) { throw "not on the setup page after the loads (highlight on $(Ac4-Focus))" }
        Start-Sleep -Seconds 1; $env:NAV_PAD = "$First"
        Go '1C2E' @('1C34', '1C35'); if (-not (Ac4-FocusTo '1C35')) { throw "PLAYER 02 was not reached (highlight on $(Ac4-Focus))" }
        $env:NAV_PAD = "$Second"; Nav-Keys 'space'; $up = Ac4-WaitFocus @('2328', '2329') 15; Start-Sleep -Milliseconds 1500; $at = Ac4-Focus
        Nav-Keys 'backspace'; $back = Ac4-WaitFocus @('1C2A', '1C2E', '1C34', '1C35') 10
        Result "SYSTEM, PLAYER 02 opens and closes with controller $Second" ($up -and $back) "highlight on $at, then on $(Ac4-Focus)"
        # --- a match
        $env:NAV_PAD = "$First"; for ($i = 0; $i -lt 3 -and (Ac4-Focus) -in '1C34', '1C35'; $i++) { Nav-Keys 'backspace'; Start-Sleep -Milliseconds 1200 }
        Go '1C2A' @('6', '7') 10 'up'; if ((Ac4-Focus) -eq '7') { Nav-Keys 'left'; Start-Sleep -Milliseconds 500 }; Nav-Keys 'space'
        $plays = Ac4-WaitLog 'picture: gameplay' 60
        Result 'the match starts' $plays "highlight on $(Ac4-Focus)"
        if (-not $plays) { throw 'no match' }
        $made = @(Lines-Of 1 'split: the match has player' | Select-Object -Last 2 | ForEach-Object { $_ -replace '^.*has player ', '' })
        $want = @("1 (user $($First - 1)) with vibration $($shake[$First]), up and down $($look[$First])", "2 (user $($Second - 1)) with vibration $($shake[$Second]), up and down $($look[$Second])")
        Result 'the match has each player''s own vibration and look direction, from their save' (($made -join '; ') -eq ($want -join '; ')) "$($made -join '; ')"
        Start-Sleep -Seconds 12   # (the countdown takes no START)
        foreach ($c in $First, $Second, $First, $Second) { $env:NAV_PAD = "$c"; Nav-Keys 'e,q,e,q' }   # (both fire both arms' weapons)
        $on2 = Ac4-WaitLog "test pad $($slots[$Second - 1]): shakes" 5; $on1 = [bool](Lines-Of 1 "test pad $($slots[$First - 1]): shakes").Count
        Result "controller $Second shakes in the match, and controller $First, whose player has vibration off, does not" ($on2 -and -not $on1) "controller $Second`: $on2, controller $First`: $on1"
        $start = @(foreach ($c in $First, $Second) { "$(Lines-Of 1 "users: starting settings of user $($c - 1):" | Select-Object -Last 1)" -replace '^.*user \d: ', '' })
        Result 'a new pilot would start with the same settings on both controllers' ($start[0] -and $start[0] -eq $start[1]) ($start -join '; ')
        $env:NAV_PAD = "$Second"; Nav-Keys 'enter'; Start-Sleep -Seconds 2   # (the second player pauses it, and ends it)
        $paused = $false   # (the question starts on CANCEL)
        $end = (Get-Date).AddSeconds(60); while ((Ac4-Focus) -ne '1C2A' -and (Get-Date) -lt $end) { if ((Ac4-Focus) -in '2', '7') { Nav-Keys 'left'; Start-Sleep -Milliseconds 500 }; if ((Ac4-Focus) -in '1', '6') { $paused = $true; Nav-Keys 'space' }; Start-Sleep -Milliseconds 1500 }
        $crash = -not (Get-Process -Id $id[1] -ErrorAction SilentlyContinue) -or (Lines-Of 1 '\[ac4\] crash:').Count
        Result 'the second player''s START pauses it, it is ended there, and the setup page is back' ((Ac4-Focus) -eq '1C2A' -and $paused -and -not $crash) "highlight on $(Ac4-Focus), crashed: $crash"
    } else {
        # (not $pad: the pads' own scripts have a variable of that name)
        $padOf = @{}; foreach ($c in $copies) { $padOf[$c.N] = $c.Base + $c.Players[0] }
        $on = { param($n) Use-Copy $n $id[$n] $padOf[$n] }
        if ($Kind -eq 'lan') {
            foreach ($n in 1, 2) { . $on $n; Go '1B59' @('1B78', '1B79') }
            . $on 1; Go '1B79' @('1B81', '1B84') 30; Go '1B84' @('1B8A') 30
            Start-Sleep -Seconds 2; . $on 2; Go '1B78'
        } else {
        foreach ($n in 1, 2) { . $on $n; Go '1B58' @('1B6C', '1B6D'); Go '1B6D' @('1B7A', '1B76', '1B77') }
        Room-Turn   # (until the other pilot is in: the other match does not host and search meanwhile)
        . $on 1; Go '1B77'; Ac4-Form 'host' $Server; if (-not (Ac4-WaitFocus @('1B81', '1B84') 30)) { throw "copy 1: after the form the highlight is on $(Ac4-Focus)" }
        Go '1B84' @('1B8A') 30; if (-not (Ac4-WaitLog 'matchmaking: listed as' 20)) { throw 'copy 1: the match did not come on the server''s list' }
        . $on 2; Go '1B76'; Ac4-Form 'connect' $Server; if (-not (Ac4-WaitLog 'matchmaking: \d+ matches listed' 20)) { throw 'copy 2: no list of matches' }
        Start-Sleep -Milliseconds 1200; Ac4-TakeRoom $Server (Log-Of 1) "$env:USERPROFILE\ac4_team_online\$((Pair-Teams)[1])\online_key.txt"
        }
        $joined = Ac4-WaitFocus @('1B8A') 45; Room-Done
        Result "the pilot on controller $First hosts and the one on controller $Second joins$(if ($Kind -eq 'online') { ', each filling in the form with that controller' })" $joined "copy 2: highlight on $(Ac4-Focus)"
        if (-not $joined) { throw 'not both in the lobby' }
        $ids = @{}; foreach ($c in $copies) { $m = [regex]::Match("$(Lines-Of $c.N 'the network knows this copy as')", "as (\w+) \(user $($c.Players[0] - 1)\)"); $ids[$c.N] = $m.Groups[1].Value }
        Result 'the network knows each by an ID of that controller''s' ($ids[1] -and $ids[2] -and $ids[1] -ne $ids[2]) "copy 1: $($ids[1]), copy 2: $($ids[2])"
        $names = @(foreach ($c in $copies) { $n = $c.N; . $on $n; Ac4-WaitLog "\[ac4\] lobby: members .*'$(Pilot $copies[2 - $n].Players[0])'" 10 })
        Result 'each lobby names the other pilot, as in the save of their controller' ($names -notcontains $false) "$(@($copies | ForEach-Object { Lines-Of $_.N 'lobby: members' | Select-Object -Last 1 }) -join ' / ')"
        # --- the fight, tools\pad_duel.ps1: they turn to each other, go near and fire, one with both weapons
        Start-Sleep -Seconds 1; Ac4-LobbyRules @(1, 2) $on
        $behind = @(foreach ($n in 1, 2) { (Get-Item -LiteralPath (Log-Of $n)).Length })
        foreach ($n in 2, 1) { . $on $n; Go '1B8A' }
        if (-not (Ac4-WaitFocus @('1B9F') 15)) { throw "copy 1: START did not come up after READY on both (highlight on $(Ac4-Focus))" }
        Nav-Keys 'space'
        if (-not (Ac4-WaitFocus @('0') 6) -and (Ac4-Focus) -eq '1B9F') { Ac4-Note RETRY 'copy 1: START did nothing in 6 s: pressed again'; Nav-Keys 'space' }
        $logs = @((Log-Of 1), (Log-Of 2))
        foreach ($n in 1, 2) { Nav-Duel $padOf[$n] $logs[$n - 1] ($n -eq 1) -Behind $behind[$n - 1] }
        . "$root\tools\ac4_match_check.ps1"
        $bad = @(Ac4-MatchResult $logs[0] $logs[1] -Minutes 6 -Pids $id[1], $id[2])
        Result 'they fight the match to its end, with one winner' (-not $bad.Count) ($bad -join '; ')
        $wrong = @($copies | Where-Object { (Opened $_.N) -ne "$($_.Players[0] - 1)" })
        Result 'and no save of another controller was opened on the way' (-not $wrong.Count) "$(@($copies | ForEach-Object { "copy $($_.N): $(Opened $_.N)" }) -join '; ')"
    }
} catch { "stopped: $_" } finally {
    Room-Done
    foreach ($n in $id.Keys) { Stop-Process -Id $id[$n] -Force -ErrorAction SilentlyContinue; Copy-Item (Log-Of $n) "$work\copy$n.log" -ErrorAction SilentlyContinue }
    Nav-PadsStop
}
if ($script:results -ne $Declared) { "this run gave $($script:results) results, but the script declares $Declared"; exit 1000 }
exit $script:fails
