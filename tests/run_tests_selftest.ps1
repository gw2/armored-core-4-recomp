# Tests of tools\run_tests.ps1 (Armored Core 4's one script for the tests), with no game: which tests each switch picks and how
# each is run, that the online test goes to the matchmaking server, that a run writes its table and status, and that the status
# window opens without taking the focus and off the main screen. Starts no game, connects no pad, presses nothing.
#
#   powershell -File tests\run_tests_selftest.ps1        prints each check; the exit code is the number of failures
#   ... -Count   prints how many checks it makes, and runs none (tools\run_tests.ps1 counts every test's total before a run)
# $Declared is that number: a run that makes another number of checks says so and fails, so it is kept right.
param([switch]$Count)
$Declared = 274
if ($Count) { $Declared; exit 0 }
$root = Split-Path $PSScriptRoot -Parent
$fails = 0; $checks = 0
function Check([string]$name, [bool]$ok, [string]$why = '') {
    $script:checks++
    if ($ok) { "ok    $name" } else { $script:fails++; "FAIL  $name$(if ($why) { " : $why" })" }
}
$rt = "$root\tools\run_tests.ps1"
$env:RUN_TESTS_DIR = "$root\work\run_tests_selftest"   # (never the files of a run going on)
$env:RUN_TESTS_CHANGED = '-'   # (these checks do not depend on what this branch changes: tests\menu_scope_selftest.ps1 checks Short / Full)
function Run-List([string[]]$a) { @(& powershell -NoProfile -ExecutionPolicy Bypass -File $rt @a -List | Where-Object { $_ -notmatch '^menu suite:' }) }

# --- every script parses ---
foreach ($f in @(Get-ChildItem "$root\tools\*.ps1", "$root\tests\*.ps1")) {
    $errs = $null; [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$errs)
    if ($errs) { Check "$($f.Name) parses" $false ($errs[0].Message) }
}
Check 'every script of tools\ and tests\ parses' $true

# --- nothing in the repository names a folder of the PC it is written on: another PC builds and tests from it as it is ---
$tracked = @(& git -C $root -c core.quotepath=false ls-files)
$own = '(?i)[a-z]:[\\/]+users[\\/]+(?!<|%|\.\.\.|you\b|name\b)[a-z0-9._-]+|' + [regex]::Escape($env:COMPUTERNAME)
$named = @($tracked | ForEach-Object { Get-Item -LiteralPath "$root\$_" -ErrorAction SilentlyContinue } | Where-Object { $_.Length -lt 2MB } | Select-String -Pattern $own | ForEach-Object { "$($_.Filename):$($_.LineNumber)" })
Check 'no file of the repository names a folder of this PC' ($tracked.Count -gt 100 -and -not $named.Count) ($named -join ', ')
$bats = @($tracked | Where-Object { $_ -match '\.(bat|cmake)$|CMakeLists\.txt$|CMakePresets\.json$|_manifest\.toml$' })
$fixed = @($bats | ForEach-Object { Select-String -LiteralPath "$root\$_" -Pattern '(?i)(?<![a-z])[a-z]:[\\/]' } | ForEach-Object { "$($_.Filename):$($_.LineNumber)" })
Check 'the build files have no fixed path at all' ($bats.Count -ge 4 -and -not $fixed.Count) ($fixed -join ', ')

# --- the switches (the same names as For Answer's) ---
$all = @(Run-List @())
Check 'with no switch every test is listed (58: playing, version, rematch, server-guide, server-docker, server-game, cheats, watch, testinput, skipintro-off and security-relay too, as For Answer''s, startup, display, fps, match-list, controller, board, own-board, default-server, team-3, team-4, online-3, online-4, online-4of8, slots-3and4, slots-2and1, slots-online, slots-name, regulation, regulation-old, regulation-lan, slots-lan, slots-lan-3, quick, draw, trade, ranked, ranked-address, ranked-points, ranked-4 and server-hostile)' ($all.Count -eq 58) ($all -join ' | ')
Check '-All is the same as no switch' (@(Run-List @('-All')).Count -eq 58)
foreach ($pair in @(@('-SelfTest', 'selftest'), @('-OwnPad', 'ownpad'), @('-Menus', 'menus'), @('-TestInput', 'testinput'),
                    @('-Lan', 'lan'), @('-Fuzz', 'fuzz'), @('-Tunnel', 'tunnel'), @('-Https', 'https'), @('-Startup', 'startup'), @('-Display', 'display'), @('-Fps', 'fps'), @('-MatchList', 'match-list'), @('-Controller', 'controller'), @('-Board', 'board'), @('-OwnBoard', 'own-board'), @('-DefaultServer', 'default-server'), @('-Draw', 'draw'), @('-Rematch', 'rematch'), @('-Trade', 'trade'), @('-CleanBuild', 'cleanbuild'))) {
    $l = @(Run-List @($pair[0]))
    Check "$($pair[0]) picks $($pair[1]) only" ($l.Count -eq 1 -and $l[0] -match "^$($pair[1])\s") ($l -join ' | ')
}
$l = @(Run-List @('-Documents'))
Check '-Documents picks the player instructions and the version number' ($l.Count -eq 2 -and $l[0] -match '^playing\s.*playing_test\.py$' -and $l[1] -match '^version\s.*version_test\.py$') ($l -join ' | ')
$l = @(Run-List @('-ServerGuide'))
Check '-ServerGuide does the server guide without Docker, with it, and with the game, and never names the running server' ($l.Count -eq 3 -and $l[0] -match '^server-guide\s.*test_guide\.py$' -and $l[1] -match '^server-docker\s.*-Part setup$' -and $l[2] -match '^server-game\s.*-Part game$' -and -not ($l -match 'duckdns')) ($l -join ' | ')
$l = @(Run-List @('-Cheats'))
Check '-Cheats picks the matches with a cheating copy and the judging alone' ($l.Count -eq 2 -and $l[0] -match '^cheats\s.*-Server acmp\.duckdns\.org' -and $l[1] -match '^watch\s') ($l -join ' | ')
$l = @(Run-List @('-TeamMatch'))
Check '-TeamMatch plays SYSTEM LINK with three copies and with four, and ONLINE with three, four, and four in a TEAM MATCH 8' ($l.Count -eq 5 -and @($l -match '-Online -Server acmp\.duckdns\.org|-Online -Rules 8 -Server acmp\.duckdns\.org').Count -eq 3 -and $l[0] -match '^team-3\s.*-Players 3$' -and $l[1] -match '^team-4\s.*-Players 4$') ($l -join ' | ')
$l = @(Run-List @('-Slots'))
Check '-Slots plays SPLIT-SCREEN on controllers 3 and 4 and on 2 and 1, ONLINE, SYSTEM LINK twice, and types with controller 2' ($l.Count -eq 6 -and $l[0] -match '^slots-3and4\s.*-First 3 -Second 4' -and $l[1] -match '^slots-2and1\s.*-First 2 -Second 1' -and $l[2] -match '^slots-online\s.*-Kind online -Server acmp\.duckdns\.org' -and $l[3] -match '^slots-name\s.*-Kind name' -and $l[4] -match '^slots-lan\s.*-Kind lan -First 4 -Second 2' -and $l[5] -match '^slots-lan-3\s.*-Kind lan -First 3 -Second 1') ($l -join ' | ')
$l = @(Run-List @('-Regulation'))
Check '-Regulation plays a match on the regulation the host sets, and keeps a pilot out who has only the first, through acmp.duckdns.org and by SYSTEM LINK' ($l.Count -eq 3 -and $l[0] -match '^regulation\s.*-Kind regulation -Server acmp\.duckdns\.org' -and $l[1] -match '^regulation-old\s.*-Kind regulation-old -Server acmp\.duckdns\.org' -and $l[2] -match '^regulation-lan\s.*-Kind regulation-lan') ($l -join ' | ')
$l = @(Run-List @('-Online'))
Check '-Online plays two copies by CUSTOM MATCH and by QUICK MATCH' ($l.Count -eq 2 -and $l[0] -match '^online\s' -and $l[1] -match '^quick\s.*-Quick') ($l -join ' | ')
$l = @(Run-List @('-SkipIntro'))
Check '-SkipIntro picks skipintro (the ON copy) and skipintro-off (the OFF copy) only' ($l.Count -eq 2 -and $l[0] -match '^skipintro\s.*-Part on' -and $l[1] -match '^skipintro-off\s.*-Part off') ($l -join ' | ')
$l = @(Run-List @('-SameSave'))
Check '-SameSave picks the same-save test over SYSTEM LINK and over ONLINE' ($l.Count -eq 2 -and $l[0] -match '^samesave-lan\s.*same_save_test\.ps1 -Lan' -and $l[1] -match '^samesave-online\s.*same_save_test\.ps1 -Server acmp\.duckdns\.org') ($l -join ' | ')
$l = @(& powershell -NoProfile -ExecutionPolicy Bypass -File $rt -Menus -Short -List)
Check '-Short plays the short suite whatever the automatic pick says' ($l[0] -match 'menu_suite\.ps1 -Short\s*$' -and ($l -match '^menu suite: Short \(asked for with -Short\)').Count -eq 1) ($l -join ' | ')
$l = @(& powershell -NoProfile -ExecutionPolicy Bypass -File $rt -Menus -Short -Full -List 2>&1)
Check '-Short with -Full is refused' (($l -join ' ') -match 'not both') ($l -join ' | ')
$l = @(Run-List @('-Menus', '-Copies', '2'))
Check 'the menu suite''s groups go to the shared queue, for at most -Copies copies (4 unless given)' ($l[0] -match 'menu_suite\.ps1\s*$' -and (Get-Content $rt -Raw) -match '\[ValidateRange\(1, 4\)\]\[int\]\$Copies = 4' -and (Get-Content $rt -Raw) -match '-Groups \$order -Cap \$Copies') ($l -join ' | ')
$suiteText = Get-Content "$root\tools\menu_suite.ps1" -Raw
$rtTextQ = Get-Content $rt -Raw
Check 'each copy of a run has its own folder, pads and log, by its spot (w1 to w4); every other test its own pads and copy name' ($rtTextQ -match 'NAV_PADS_DIR = "\$root\\work\\pads_w\{n\}"; NAV_COPY = ''w\{n\}''; NAV_LOG = "[^"]*ac4_suite_run_w\{n\}\.log"' -and $rtTextQ -match 'NAV_PADS_DIR = "\$root\\work\\pads_\$tag"; NAV_COPY = \$tag')
Check 'a pad with no number (a real one with no controller slot, 255) is refused, and its pads are stopped' ((Get-Content "$root\tools\nav.ps1" -Raw) -match '(?s)function Nav-PadsStart.*?\$_ -lt \$\(if \(\$Real\) \{ 0 \} else \{ 10 \}\).*?Nav-PadsStop\s*\r?\n\s*throw')
Check 'the menu suite stops its pads on every way out' (@([regex]::Matches($suiteText, 'exit 99')).Count -eq @([regex]::Matches($suiteText, 'Nav-PadsStop; exit 99')).Count -and $suiteText -match 'finally \{ Pad2-Stop -NoBoot \| Out-Null; Nav-PadsStop \}\s*\r?\nexit \$fail')
$padsText = Get-Content "$root\tools\pads.ps1" -Raw; $navText3 = Get-Content "$root\tools\nav.ps1" -Raw
Check 'the pads quit by themselves when their owner is gone (pads.ps1 -Owner, given by Nav-PadsStart)' ($padsText -match '\[int\]\$Owner = 0' -and $padsText -match 'Get-Process -Id \$Owner' -and $navText3 -match '\$owner = if \(\$env:NAV_PADS_OWNER\)' -and $navText3 -match "'-Owner', \`$owner")
Check 'the one-pad path (Nav-PadConnect) makes a private controller of its own, and Nav-Launch never starts a copy without one' ($navText3 -match '(?s)function Nav-PadConnect.*?Nav-PadsStart 1 \| Out-Null' -and $navText3 -match "(?s)function Nav-Launch.*?-like '--ac4_test_pad=\*'.*?Nav-PadConnect")
# (Windows lets any controller, a virtual one too, drive its own apps in front: found 2026-12-19, the presses moved about in Snipping Tool)
$makers = @(Get-ChildItem "$root\tools\*.ps1", "$root\tests\*.ps1" | Where-Object { $_.Name -ne 'run_tests_selftest.ps1' } | Select-String -Pattern 'CreateXbox360Controller|ViGEmClient' | Where-Object { $_.Line -notmatch '^\s*#' } | ForEach-Object { Split-Path $_.Path -Leaf } | Sort-Object -Unique)
$real = @(Get-ChildItem "$root\tools\*.ps1", "$root\tests\*.ps1" | Where-Object { $_.Name -notin 'run_tests_selftest.ps1', 'nav.ps1', 'pads.ps1', 'testpad.ps1' } | Select-String -Pattern 'Nav-PadsStart.*-Real|New-TestPad.*-Real|New-OddPad|pads\.ps1.*-Real' | Where-Object { $_.Line -notmatch '^\s*#' } | ForEach-Object { Split-Path $_.Path -Leaf } | Sort-Object -Unique)
Check 'only the own-pad test and the test of an unknown controller put a controller into Windows' (($makers -join ',') -eq 'testpad.ps1' -and ($real -join ',') -eq 'ac4_controller_test.ps1,own_pad_test.ps1') "made in: $($makers -join ', '); asked for by: $($real -join ', ')"
. "$root\tools\testpad.ps1"
$tp = New-TestPad; $tp2 = New-TestPad
$m = [IO.MemoryMappedFiles.MemoryMappedFile]::OpenExisting("Local\ac_test_pad_$($tp.Slot)"); $vw = $m.CreateViewAccessor(0, 64)
$tp.Button('a', $true); $tp.Button('LeftShoulder', $true); $tp.Axis('LeftThumbY', -32768); $tp.Axis('RightThumbX', 6000); $tp.Slider('RightTrigger', 255)
Check 'a private controller: two never share a number, and its memory says what is pressed (A, LB, stick down, right stick, RT)' ($tp.Slot -ge 10 -and $tp2.Slot -ge 10 -and $tp.Slot -ne $tp2.Slot -and $vw.ReadUInt16(8) -eq 0x1100 -and $vw.ReadByte(10) -eq 0 -and $vw.ReadByte(11) -eq 255 -and $vw.ReadInt16(12) -eq 0 -and $vw.ReadInt16(14) -eq -32768 -and $vw.ReadInt16(16) -eq 6000) "numbers $($tp.Slot), $($tp2.Slot); buttons $('{0:X4}' -f $vw.ReadUInt16(8))"
$tp.Disconnect(); $tp2.Disconnect()
Check 'and holds nothing once it is let go' ($vw.ReadUInt64(8) -eq 0 -and $vw.ReadUInt32(16) -eq 0)
$vw.Dispose(); $m.Dispose()
Check 'Nav-Stop closes only test copies (a test folder or a test pad), never every ac4.exe' ($navText3 -match '(?s)function Nav-Stop \{.*?ac4_test_\[A-Za-z0-9\]\+\|--ac4_test_pad=' -and $navText3 -notmatch 'Get-Process \$script:Game -ErrorAction SilentlyContinue \| Stop-Process')
$hp = Get-Content "$root\tools\hold_pad.ps1" -Raw; $mt2 = Get-Content "$root\tools\mp_test.ps1" -Raw
$rc = @(& powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tests\raise_clicked_check.ps1"); $rcCode = $LASTEXITCODE
Check 'a clicked window that a test window covers comes to the front, and nothing takes the focus (tests\raise_clicked_check.ps1)' ($rcCode -eq 0) (($rc | Where-Object { $_ -match '^FAIL' }) -join '; ')
# (the pilot of a test match, tools\pad_duel.ps1 as Nav-Duel starts it, with a made-up log and no game)
. "$root\tools\pad_duel.ps1" -Library
Check 'the pilot turns to the side the enemy is on, never further than the stick goes, and not when they are straight ahead' ((Duel-Turn 40) -gt 0 -and (Duel-Turn -40) -lt 0 -and (Duel-Turn 1) -eq 0 -and (Duel-Turn 180) -eq 32767 -and (Duel-Turn -180) -eq -32767)
Check 'a partner in the line of fire: it steps to the other side, and not for one beside or far behind the enemy' ((Duel-Clear @(, @(40, 5)) 90) -eq -1 -and (Duel-Clear @(, @(40, -5)) 90) -eq 1 -and (Duel-Clear @(, @(40, 90)) 90) -eq 0 -and (Duel-Clear @(, @(400, 0)) 90) -eq 0 -and (Duel-Clear @() 90) -eq 0)
Check 'a pilot who has not moved for a second is braced, but not before BATTLE START; sliding less than 2 m is standing' ((Duel-Moved '1.0 2.0 3.0' '1.0 2.0 5.5') -and -not (Duel-Moved '-1.0 2.0 3.0' '-1.9 2.0 3.9') -and (Duel-Moved '' '1.0 2.0 3.0') -and (Duel-Moved '100 5' '100 6') -and (Duel-Braced 1.2 $true) -and -not (Duel-Braced 0.5 $true) -and -not (Duel-Braced 30 $false))
Check 'it goes on once it looks that way, brakes in time, and backs off when too near' ((Duel-Go 90 500 0 $true 80) -eq 0 -and (Duel-Go 5 500 0 $true 80) -eq 32767 -and (Duel-Go 5 200 150 $true 80) -eq -32767 -and (Duel-Go 5 100 0 $false 80) -eq 0 -and (Duel-Go 5 30 0 $false 80) -eq -32767)
$fd = "$root\work\run_tests_selftest\fire"; Remove-Item $fd -Recurse -Force -ErrorAction SilentlyContinue; New-Item -ItemType Directory -Force $fd | Out-Null
'1' | Set-Content "$fd\slots.txt"; [IO.File]::WriteAllText("$fd\a.log", "x match over (the one before)`r`n"); $before = (Get-Item "$fd\a.log").Length
$pl = Start-Process powershell -PassThru -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$root\tools\pad_duel.ps1`"", '-Pad', '1', '-Seconds', '60', '-PadsDir', "`"$fd`"", '-Log', "`"$fd\a.log`"", '-Behind', "$before"
# (what the game would log: five times a second where the enemy is, and $also once; until the pad holds something like $what)
function Holds([string]$what, [string]$sight, [string]$also = '') {
    $end = (Get-Date).AddSeconds(12); if ($also) { [IO.File]::AppendAllText("$fd\a.log", "x state: $also`r`n") }
    do {
        if ($sight) { [IO.File]::AppendAllText("$fd\a.log", "[2026-01-01 $(Get-Date -Format HH:mm:ss.fff)] [ac4] state: sight $sight`r`n") }
        $now = "$(Get-Content "$fd\1.hold" -ErrorAction SilentlyContinue)".Trim(); if ($now -match $what) { return $true }; Start-Sleep -Milliseconds 200
    } while ((Get-Date) -lt $end)
    $script:held = $now; return $false
}
Check 'an enemy behind it on the left: it turns left, and does not go yet' (Holds '^0 0 -\d+ 0 0 0$' '600 -150 2' 'match AP 900 900 900') "holds '$held'"
Check 'the enemy ahead and far away: on towards them, with boost' (Holds '^0 32767 0 0 255 (0|255)$' '600 0 2') "holds '$held'"
Check 'in range the weaker pilot fires both weapons while a pilot of the match has lost no AP' ((Holds ' RightShoulder,LeftShoulder pulse$' '100 0 2') -and (Holds ' RightShoulder,LeftShoulder pulse$' '100 0 2' 'match AP 900 880 850')) "holds '$held'"
Check 'with a partner in between it fires nothing and steps aside on its way in' (Holds '^-32767 32767 0 0 255 0$' '100 0 2 partner 50 3') "holds '$held'"
Check 'braced, with the enemy to one side: it walks, without boost and without fire' (Holds '^-?32767 0 [1-9]\d+ 0 0 0$' '100 20 2') "holds '$held'"
Check 'and nothing more once all have: no two pilots shot down at once' (Holds '^0 (0|32767) 0 0 0 0$' '100 0 2' 'match AP 890 880 850') "holds '$held'"
Check 'with no enemy to see it holds nothing' (Holds '^0 0 0 0 0 0$' '') "holds '$held'"
[IO.File]::AppendAllText("$fd\a.log", "x match over: slot 0 of 3`r`n"); $ended = $pl.WaitForExit(8000)
Check 'and it ends when the match is over' ($ended -and "$(Get-Content "$fd\1.hold")".Trim() -eq '0 0 0 0 0 0')
# (one who fires only after so much damage, by the other copy's log: against the shield cheat, tests\ac4_cheat_test.ps1)
Set-Content "$fd\b.log" 'x state: hit the pilot at 1 for 900'; $before = (Get-Item "$fd\a.log").Length
$pl = Start-Process powershell -PassThru -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$root\tools\pad_duel.ps1`"", '-Pad', '1', '-Seconds', '60', '-PadsDir', "`"$fd`"", '-Log', "`"$fd\a.log`"", '-Behind', "$before", '-Wait', '500', '-WaitLog', "`"$fd\b.log`""
$far = Holds '^0 32767 0 0 255 ' '600 0 2' 'match AP 900 900 900'; $early = Holds 'pulse$' '78 0 2'; [IO.File]::AppendAllText("$fd\b.log", "x state: hit the pilot at 1 for 300`r`nx state: hit the pilot at 1 for 250`r`n"); $late = Holds 'pulse$' '78 0 2'
[IO.File]::AppendAllText("$fd\a.log", "x match over: slot 0 of 2`r`n"); [void]$pl.WaitForExit(8000); if (-not $pl.HasExited) { $pl.Kill() }
Check 'one who waits fires only once so much damage was shot by the other copy''s log' ($far -and -not $early -and $late) "far $far, before $early, after $late"
if (-not $ended) { Stop-Process -Id $pl.Id -Force -ErrorAction SilentlyContinue }
Check 'hold_pad.ps1 refuses a pad with no number and writes it for --ac4_test_pad' ($hp -match '\$slot -lt 0' -and $hp -match 'padhold_slot\.txt')
Check 'mp_test.ps1 uses the pads of pads.ps1 and ties its game to them' ($mt2 -match 'Nav-PadsStart 2' -and $mt2 -match '--ac4_test_pad=\$\(\$slots\[0\]\)' -and $mt2 -notmatch 'CreateXbox360Controller')
Check 'the menu suite and the skip-intro test stop their pads in a finally' ($suiteText -match '(?s)\ntry \{.*\n\} finally \{ Pad2-Stop -NoBoot \| Out-Null; Nav-PadsStop \}' -and (Get-Content "$root\tools\skip_intro_test.ps1" -Raw) -match '(?s)\} finally \{.*?Nav-PadsStop')
Check 'the same-save test owns mp2''s pads (NAV_PADS_OWNER), so they live through the fight' ((Get-Content "$root\tools\same_save_test.ps1" -Raw) -match 'NAV_PADS_OWNER = "\$PID"')
Check 'the copies take the groups one by one from the run''s queue (Take-QueueGroup), say why they ended, and any of them can play SPLIT-SCREEN' ($suiteText -match '\$gi = Take-QueueGroup; if \(\$gi -lt 0\) \{ break \}' -and $suiteText -match 'copy ended: \$script:QueueEnd' -and $suiteText -notmatch 'Worker -eq 2|menu_queue|Workers')
# --- the copies' own mouse and keyboard (--ac4_test_input): no script moves the real pointer or presses a real key ---
Check 'every copy Nav-Launch starts gets its own test input (work\input_<copy>)' ($navText3 -match '(?s)function Nav-Launch\(.*?--ac4_test_input=.*?input_\$script:TestCopy')
Check 'mp2''s two copies get their own test input' ((Get-Content "$root\tools\mp2.ps1" -Raw) -match 'input_mp2a' -and (Get-Content "$root\tools\mp2.ps1" -Raw) -match 'input_mp2b')
$realUse = @(foreach ($f in 'seq', 'mouse_test', 'garage_goto', 'copy_goto', 'tune_goto', 'mp_test', 'menu_suite') { Select-String "$root\tools\$f.ps1" -Pattern '\]::(SetCursorPos|mouse_event|keybd_event)\(' | Where-Object { $_.Line -notmatch '^\s*#' } | ForEach-Object { "$f`:$($_.LineNumber)" } })
Check 'no test script moves the real pointer or presses a real key' ($realUse.Count -eq 0) ($realUse -join ', ')
Check 'the mouse and key steps refuse a copy without test input (never the real pointer or keyboard)' ($navText3 -match "refusing to use the real mouse or keyboard" -and $navText3 -match "(?s)function Nav-Strokes.*?refusing to press real keys")
Check 'every copy opens without taking the focus (SDL_WINDOW_ACTIVATE_WHEN_SHOWN / _RAISED = 0, set by nav.ps1)' ($navText3 -match "\`$env:SDL_WINDOW_ACTIVATE_WHEN_SHOWN = '0'" -and $navText3 -match "\`$env:SDL_WINDOW_ACTIVATE_WHEN_RAISED = '0'")
$rtText2 = Get-Content $rt -Raw
Check 'run_tests starts no test and closes no game or pad itself: that is the test master''s, for all of a test and nothing else' ($rtText2 -match 'Submit-Job' -and $rtText2 -match 'Wait-Jobs' -and $rtText2 -notmatch 'Stop-TestPads|ac4\.exe''')
Check 'the same-save test lets go of mp2''s pads when it ends' ((Get-Content "$root\tools\same_save_test.ps1" -Raw) -match 'Stop-Process -Id \$ids[^\r\n]*\r?\nNav-PadsStop')
$l = @(Run-List @('-OwnPad'))
Check '-OwnPad runs the own-pad test' ($l[0] -match 'own_pad_test\.ps1') ($l -join ' | ')
$l = @(Run-List @('-Lan'))
Check '-Lan runs two copies over the test LAN adapter with a fight' ($l[0] -match 'mp2\.ps1 -Lan -Ready -Fight') ($l -join ' | ')
$l = @(Run-List @('-Server'))
Check '-Server picks the three server tests' ($l.Count -eq 3 -and -not @($l | Where-Object { $_ -notmatch '^server' }).Count) ($l -join ' | ')
$l = @(Run-List @('-BadData'))
Check '-BadData sends its bad data to acmp.duckdns.org' ($l.Count -eq 1 -and $l[0] -match 'test_bad_data\.py acmp\.duckdns\.org$') ($l -join ' | ')
$l = @(Run-List @('-All', '-Only', '^server'))
Check 'and is not part of -All' ($l.Count -eq 7 -and -not @($l | Where-Object { $_ -match 'bad_data' }).Count) ($l -join ' | ')
$l = @(Run-List @('-Hostile'))
Check '-Hostile plays the hostile client against acmp.duckdns.org' ($l.Count -eq 1 -and $l[0] -match '^server-hostile\s.*tests\\https\\hostile\.py acmp\.duckdns\.org$') ($l -join ' | ')
Check 'its total is counted without running it' ((@(& powershell -NoProfile -ExecutionPolicy Bypass -File $rt -Hostile -ShowTotals) -join '') -match '^server-hostile\s+\d+$')
Check 'and it is put in the queue as a last test, alone; so is match-list (it needs all the matches the server lists for one address), and no other' ((Get-Content $rt -Raw) -match '-Last:\(\[bool\]\$t\.Last\)' -and @(Select-String $rt -Pattern 'Last = \$true').Count -eq 2 -and (Get-Content $rt -Raw) -match "Name = 'match-list';[^\r\n]*Last = \`$true" -and (Get-Content $rt -Raw) -match "Name = 'server-hostile';[^\r\n]*Last = \`$true")
$l = @(Run-List @('-Menus'))
Check 'the menu suite runs without the mouse by default' ($l[0] -match 'menu_suite\.ps1\s*$') ($l -join ' | ')
$l = @(Run-List @('-Menus', '-Mouse'))
Check '-Mouse gives the menu suite its mouse tests (-WithMouse)' ($l[0] -match 'menu_suite\.ps1 -WithMouse') ($l -join ' | ')
$l = @(Run-List @('-Menus', '-Keyboard'))
Check '-Keyboard gives the menu suite its keyboard groups (-WithKeyboard)' ($l[0] -match 'menu_suite\.ps1 -WithKeyboard') ($l -join ' | ')
$l = @(Run-List @('-Online'))
Check 'the online test goes through acmp.duckdns.org, not by address, and no ONLINE test skips the connect form a player gets' ($l[0] -match '-Online -Server acmp\.duckdns\.org' -and -not (Select-String "$root\tests\*.ps1", $rt, "$root\tools\same_save_test.ps1" -Pattern '-NoForm\b|NoForm = |online_ask=false' | Where-Object { $_.Path -notmatch 'run_tests_selftest' -and $_.Line -notmatch '^\s*#' })) ($l -join ' | ')
$l = @(Run-List @('-All', '-Only', '^(tunnel|https)$'))
Check '-Only picks by name' ($l.Count -eq 2) ($l -join ' | ')

# --- the match results (tools\ac4_match_check.ps1), with made-up results ---
. "$root\tools\ac4_match_check.ps1"
function MadeUp([string]$o, [int]$ap, [int]$s, [int]$n = 2) { @{ Outcome = $o; Ap = $ap; Kills = 0; Seconds = $s; Pilots = $n } }
Check 'a match with a winner is one' (-not @(Ac4-JudgeResults (MadeUp 'win' 31692 142) (MadeUp 'loss' 0 142)).Count)
Check 'B may be the winner, and the clocks a second apart' (-not @(Ac4-JudgeResults (MadeUp 'loss' 0 35) (MadeUp 'win' 39016 36)).Count)
Check 'a 0:00 draw fails' (@(Ac4-JudgeResults (MadeUp 'draw' 0 0) (MadeUp 'draw' 0 0)).Count -ge 2)
Check 'any draw fails' (@(Ac4-JudgeResults (MadeUp 'draw' 100 90) (MadeUp 'draw' 100 90)).Count -eq 1)
Check 'two winners fail' (@(Ac4-JudgeResults (MadeUp 'win' 100 90) (MadeUp 'win' 100 90)).Count -eq 1)
Check 'a winner with less AP than the loser fails' (@(Ac4-JudgeResults (MadeUp 'win' 10 90) (MadeUp 'loss' 20 90)).Count -eq 1)
Check 'a win in no time fails' (@(Ac4-JudgeResults (MadeUp 'win' 100 0) (MadeUp 'loss' 0 0)).Count -eq 1)
Check 'two different match times fail' (@(Ac4-JudgeResults (MadeUp 'win' 100 90) (MadeUp 'loss' 0 40)).Count -eq 1)
Check 'one copy without a result fails' (@(Ac4-JudgeResults (MadeUp 'win' 100 90) $null).Count -eq 1)
$mlog = "$env:TEMP\ac4_match_selftest.log"
Set-Content $mlog '[x] [ac4] online: match over: slot 0 of 2: win, AP 31692, 1 destroyed, 142 s'; $mr = Ac4-ReadResult $mlog
Set-Content $mlog '[x] [ac4] match over (SYSTEM LINK or split screen: nothing reported): slot 1 of 2: loss, AP 0, 0 destroyed, 90 s'; $mr2 = Ac4-ReadResult $mlog; Remove-Item $mlog
Check 'the game''s result lines are read (ONLINE and SYSTEM LINK)' ($mr -and $mr.Outcome -eq 'win' -and $mr.Ap -eq 31692 -and $mr.Seconds -eq 142 -and $mr.Pilots -eq 2 -and $mr2 -and $mr2.Outcome -eq 'loss' -and $mr2.Seconds -eq 90)
# (the titles of the two screens ONLINE shares with SYSTEM LINK)
$t0 = "[ac4] state: title of page 3 'SYSTEM LINK'", "[ac4] state: title of page 6 'SYSTEM LINK'"; $tOn = "[ac4] state: title of page 3 'PLAYER MATCH'", "[ac4] state: title of page 6 'PLAYER MATCH'"
$p3 = '[ac4] online: scene 83541E90 state: page 3 system-link flag 1'; $p6 = '[ac4] online: scene 83541E90 state: page 6 system-link flag 1'; $h = '[ac4] online: hosting on port 5003'; $gone = '[ac4] online: left'
function Titled([string[]]$lines, [string[]]$online = @()) { Set-Content $mlog $lines; $r = @(Ac4-JudgeTitles $mlog 'A' $online); Remove-Item $mlog; , $r }
Check 'a match by SYSTEM LINK says SYSTEM LINK' (-not (Titled ($t0 + $p3 + $p6)).Count)
Check 'one ONLINE says PLAYER MATCH, and SYSTEM LINK again after it' (-not (Titled ($t0 + $h + $tOn + $p3 + $p6 + $gone + $t0[0] + $t0[1] + $p3) 'PLAYER MATCH').Count)
Check 'ONLINE with the title SYSTEM LINK fails' ((Titled ($t0 + $h + $p3 + $p6) 'PLAYER MATCH').Count -ge 1)
Check 'SYSTEM LINK with a title of ONLINE fails' ((Titled ($t0 + $h + $tOn + $p3 + $gone + $p3) 'PLAYER MATCH').Count -eq 1)
Check 'no title at all, or two at once, fails' ((Titled @($p3)).Count -ge 1 -and (Titled ("[ac4] state: title of page 3 'SYSTEM LINK + PLAYER MATCH'", $p3)).Count -ge 1)
# (the fight, by both copies' AP lines)
$shotA = @{ Mine = 36892, 36000, 35489; Other = 36892, 30000, 8290, 0 }; $shotB = @{ Mine = 36892, 30001, 8290, 0; Other = 36892, 36000, 35489 }
$walkA = @{ Mine = 36892, 0; Other = 36892, 36892 }; $walkB = @{ Mine = 36892, 36892; Other = 36892, 0 }
Check 'a pilot shot down, and the winner hit too, is a fight' (-not @(Ac4-JudgeFight $shotA $shotB).Count)
Check 'a pilot who walks off the battlefield is no fight' (@(Ac4-JudgeFight $walkA $walkB | Where-Object { $_ -match 'not shot down' }).Count -eq 2)
Check 'a winner who was never hit fails' (@(Ac4-JudgeFight @{ Mine = 36892, 36892; Other = $shotA.Other } @{ Mine = $shotB.Mine; Other = 36892, 36892 } | Where-Object { $_ -match 'pilot A was never hit' }).Count -eq 2)
Check 'a copy whose log has no AP fails' (@(Ac4-JudgeFight $shotA @{ Mine = @(); Other = @() }).Count -ge 2)
Check 'both pilots destroyed fails' (@(Ac4-JudgeFight @{ Mine = 36892, 9000, 0; Other = 36892, 8290, 0 } $shotB | Where-Object { $_ -match '2 pilots' }).Count -eq 1)
Set-Content $mlog '[x] [ac4] state: match AP 100 90', '[x] [ac4] state: match AP 80 70', '[x] [ac4] match over (SYSTEM LINK or split screen: nothing reported): slot 1 of 2: loss, AP 0, 0 destroyed, 90 s'; $map = Ac4-ReadAp $mlog; Remove-Item $mlog
$jl = @(1..4 | ForEach-Object { "$env:TEMP\ac4_judge_selftest$_.log" })
function Judged([string[]]$ends) { for ($i = 0; $i -lt 4; $i++) { $o, $ap = $ends[$i] -split ' ', 2; Set-Content $jl[$i] "[x] [ac4] state: match AP $ap", "[x] [ac4] online: match over: slot 0 of 4: $o, AP $(($ap -split ' ')[0]), 0 destroyed, 180 s" }; $r = @(Ac4-JudgeShotDown $jl); Remove-Item $jl; return $r }
Check 'a team match whose losers were all shot down is one' (-not @(Judged @('win 900 0 0 0', 'loss 0 900 0 0', 'win 0 900 0 0', 'loss 0 900 0 0')).Count)
Check 'a team match that ran out the clock with a loser still flying fails, by every copy''s log' (@(Judged @('win 900 0 0 700', 'loss 0 900 0 700', 'win 0 900 0 700', 'loss 700 900 0 0') | Where-Object { $_ -match 'copy 4 with AP 700' }).Count -eq 4)
Check 'the AP lines are read for the own slot' ("$($map.Mine)" -eq '90 70' -and "$($map.Other)" -eq '100 80')
Set-Content $mlog '[x] [ac4] state: match AP 100 90', '[x] [ac4] state: match AP 80 0', '[x] [ac4] state: match AP 40 0', '[x] [ac4] state: match AP 0 0'; $map = Ac4-ReadAp $mlog; Remove-Item $mlog
Check 'the AP lines end when a pilot is down: what still hits the winner afterwards does not count' ("$($map.Mine)" -eq '100 80' -and "$($map.Other)" -eq '90 0')

# (the other AC on the screen, by the game's own lines)
function Seen([string[]]$l) { Set-Content $mlog @($l | ForEach-Object { "[x] [ac4] state: enemy drawn $_" }); @(Ac4-JudgeSeen $mlog 'A'); Remove-Item $mlog }
Check 'an AC drawn whenever it is faced is on the screen' (-not @(Seen (@('24 at 640 350, 210 m, 3') * 6 + @('0 at 640 350, 300 m, 90') * 9)).Count)
Check 'an AC that is faced and not drawn fails' (@(Seen (@('0 at 640 350, 210 m, -3') * 6 + @('24 at 640 350, 210 m, 3') * 2) | Where-Object { $_ -match 'only 2 times' }).Count -eq 1)
Check 'a log that does not say it fails' (@(Seen @('24 at 640 350, 210 m, 3')).Count -eq 1)

# --- a run (of tests that are skipped: nothing is started) ---
$env:RUN_TESTS_SKIP = 'fuzz'   # (the fuzz test opens games: listed as skipped, nothing of it runs)
& powershell -NoProfile -ExecutionPolicy Bypass -File $rt -Fuzz -NoWindow | Out-Null
Remove-Item Env:RUN_TESTS_SKIP
$code = $LASTEXITCODE
$res = @(Get-Content "$root\work\run_tests_selftest\results.txt" -ErrorAction SilentlyContinue)
Check 'a run writes its table; skipped tests are SKIP and say why' ($code -eq 0 -and @($res | Where-Object { $_ -match '^fuzz\s+SKIP\s+.*\S' }).Count -eq 1) "exit $code; $($res -join ' | ')"
Check 'a run leaves its status for the window ("done")' ((Get-Content "$root\work\run_tests_selftest\status.txt" -ErrorAction SilentlyContinue)[1] -eq 'done')

# --- the status window's progress (run_tests_status.ps1 -Once: what it shows, from made-up files) ---
$sd = "$root\work\run_tests_selftest_status"
Remove-Item $sd -Recurse -Force -ErrorAction SilentlyContinue; New-Item -ItemType Directory -Force $sd | Out-Null
@('Tests', 'running menus (2.0 min): x', 'passed 1   failed 1   of 4   elapsed 5:00', '',
  'selftest         PASS     0.5 min', 'tunnel           FAIL     1.0 min  exit code 1', 'menus            running', 'https            waiting') | Set-Content "$sd\status.txt"
# (a pretend suite with 8 cases, and its output so far: both games' ways of writing results)
@('param([switch]$List)', '"[g1]"', '1..5 | % { "    case $_" }', '"[g2]"', '1..3 | % { "    other $_" }') | Set-Content "$sd\suite.ps1"
@('[g1]', '    ok  case 1', '    FAIL  case 2', 'ok    [g2] other 1', 'skip  [g2] other 2') | Set-Content "$sd\menus.txt"
# (how long is left, as the test queue writes it: written half a minute ago, so the window counts on from there)
@{ Time = "$((Get-Date).AddSeconds(-30).ToString('o'))"; Minutes = 5.5; Unknown = @(); Tests = @{ menus = 2.5 } } | ConvertTo-Json | Set-Content "$sd\left.txt"
@('ok    one', 'FAIL  two', '10 checks, 2 failed') | Set-Content "$sd\tunnel.txt"   # (a test's results, read from its output by its rule)
# (the totals, counted before the run: the window shows these and no other)
@("selftest`t1`tstate", "tunnel`t10`tlines", "menus`t8`tsuite", "https`t3`tunittest") | Set-Content "$sd\totals.txt"
$v = @(& powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\run_tests_status.ps1" -StatusFile "$sd\status.txt" -Title 'T' -Suite "$sd\suite.ps1" -Once)
Check 'status: the test running and "test N of M"' ($v[0] -eq 'T: test 3 of 4: menus') $v[0]
Check 'status: the suite''s group' ($v -contains '  group: g2') ($v -join ' | ')
Check 'status: "case n of m" and the case''s name' ($v -contains '  case 4 of 8 : other 2') ($v -join ' | ')
Check 'status: the suite''s ok / FAIL / skip so far' ($v -contains '  cases ok 2   FAIL 1   skip 1') ($v -join ' | ')
Check 'status: passes and failures of the tests so far' ($v -contains 'tests: passed 1   failed 1   skipped 0   of 4') ($v -join ' | ')
Check 'status: time so far and time left, counted on from when the queue worked it out' ([bool]($v -match '^time: 5:00 so far, about (5:00|4:5\d) left$')) ($v -join ' | ')
Check 'status: the bar of the whole run counts checks: 14 of the 22 counted before the run (1 + 10 finished, 3 of 8 running)' ($v -contains 'whole 636') ($v -join ' | ')
Check 'status: the bar of the test running (4 of 8 cases)' ($v -contains 'part 500') ($v -join ' | ')
Check 'status: the test list has its heading row' ($v -contains ('{0,-16} {1,-8} {2,-23} {3,-8}  {4}' -f 'TEST', 'STATUS', 'PASSED / FAILED / TOTAL', 'TIME', 'NOTE')) ($v -join ' | ')
Check 'status: PASSED / FAILED / TOTAL: every TOTAL from totals.txt (counted before the run), PASSED and FAILED by each test''s rule, a waiting test with its total from the start' ((@($v | Where-Object { $_ -match '^menus\s+running\s+2 / 1 / 8\s' }).Count -eq 1) -and (@($v | Where-Object { $_ -match '^tunnel\s+FAIL\s+1 / 1 / 10\s' }).Count -eq 1) -and (@($v | Where-Object { $_ -match '^selftest\s+PASS\s+1 / 0 / 1\s' }).Count -eq 1) -and (@($v | Where-Object { $_ -match '^https\s+waiting\s+0 / 0 / 3\s' }).Count -eq 1)) ($v -join ' | ')
$rtText4 = Get-Content $rt -Raw; $stText4 = Get-Content "$root\tools\run_tests_status.ps1" -Raw; $tb4 = [regex]::Match($rtText4, '(?s)\$tests = @\((.*?)\r?\n\)').Groups[1].Value
Check 'every total is counted before the run and never changed: run_tests writes totals.txt before the window opens, the window takes TOTAL from it alone, and a test whose results differ from its total fails' (($rtText4 -match '(?s)Write-Totals \$dir.*?run_tests_status\.ps1') -and ($stText4 -match 'Read-Totals \$dir') -and ($stText4 -notmatch 'Max\(\$script:caseTotal|Read-Counts|Count-Cases') -and ($rtText4 -match 'if \(\$c\.Done -ne \$script:totals\[\$name\]\.Total\)') -and ([regex]::Matches($tb4, '@\{ Name = ').Count -eq [regex]::Matches($tb4, 'Total = \{').Count) -and ([regex]::Matches($tb4, 'Total = \{').Count -gt 0))
# (the window's rows: the tests together by their row from totals.txt, each row adding up its tests)
$gd = "$sd\rows"; New-Item -ItemType Directory -Force $gd | Out-Null
@("selftest`t159`tlines`tCore", "ownpad`t6`tlines`tCore", "online`t1`tstate`tMultiplayer", "lan`t1`tstate`tMultiplayer") | Set-Content "$gd\totals.txt"
@('ok    a', 'FAIL  b') | Set-Content "$gd\ownpad.txt"
@('Tests', 'running ownpad (0.2 min): x', 'passed 1   failed 0   of 4   elapsed 1:00', '', 'selftest         PASS     0.3 min', 'ownpad           running', 'online           PASS     1.0 min', 'lan              FAIL     1.0 min  B did not reach the lobby') | Set-Content "$gd\status.txt"
$gv = @(& powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\run_tests_status.ps1" -StatusFile "$gd\status.txt" -Title 'T' -Once)
Check 'status: one row per row of totals.txt, adding up its tests (Core: selftest + ownpad running; Multiplayer: online passed + lan failed)' ((@($gv | Where-Object { $_ -match '^Core\s+running\s+1 / 1 / 165\s' }).Count -eq 1) -and (@($gv | Where-Object { $_ -match '^Multiplayer\s+FAIL\s+1 / 1 / 2\s+2 min\s+lan: B did not reach the lobby' }).Count -eq 1) -and (@($gv | Where-Object { $_ -match '^(selftest|ownpad|online|lan)\s' }).Count -eq 0)) ($gv -join ' | ')
Check 'status: no list of the menu suite''s groups (the window stays short, no scroll bar)' (-not ($v -match 'MENU SUITE GROUP')) ($v -join ' | ')
Check 'status: the bar of the whole run is labelled (test N of M, percent, time left)' ([bool]($v -match '^bar: ALL TESTS: test 3 of 4 - 64% - about (5:00|4:5\d) left$')) ($v -join ' | ')
Check 'status: the bar of the test running is labelled (group, case n of m, percent, time left)' ([bool]($v -match "^bar: CURRENT: Menu suite - group 'g2' - case 4 of 8 - 50% - about (2:00|1:5\d) left$")) ($v -join ' | ')
# (a group played twice counts once, its last try: the cases done never outgrow the total)
@('[g1]', '    ok  case 1', '    FAIL  case 2', '[g1]  (second try)', '    ok  case 1', '    ok  case 2', '[g2]', '    FAIL  (could not enter the screen)  state: x', 'ok    [g3] (enter)', 'ok    [g3] other 1', 'FAIL  [g3] other 1 (afterwards) : x', 'FAIL  [g3] (leave) : y', '[g4]', '    KNOWN  case k   (a written-down bug)') | Set-Content "$sd\menus.txt"
$v = @(& powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\run_tests_status.ps1" -StatusFile "$sd\status.txt" -Title 'T' -Suite "$sd\suite.ps1" -Once)
Check 'status: what is no case never counts as one (a second try once, AC4 "could not enter", For Answer enter / leave / afterwards; an afterwards failure fails its case; a KNOWN case is done and failed): case 4 of 8, ok 2, FAIL 4' (($v -contains '  cases ok 2   FAIL 4   skip 0') -and @($v | Where-Object { $_ -match '^  case 4 of 8 : ' }).Count -eq 1) ($v -join ' | ')
@('Tests', 'running tunnel (1.0 min): y', 'passed 0   failed 0   of 1   elapsed 1:00', '', 'tunnel           running') | Set-Content "$sd\status.txt"
@{ Time = "$(Get-Date -Format o)"; Minutes = -1; Unknown = @('tunnel'); Tests = @{ tunnel = -1 } } | ConvertTo-Json | Set-Content "$sd\left.txt"
$v = @(& powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\run_tests_status.ps1" -StatusFile "$sd\status.txt" -Title 'T' -Once)
Check 'status: a test with no earlier time: its bar is its results of its own total (2 of 10), and the time left is said to be not known, never 0:00' (($v -contains 'part 200') -and ($v -contains 'time: 1:00 so far, time left not known yet') -and ($v -match '^bar: ALL TESTS: .* - time left not known yet$') -and ($v -match '^bar: CURRENT: tunnel .* time left not known yet$') -and -not ($v -match '0:00 left')) ($v -join ' | ')
@{ Time = "$(Get-Date -Format o)"; Minutes = 4; Unknown = @('tunnel', 'lan'); Tests = @{ tunnel = -1 } } | ConvertTo-Json | Set-Content "$sd\left.txt"
$v = @(& powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\run_tests_status.ps1" -StatusFile "$sd\status.txt" -Title 'T' -Once)
Check 'status: some tests with no earlier time: "at least", and how many, in the line and on the bar' (($v -match '^time: 1:00 so far, at least (4:00|3:5\d) left \(2 tests not timed yet\)$') -and ($v -match '^bar: ALL TESTS: .* at least (4:00|3:5\d) left \(2 tests not timed yet\)$')) ($v -join ' | ')
Remove-Item "$sd\left.txt"
$v = @(& powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\run_tests_status.ps1" -StatusFile "$sd\status.txt" -Title 'T' -Once)
Check 'status: nothing worked out yet (the run is only starting): not known, no error' ($v -contains 'time: 1:00 so far, time left not known yet') ($v -join ' | ')
@('Tests', 'done', 'passed 1   failed 0   of 1   elapsed 2:00', '', 'tunnel           PASS     2.0 min') | Set-Content "$sd\status.txt"
$v = @(& powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\run_tests_status.ps1" -StatusFile "$sd\status.txt" -Title 'T' -Once)
Check 'status: a finished run fills the bar' (($v -contains 'whole 1000') -and $v[0] -eq 'T: finished, 1 tests') ($v -join ' | ')
Remove-Item $sd -Recurse -Force -ErrorAction SilentlyContinue
$rtText = Get-Content $rt -Raw
Check 'no network lock between the games: both games'' runs can play every test at the same time' ($rtText -notmatch 'NetLock|ac_test_network\.lock')
# --- the menu suite: one game for the whole suite, placed once ---
$ms = Get-Content "$root\tools\menu_suite.ps1" -Raw
$boots = @([regex]::Matches($ms, '\(Boot\)') | ForEach-Object { $_.Index })
# (the places: the start; Recover-Hub: a group that leaves the mission menu, a mission, the game closed; "restart" in a case; a Fresh group;
# SPLIT-SCREEN's second pad taken and given back)
Check 'the menu suite starts its game in nine places only: the start, Restart-Crashed (a crash, which fails the run), Recover-Hub (a group that left the mission menu, a mission, the game closed), a planned restart in a case ("restart"), a group on fresh data (Fresh), and player 2''s pad taken / given back (SPLIT-SCREEN)' ($boots.Count -eq 9 -and $ms -match "(?s)elseif \(\`$s -eq 'restart'\) \{.*?\(Boot\)" -and $ms -match "(?s)function Recover-Hub \{.*?groupLeaves.*?\(Boot\).*?inMission.*?\(Boot\).*?if \(-not \(Nav-Game\)\) \{.*?\(Boot\).*?\n\}" -and $ms -match "(?s)function Pad2-Start \{.*?\(Boot\)\s*\n\}" -and $ms -match "(?s)function Pad2-Stop.*?\(Boot\)\s*\n\}" -and $ms -match "(?s)if \(\(\`$script:sinceBoot -and \(\`$g\.Fresh -or.*?\(Boot\)") "Boot calls: $($boots.Count)"
Check 'a crash of the game fails the run, also when the second try of its group passes' ($ms -match '(?s)\$script:crashes\.Add\(' -and $ms -match '(?s)foreach \(\$x in \$script:crashes\) \{ \$results\.Add\([^\r\n]*Ok = \$false[^\r\n]*\r?\n.*?\$fail = ')
Check 'a failed group is tried again in the same game (Recover-Hub), never by starting it again' ($ms -match '(?s)running the group once more.*?Recover-Hub' -and $ms -notmatch '(?s)running the group once more\)"\s*\r?\n\s*\$retry = \$true\s*\r?\n\s*if \(-not \(Boot\)\)')
Check 'a group that leaves the game lost goes back with B, not a new game' ($ms -match 'going back with B' -and $ms -notmatch 'starting the game over')
$nav = Get-Content "$root\tools\nav.ps1" -Raw
Check 'every copy Nav-Launch starts is placed at once, before its boot (Nav-PlaceOnce in Nav-Launch)' ($nav -match '(?s)function Nav-Launch\(.*?Start-Process @launch -PassThru.*?Nav-PlaceOnce \$game\.Id \}[^\r\n]*\r?\n\}')
$po = @(Select-String "$root\tools\*.ps1" -Pattern '\bNav-PlaceOnce\b' | Where-Object { $_.Line -notmatch '^\s*#|function Nav-PlaceOnce' })
Check 'Nav-PlaceOnce is called once per launch: by Nav-Launch, and by the skip-intro test for the copy it starts itself' ($po.Count -eq 2 -and @($po | Where-Object { $_.Filename -eq 'nav.ps1' }).Count -eq 1 -and @($po | Where-Object { $_.Filename -eq 'skip_intro_test.ps1' }).Count -eq 1) (($po | ForEach-Object { "$($_.Filename):$($_.LineNumber)" }) -join ', ')
Check 'the menu suite no longer moves the window after the boot (no Place-Window)' ($ms -notmatch 'Place-Window')
Check 'Nav-PlaceOnce places without activating or resizing (SetWindowPos flags 0x15)' ($nav -match '(?s)function Nav-PlaceOnce.*?SetWindowPos\([^\r\n]*0x15\)')
$sbs = @(Select-String "$root\tools\mp2.ps1", "$root\tools\skip_intro_test.ps1" -Pattern 'Nav-MultiLayout ' | Where-Object { $_.Line -notmatch '^\s*#' })
Check 'the two-copy tests place their copies once, in the test layout''s row (one Nav-MultiLayout each)' ($sbs.Count -eq 2) (($sbs | ForEach-Object { "$($_.Filename):$($_.LineNumber)" }) -join ', ')
Check 'the test layout: copies edge to edge from the main screen''s top left by their visible frames; one copy in B''s place, ending at 2308' ($nav -match '\$script:RowRight = 2308' -and $nav -match '(?s)function Nav-MultiLayout.*?PrimaryScreen.*?Nav-PlaceVisible' -and $nav -match '(?s)function Nav-PlaceOnce.*?PrimaryScreen.*?\$script:RowRight' -and $nav -match 'DwmGetWindowAttribute\(\$h, 9')
$pl = @(& powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\run_tests_status.ps1" -StatusFile "$root\work\run_tests_selftest\status.txt" -Game ac4 -Once | Where-Object { $_ -match '^place ' })
Add-Type -AssemblyName System.Windows.Forms
$pm = [Windows.Forms.Screen]::PrimaryScreen.WorkingArea
Check 'Armored Core 4''s status window: the top of the main screen, its visible left edge at 2308 (right of the copies)' ($pl.Count -eq 1 -and $pl[0] -eq "place $($pm.X + 2301),$($pm.Y),780,420") ($pl -join ' | ')
Check 'the suite says how many times it started the game, and run_tests shows it' ($ms -match 'game launches in this run' -and (Get-Content $rt -Raw) -match 'game launches in this run: \(\\d\+\)')
$sb = @(Select-String "$root\tools\run_tests_status.ps1" -Pattern 'SetBounds|SetWindowPos|\.Location\s*=' | Where-Object { $_.Line -notmatch '^\s*#|Add_Shown|Add-Type' })   # (the Shown z-order step moves nothing)
Check 'the status window is placed once, before it is shown, and never moved (no placing in its timer)' ($sb.Count -eq 2 -and -not ((Get-Content "$root\tools\run_tests_status.ps1" -Raw) -match '(?s)Add_Tick\(\{[^}]*SetBounds')) (($sb | ForEach-Object { "$($_.LineNumber): $($_.Line.Trim())" }) -join ' | ')

# --- the status window ---
Add-Type @'
using System; using System.Runtime.InteropServices;
public static class RtFg { [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); }
'@
# (every window in front from before it opens until a second after: it must never be this one. Another test's game may come to the front meanwhile)
$fronts = @()
$sw = Start-Process powershell -PassThru -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$root\tools\run_tests_status.ps1`"", '-StatusFile', "`"$root\work\run_tests_selftest\status.txt`""
$h = [IntPtr]::Zero; for ($i = 0; $i -lt 200 -and $h -eq [IntPtr]::Zero; $i++) { Start-Sleep -Milliseconds 50; $fronts += [RtFg]::GetForegroundWindow(); $h = (Get-Process -Id $sw.Id).MainWindowHandle }
for ($i = 0; $i -lt 20; $i++) { Start-Sleep -Milliseconds 50; $fronts += [RtFg]::GetForegroundWindow() }
Check 'the status window opens' ($h -ne [IntPtr]::Zero)
Check 'the status window does not take the focus' ($h -ne [IntPtr]::Zero -and $fronts -notcontains $h)
Check 'the status window can be clicked to the front (no WS_EX_NOACTIVATE)' (-not ((Get-Content "$root\tools\run_tests_status.ps1" -Raw) -match '0x08000000'))
Add-Type -AssemblyName System.Windows.Forms
Check 'the status window is on the main screen, never on another' ([Windows.Forms.Screen]::FromHandle($h).Primary)
Stop-Process -Id $sw.Id -Force -ErrorAction SilentlyContinue

Remove-Item Env:RUN_TESTS_CHANGED -ErrorAction SilentlyContinue

# --- every test copy plays from a folder of its own, never the player's (Nav-TestData, tools\nav.ps1) ---
. "$root\tools\nav.ps1"
$td = Join-Path $env:TEMP "ac4_testdata_selftest_$PID"; Remove-Item $td -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force "$td\player\B13EBABEBABEBABE\465307D6", "$td\player\regulations", "$td\player\logs", "$td\player\cache" | Out-Null
'save' | Set-Content "$td\player\B13EBABEBABEBABE\465307D6\GAMEDAT.DAT"; 'reg' | Set-Content "$td\player\regulations\r.bin"
'settings' | Set-Content "$td\player\ac4.toml"; 'key' | Set-Content "$td\player\online_key.txt"; 'srv' | Set-Content "$td\player\online.txt"; 'db' | Set-Content "$td\player\gamecontrollerdb.txt"
$before = Get-ChildItem "$td\player" -Recurse -File | ForEach-Object { "$($_.FullName) $($_.LastWriteTimeUtc.Ticks) $($_.Length)" }
$copy = Nav-TestData -Copy 'x' -From "$td\player" -Seed "$td\seed" -To "$td\copy"
Check 'a test copy''s folder has the saves, the regulations and the controller list' ((Test-Path "$copy\B13EBABEBABEBABE\465307D6\GAMEDAT.DAT") -and (Test-Path "$copy\regulations\r.bin") -and (Test-Path "$copy\gamecontrollerdb.txt"))
Check 'and never the player''s settings, online identity, server file or logs' (-not (Test-Path "$copy\ac4.toml") -and -not (Test-Path "$copy\online_key.txt") -and -not (Test-Path "$copy\online.txt") -and -not (Test-Path "$copy\logs"))
'changed by a test' | Set-Content "$copy\B13EBABEBABEBABE\465307D6\GAMEDAT.DAT"; New-Item -ItemType Directory -Force "$copy\cache\x" | Out-Null; 'new slot' | Set-Content "$copy\B13EBABEBABEBABE\new.dat"
$copy = Nav-TestData -Copy 'x' -From "$td\player" -Seed "$td\seed" -To "$td\copy"
Check 'each launch starts from the seed again (a test''s save is gone), the copy''s own cache is kept' ((Get-Content "$copy\B13EBABEBABEBABE\465307D6\GAMEDAT.DAT") -eq 'save' -and -not (Test-Path "$copy\B13EBABEBABEBABE\new.dat") -and (Test-Path "$copy\cache\x"))
Check 'the player''s folder is left exactly as it was' ((@(Get-ChildItem "$td\player" -Recurse -File | ForEach-Object { "$($_.FullName) $($_.LastWriteTimeUtc.Ticks) $($_.Length)" }) -join '|') -eq ($before -join '|'))
Remove-Item $td -Recurse -Force -ErrorAction SilentlyContinue
$navText = Get-Content "$root\tools\nav.ps1" -Raw
Check 'Nav-Launch gives every copy its own folder (--user_data_root) unless one is given; a planned restart keeps it' ($navText -match '(?s)function Nav-Launch\(.*?else \{ Nav-TestData \}.*?--user_data_root=\$data' -and $navText -match 'NAV_KEEP_DATA')
$mt = Get-Content "$root\tools\menu_test.ps1" -Raw
Check 'menu_test patches the menus of the copy''s cache, not the player''s' ($mt.Contains('Join-Path $script:TestDir ''cache') -and $navText.Contains('$script:TestDir = "$env:USERPROFILE\ac4_test_$script:TestCopy"') -and -not $mt.Contains('Saved Games\Armored Core 4\cache'))
Check 'a copy named by NAV_COPY is the only one Nav-Game finds and Nav-Stop closes' ($navText -match '(?s)function Nav-Stop \{\s*if \(\$env:NAV_COPY\) \{ Nav-CopyProcs' -and $navText -match '(?s)function Nav-Game \{.*?NAV_COPY.*?Nav-CopyProcs')

# --- Short or Full, and the short suite (tests\menu_scope_selftest.ps1, the same in both games) ---
$ms = @(& powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tests\menu_scope_selftest.ps1")
$ms | Where-Object { $_ -match '^(ok|FAIL|  )' }
$script:checks += @($ms | Where-Object { $_ -match '^(ok|FAIL)' }).Count
$script:fails += @($ms | Where-Object { $_ -match '^FAIL' }).Count


# --- a failed test's logs are kept (tools\keep_logs.ps1, the same in both games; For Answer's log of the 0:00 draw of 2026-12-15 was deleted by the next run) ---
$kd = "$root\work\run_tests_selftest_logs"; Remove-Item $kd -Recurse -Force -ErrorAction SilentlyContinue; New-Item -ItemType Directory -Force "$kd\copy" | Out-Null
$was = $env:RUN_TESTS_LOGS; $env:RUN_TESTS_LOGS = "$kd\logs\duel"
# (a game's log, still open and written to while it gets its second name; then two more starts, each deleting the last one's log)
$fs = New-Object IO.FileStream("$kd\copy\run.log", [IO.FileMode]::Create, [IO.FileAccess]::Write, [IO.FileShare]::ReadWrite); $sw1 = New-Object IO.StreamWriter($fs); $sw1.WriteLine('start 1'); $sw1.Flush()
Keep-Log "$kd\copy\run.log" 'a'; $sw1.WriteLine('player 2 is not reached'); $sw1.Dispose()
foreach ($i in 2, 3) { Remove-Item "$kd\copy\run.log"; Set-Content "$kd\copy\run.log" "start $i"; Keep-Log "$kd\copy\run.log" 'a' }
Remove-Item "$kd\copy\run.log"
$got = @(Get-ChildItem "$kd\logs\duel" | Sort-Object LastWriteTime, Name | ForEach-Object { (Get-Content $_.FullName) -join '/' })
Check 'every start''s log stays when the next start deletes it, with what was written after it was kept' ($got.Count -eq 3 -and $got -contains 'start 1/player 2 is not reached' -and $got -contains 'start 2' -and $got -contains 'start 3') ($got -join ' | ')
Set-Content "$kd\duel.txt" 'MATCH BAD: a draw'; $day = [datetime]'2026-12-24 01:02:03'
$k1 = Close-Logs $kd 'duel' "$kd\logs\duel" "$kd\duel.txt" 'FAIL' 'a draw' $day
Check 'a failed test: a dated folder with its logs, its output and why it failed' ((Split-Path $k1 -Leaf) -eq '2026-12-24_010203_duel' -and @(Get-ChildItem $k1 -Filter *.log).Count -eq 3 -and (Get-Content "$k1\duel.txt") -eq 'MATCH BAD: a draw' -and (Get-Content "$k1\why.txt")[1] -eq 'a draw') "$k1"
Set-Content "$kd\copy\run.log" 'start 4'; Keep-Log "$kd\copy" 'a' -Folder
$k2 = Close-Logs $kd 'duel' "$kd\logs\duel" "$kd\duel.txt" 'FAIL' 'again' $day
Set-Content "$kd\copy\run.log" 'written over'
Check 'failing again never touches the last one''s folder, not even in the same second, and a log written over later stays as it was' ((Get-Content (Get-ChildItem $k2 -Filter *.log).FullName) -eq 'start 4' -and $k2 -ne $k1 -and @(Get-ChildItem $k1 -Filter *.log).Count -eq 3 -and @(Get-ChildItem $k2 -Filter *.log).Count -eq 1) "$k2"
Keep-Log "$kd\copy\run.log" 'a'; $k3 = Close-Logs $kd 'duel' "$kd\logs\duel" "$kd\duel.txt" 'PASS' ''
Check 'a passed test leaves none, and the kept ones stay' (-not $k3 -and -not (Test-Path "$kd\logs\duel") -and @(Get-ChildItem "$kd\failed").Count -eq 2) "$k3"
Remove-Item Env:RUN_TESTS_LOGS; Keep-Log "$kd\copy\run.log" 'a'
Check 'a copy started outside a test keeps nothing' (-not (Test-Path "$kd\logs\duel"))
if ($was) { $env:RUN_TESTS_LOGS = $was }
$rtk = Get-Content $rt -Raw
Check 'the runner gives every test a folder for its logs and closes it at the test''s end, before the test is said to be finished' ($rtk -match '(?s)\$mine\.RUN_TESTS_LOGS = "\$dir\\logs\\\$name".*?Submit-Job.*?Close-Logs \$dir \$name "\$dir\\logs\\\$name" \$log \$rows\[\$name\]\.State.*?Write-Status "finished \$name"')
Remove-Item $kd -Recurse -Force -ErrorAction SilentlyContinue
# (and no start of the game by a test is left out: every script of a test that starts it, or sees it start itself again, keeps its log)
$missing = @(Get-ChildItem "$root\tools\*.ps1", "$root\tests\*.ps1" | Where-Object { $_.Name -notin 'run_tests_selftest.ps1', 'boot_test.ps1', 'download_timing.ps1', 'stall_test.ps1' } | ForEach-Object {   # (those three: run by hand, not by run_tests)
    $l = @(Get-Content $_.FullName | Where-Object { $_ -notmatch '^\s*#' }); $s = @($l -match 'Start-Process (@launch|\$exe|(-FilePath )?"\$(dir[AB]|\(\$dirs\[\$n\]\))\\ac4\.exe"|"\$script:Build\\ac4\.exe")').Count
    if ($s -and ([regex]::Matches(($l -join "`n"), '(?<!function )\bKeep-Log ').Count -lt $s)) { $_.Name } })
Check 'every start of the game by a test keeps its log' ($missing.Count -eq 0 -and (Get-Content "$root\tools\nav.ps1" -Raw) -match '(?s)Start-Process @launch -PassThru.*?Keep-Log') "not in $($missing -join ', ')"
# (For Answer's folder on the same branch, when it has one: the two are changed, and merged, together)
$branch = git -C $root rev-parse --abbrev-ref HEAD; $trees = @(git -C "$root\..\fa_online" worktree list --porcelain 2>$null); $at = [array]::IndexOf($trees, "branch refs/heads/$branch")
$other = "$(if ($at -ge 2) { $trees[$at - 2] -replace '^worktree ' } else { "$root\..\fa_online" })\tools\keep_logs.ps1"
Check 'keep_logs.ps1 is the same in both games' (-not (Test-Path $other) -or ((Get-Content $other -Raw) -replace "`r") -eq ((Get-Content "$root\tools\keep_logs.ps1" -Raw) -replace "`r")) $other

# --- every test runs the game from the same fixed folders, so Windows' firewall asks about them once (tools\test_build.ps1, the same in both games) ---
$fb = "$root\work\run_tests_selftest_builds"; Remove-Item $fb -Recurse -Force -ErrorAction SilentlyContinue
$wasLogs = $env:RUN_TESTS_LOGS; $env:TEST_GAMES_DIR = "$fb\games"; $env:RUN_TESTS_LOGS = "$fb\logs"
foreach ($n in 1..5) { New-Item -ItemType Directory -Force "$fb\branch$n" | Out-Null; Set-Content "$fb\branch$n\ac4.exe" "game of branch $n"; Set-Content "$fb\branch$n\rt.dll" 'the same library'; Set-Content "$fb\branch$n\ac4.pdb" 'symbols' }
# (a test of its own, in a program of its own, that uses a build until it is stopped)
$users = @{}
function Use-Build([int]$n) {
    $p = Start-Process powershell -PassThru -WindowStyle Hidden -RedirectStandardOutput "$fb\use$n.txt" -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', "`". '$root\tools\test_build.ps1'; Test-Build '$fb\branch$n' 5; Start-Sleep 120`""
    $script:users[$n] = $p; $end = (Get-Date).AddSeconds(30); while (-not "$(Get-Content "$fb\use$n.txt" -ErrorAction SilentlyContinue)" -and -not $p.HasExited -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 100 }
    "$(Get-Content "$fb\use$n.txt" -ErrorAction SilentlyContinue)"
}
function End-Use([int]$n) { Stop-Process -Id $script:users[$n].Id -Force; $script:users[$n].WaitForExit() }
function Let-Go { foreach ($h in $global:TestBuildsHeld.Values) { $h.Lock.Dispose() }; $global:TestBuildsHeld = @{} }
function In-Folder([int]$n) { "$(Get-Content "$fb\games\ac4\$n\ac4.exe" -ErrorAction SilentlyContinue)" }
$one = Use-Build 1
Check 'fixed folder: a build goes to the first one, the program and its library' ($one -eq "$fb\games\ac4\1" -and (In-Folder 1) -eq 'game of branch 1' -and ((Get-ChildItem $one | Sort-Object Name | ForEach-Object { $_.Name }) -join ' ') -eq 'ac4.exe in_use.lock rt.dll') $one
$two = Use-Build 2
Check 'fixed folder: another branch''s build at the same time gets the next one, and the first stays as it is' ($two -eq "$fb\games\ac4\2" -and (In-Folder 2) -eq 'game of branch 2' -and (In-Folder 1) -eq 'game of branch 1') $two
End-Use 1; $again = Use-Build 3
Check 'fixed folder: once the test is over, however it ended, a new build is run from the same place' ($again -eq $one -and (In-Folder 1) -eq 'game of branch 3') $again
. "$root\tools\test_build.ps1"
Check 'fixed folder: a test of the same build shares it, and one given a fixed folder keeps it' ((Test-Build "$fb\branch3") -eq $one -and (Test-Build $one) -eq $one)
Let-Go
$null = Use-Build 4; $null = Use-Build 5; $new = "$fb\branch6"; New-Item -ItemType Directory -Force $new | Out-Null; Set-Content "$new\ac4.exe" 'game of branch 6'
$why = try { Test-Build $new 2 6>$null } catch { "$_" }
Check 'fixed folder: with all four in use a fifth build waits, then says so, and never runs another''s' ($why -match '^all four fixed folders .* were in use' -and ((1..4 | ForEach-Object { In-Folder $_ }) -join ',') -eq 'game of branch 3,game of branch 2,game of branch 4,game of branch 5') $why
foreach ($n in 2..5) { End-Use $n }
# (a copy still running from a folder, whose test is gone: a harmless program under the game's name)
$ping = "$fb\ping"; New-Item -ItemType Directory -Force $ping | Out-Null; Copy-Item "$env:SystemRoot\System32\PING.EXE" "$ping\ac4.exe"
$at = Test-Build $ping; Let-Go
$copy = Start-Process "$at\ac4.exe" -PassThru -WindowStyle Hidden -ArgumentList '-n', '60', '127.0.0.1'; Start-Sleep -Milliseconds 500; $up = -not $copy.HasExited
$next = Test-Build $new; Stop-Process -Id $copy.Id -Force -ErrorAction SilentlyContinue; Let-Go
Check 'fixed folder: a copy still running from one keeps it from being written over' ($up -and $at -eq $one -and $next -eq $two) "running: $up, $at, $next"
# (the test queue names a folder for each copy: TEST_FOLDERS)
$both = @((Test-Build $new), (Test-Build $new -Copy 2)); Let-Go
$env:TEST_FOLDERS = '3;4'; $given = @((Test-Build $new), (Test-Build $new -Copy 2), (Test-Build $new)); $locks = $global:TestBuildsHeld.Count
$third = try { Test-Build $new -Copy 3 } catch { "$_" }; Let-Go
Check 'fixed folder: each copy of a match runs from the folder the queue gives it, 3 and 4 for the second match, and holds both' (($given -join ',') -eq "$fb\games\ac4\3,$fb\games\ac4\4,$fb\games\ac4\3" -and $locks -eq 2 -and (In-Folder 3) -eq 'game of branch 6' -and (In-Folder 4) -eq 'game of branch 6') "$($given -join ', '), $locks held"
Check 'fixed folder: a copy more than the queue knows of is refused; without the queue all copies of a test share one' ($third -match 'asks for a folder for copy 3' -and $both[0] -eq $both[1]) "$third; $($both -join ', ')"
$env:TEST_FOLDERS = '1'; $four = Use-Build 4; $env:TEST_FOLDERS = '1;2'; $why = try { Test-Build $new 2 6>$null } catch { "$_" }; End-Use 4; Let-Go; Remove-Item Env:TEST_FOLDERS
Check 'fixed folder: a given folder that another build uses is waited for, never another one taken' ($four -eq "$fb\games\ac4\1" -and $why -match '^the fixed folder 1 of the tests .* was in use' -and (In-Folder 1) -eq 'game of branch 4') "$four; $why"
# (only from the folders the firewall knows: through a link too, and never a real build from another place)
$link = "$fb\link"; New-Item -ItemType Junction -Path $link -Target $root | Out-Null
$where = & powershell -NoProfile -ExecutionPolicy Bypass -Command "Remove-Item Env:TEST_GAMES_DIR; . '$link\tools\test_build.ps1'; Real-Path '$link\tools'; try { Test-Build '$link\tools' } catch { `$_.Exception.Message }; `$env:TEST_GAMES_DIR = '$fb\games'; try { Test-Build '$root\tools' } catch { `$_.Exception.Message }"
cmd /c rmdir "$link"
Check 'fixed folder: a test started through a link to the repository uses the folders beside the real one' ($where[0] -eq "$(Real-Path $root)\tools" -and $where[1] -eq "there is no build of the game in $(Real-Path $root)\tools") ($where -join ' | ')
Check 'fixed folder: a real build is never run from another place: the test stops before the game starts' ($where[2] -match '^TEST_GAMES_DIR names .*the firewall would ask') "$($where[2])"
Remove-Item Env:RUN_TESTS_LOGS
Check 'fixed folder: a copy started outside a test runs from where it was built' ((Test-Build $new) -eq $new)
Remove-Item Env:TEST_GAMES_DIR; if ($wasLogs) { $env:RUN_TESTS_LOGS = $wasLogs }
Remove-Item $fb -Recurse -Force -ErrorAction SilentlyContinue
# (and no test is left out: every script that starts the game, or names a build of it, asks for the fixed folder)
$notFixed = @(Get-ChildItem "$root\tools\*.ps1", "$root\tests\*.ps1" | Where-Object { $_.Name -notin 'test_build.ps1', 'run_tests_selftest.ps1', 'fuzz_build.ps1', 'stack_dump.ps1', 'boot_test.ps1', 'download_timing.ps1', 'stall_test.ps1' } | Where-Object {   # (the builder, a reader of symbols, and three run by hand)
    $l = @(Get-Content $_.FullName | Where-Object { $_ -notmatch '^\s*#' }); (@($l -match 'Start-Process.*(@launch|\$exe\b|\$script:Build|\$dir[AB]|\$dirs)|out\\build\\[^"]*\\ac4\.exe').Count -and -not @($l -match '\bTest-Build ').Count) -or @(for ($i = 0; $i -lt $l.Count; $i++) { if ($l[$i] -match 'Start-Process.*"\$script:Build' -and -not (@($l[[math]::Max(0, $i - 3)..$i]) -match '\bTest-Build ')) { $i } }).Count } | ForEach-Object { $_.Name })
# (and it asks right before the start: the helpers, read in again, name the build's own folder again)
Check 'every test that starts the game runs it from the fixed folder' ($notFixed.Count -eq 0) "not in $($notFixed -join ', ')"
$branchNow = git -C $root rev-parse --abbrev-ref HEAD; $treesNow = @(git -C "$root\..\fa_online" worktree list --porcelain 2>$null); $atNow = [array]::IndexOf($treesNow, "branch refs/heads/$branchNow")
$otherBuild = "$(if ($atNow -ge 2) { $treesNow[$atNow - 2] -replace '^worktree ' } else { "$root\..\fa_online" })\tools\test_build.ps1"
Check 'test_build.ps1 is the same in both games' (-not (Test-Path $otherBuild) -or ((Get-Content $otherBuild -Raw) -replace "`r") -eq ((Get-Content "$root\tools\test_build.ps1" -Raw) -replace "`r")) $otherBuild

# --- two matches at the same time (tools\pair.ps1): what the second has for itself ---
$wasPair = $env:TEST_PAIR; $wasHome = $env:USERPROFILE
$ofPair = { param($n) $env:TEST_PAIR = $n; . "$root\tools\pair.ps1"; @((Pair-Log a), (Pair-Log b), (Pair-Log A -DefaultA), (Pair-Pids), (Pair-Prof a), (Pair-Prof b), (Pair-Ip 1), (Pair-Ip 2), "port $(Pair-Port)", "Team$((Pair-Teams)[0])", "Team$((Pair-Teams)[1])", (Pair-Name 'input_mp2a')) }
$p1 = @(& $ofPair '1'); $p2 = @(& $ofPair '2'); $p0 = @(& $ofPair '')
Check 'two matches at once share no log, saves folder, address, pilot or file of process ids' (@($p1 + $p2 | Sort-Object -Unique).Count -eq 24) (@($p1 + $p2) -join ', ')
Check 'the first has what every match had before, also when started by hand' (($p0 -join ',') -eq ($p1 -join ',') -and $p1[0] -eq "$root\ac4\run.log" -and $p1[1] -eq "$wasHome\ac4_prof_b\b.log" -and $p1[6] -eq '127.0.0.1' -and $p1[7] -eq '127.0.0.2') ($p1 -join ', ')
$hosts = @(Get-ChildItem "$root\tests\ac4_*_test.ps1", "$root\tools\mp2.ps1" | Where-Object { $_.Name -ne 'ac4_team_match_test.ps1' } | Where-Object { $x = Get-Content $_.FullName -Raw; $x -match "Ac4-Form 'host'" -and $x -notmatch 'Pair-Port' } | ForEach-Object Name)
Check 'no match ONLINE hosts on 5003, which a match by SYSTEM LINK beside it cannot do without (but for the team matches, which nothing runs beside)' ($p1[8] -eq 'port 5031' -and $p2[8] -eq 'port 5032' -and -not $hosts.Count) "$($p1[8]), $($p2[8]); $($hosts -join ', ')"
Check 'the second is at 127.0.0.8 and .9: For Answer''s matches have .4 to .7' ($p2[6] -eq '127.0.0.8' -and $p2[7] -eq '127.0.0.9') "$($p2[6]), $($p2[7])"
$ph = "$root\work\selftest_pair"; Remove-Item $ph -Recurse -Force -ErrorAction SilentlyContinue; New-Item -ItemType Directory -Force "$ph\ac4_prof_b\B13EBABEBABEBABE", "$ph\ac4_prof_b\same" | Out-Null
foreach ($n in 'B13EBABEBABEBABE\save.dat', 'ac4.toml', 'online.txt', 'online_key.txt', 'b.log', 'fuzz_inside.txt.1.bin') { Set-Content "$ph\ac4_prof_b\$n" 'first' }
$env:USERPROFILE = $ph; & { $env:TEST_PAIR = '2'; . "$root\tools\pair.ps1"; Pair-MakeProf b; Set-Content "$ph\ac4_prof_b_2\ac4.toml" 'second'; Pair-MakeProf b }; $env:USERPROFILE = $wasHome
$has = @(Get-ChildItem "$ph\ac4_prof_b_2" -Recurse -File | ForEach-Object Name | Sort-Object) -join ' '
Check 'its saves are a copy of the first''s, made once, without the first''s pilot on the server and logs' ($has -eq 'ac4.toml save.dat' -and (Get-Content "$ph\ac4_prof_b_2\ac4.toml") -eq 'second' -and (Get-Content "$ph\ac4_prof_b\ac4.toml") -eq 'first') $has
Remove-Item $ph -Recurse -Force -ErrorAction SilentlyContinue
# (one at a time has a room on the server's list with players still to come in)
$turn = "Local\ac_test_room_selftest_$PID"; $tl = "$root\work\selftest_room.txt"; Remove-Item $tl -ErrorAction SilentlyContinue
$hp = Start-Process powershell -PassThru -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', "`". '$root\tools\pair.ps1'; Room-Turn '$turn'; Set-Content '$tl' 'mine'; Start-Sleep 60`""
$end = (Get-Date).AddSeconds(20); while (-not (Test-Path $tl) -and (Get-Date) -lt $end) { Start-Sleep -Milliseconds 100 }
$while1 = & { . "$root\tools\pair.ps1"; try { Room-Turn $turn 1 6>$null; Room-Done; 'got it' } catch { "$_" } }
Stop-Process -Id $hp.Id -Force; $hp.WaitForExit(); $after1 = & { . "$root\tools\pair.ps1"; try { Room-Turn $turn 5 6>$null; Room-Done; 'got it' } catch { "$_" } }; Remove-Item $tl -ErrorAction SilentlyContinue
Check 'one match at a time makes its room: the other waits, and has the turn once the first gave it back or was stopped' ($while1 -match 'was not in its room after 1 s' -and $after1 -eq 'got it') "$while1; $after1"
# (the list of matches, pretended: B takes A's, whichever row it is on)
function Take-From([string[]]$names, [string]$mine) {
    & { . "$root\tools\pair.ps1"; $script:tr = @{ Row = 0; Names = $names; Took = '' }
        function Room-List { @{ Mine = @{ host_name = $mine } } }
        function Ac4-Overlay { "MATCH LIST, row $($script:tr.Row), button -1, of $($script:tr.Names.Count): '$($script:tr.Names[$script:tr.Row])' '12 ms' '1 / 2'" }
        function Ac4-OverlayTo([string]$Key, [string]$Want, [int]$Max) { for ($i = 0; $i -lt $Max -and (Ac4-Overlay) -notmatch $Want; $i++) { $script:tr.Row = [math]::Max(0, [math]::Min($script:tr.Names.Count - 1, $script:tr.Row + $(if ($Key -eq 'down') { 1 } else { -1 }))) }; if ((Ac4-Overlay) -notmatch $Want) { 'not there' } }
        function Nav-Keys([string]$k) { $script:tr.Took = "$k $($script:tr.Row)" }
        try { Ac4-TakeRoom 'x' 'x' 'x' 1 6>$null; $script:tr.Took } catch { "$_" } }
}
$t1 = Take-From @('PilotA') 'PilotA'; $t2 = Take-From @('PilotC', 'PilotA', 'Pilot') 'PilotA'; $t3 = Take-From @('PilotA', 'PilotC', 'PilotA') 'PilotA'; $t4 = Take-From @('PilotC', 'PilotAB') 'PilotA'
Check 'a copy enters its own test''s match, whichever row of the list it is on, the newest of its name, and never another one' ($t1 -eq 'space 0' -and $t2 -eq 'space 1' -and $t3 -eq 'space 2' -and $t4 -match 'is not on the list: PilotAB, PilotC') "$t1; $t2; $t3; $t4"
if ($wasPair) { $env:TEST_PAIR = $wasPair } else { Remove-Item Env:TEST_PAIR -ErrorAction SilentlyContinue }
$named = @(Select-String "$root\tests\*.ps1", "$root\tools\mp2.ps1", "$root\tools\same_save_test.ps1" -Pattern 'ac4\\run\.log|ac4_prof_[ab]\\[ab]\.log|mp2_pids\.txt|ac4_net_ip=127\.0\.0\.\$n' | Where-Object { $_.Line -notmatch '^\s*#' -and $_.Filename -notin 'run_tests_selftest.ps1', 'test_folders_test.ps1', 'ac4_team_match_test.ps1' } | ForEach-Object { "$($_.Filename):$($_.LineNumber)" })
Check 'no match test names a log, a file of process ids or an address itself: they come from pair.ps1 (but for the tests nothing runs beside)' (-not $named.Count) ($named -join ', ')
$rtKeys = Get-Content $rt -Raw; $keyOf = @{}; foreach ($m in [regex]::Matches($rtKeys, "@\{ Name = '([\w-]+)'; Key = '([\w-]+)'")) { $keyOf[$m.Groups[1].Value] = $m.Groups[2].Value }
$wantKeys = @{ 'ac4-lan' = 'lan regulation-lan samesave-lan slots-lan slots-lan-3'; 'ac4-ranked' = 'ranked ranked-address ranked-points'; 'ac4-heero' = 'draw samesave-online' }
$badKeys = @(foreach ($w in $wantKeys.Keys) { $got = @($keyOf.Keys | Where-Object { $keyOf[$_] -eq $w } | Sort-Object) -join ' '; if ($got -ne $wantKeys[$w]) { "${w}: $got" } })
Check 'two matches that need the same thing are kept apart: the test LAN, the ranked queue, the Heero pilots' (-not $badKeys.Count -and $rtKeys.Contains('@(''~ac4-match'', "ac4-test-$name"')) ($badKeys -join ', ')

# --- muting: the helper of a test with two copies takes both and stays while they run (2026-12-14 to 20 it quit at once: two copies were never muted) ---
$muteFor = @(1..2 | ForEach-Object { Start-Process powershell -PassThru -WindowStyle Hidden -ArgumentList '-NoProfile', '-Command', 'Start-Sleep 60' })
& { . "$root\tools\nav.ps1"; Nav-Mute @($muteFor | ForEach-Object { $_.Id }) }
$muteRx = "mute\.ps1.*-Ids $($muteFor[0].Id),$($muteFor[1].Id)\b"
function Mute-Helper { @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -match $muteRx }).Count }
Start-Sleep -Seconds 4
$muteUp = Mute-Helper
$muteFor | Stop-Process -Force -ErrorAction SilentlyContinue
$muteEnd = (Get-Date).AddSeconds(10); while ((Mute-Helper) -and (Get-Date) -lt $muteEnd) { Start-Sleep -Milliseconds 300 }
Check 'the mute helper takes two copies and stays while they run' ($muteUp -eq 1) "$muteUp helpers running after 4 s"
Check 'and it ends once both are gone' ((Mute-Helper) -eq 0) 'it still runs'

# --- a leftover slots.txt is no controller (Nav-PadsAlive): pads ended by force leave it, and another test's pads get their number ---
$sp = Start-Process powershell -PassThru -Wait -WindowStyle Hidden -RedirectStandardOutput "$root\work\stale_pads.txt" -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', "`"`$env:NAV_PADS_DIR = '$root\work\pads_selftest_stale'; `$env:NAV_PAD = ''; `$env:NAV_PADS_OWNER = ''; New-Item -ItemType Directory -Force `$env:NAV_PADS_DIR | Out-Null; Set-Content `$env:NAV_PADS_DIR\slots.txt 98; . '$root\tools\nav.ps1'; `$script:Game = 'no_such_game'; `$was = Nav-PadsAlive; Nav-PadConnect; `$now = Nav-PadsAlive; `$n = Get-Content `$env:NAV_PADS_DIR\slots.txt; Nav-PadsStop; 'before ' + `$was + ', after ' + `$now + ', number ' + `$n`""
$said = "$(Get-Content "$root\work\stale_pads.txt" -ErrorAction SilentlyContinue)"; Remove-Item "$root\work\stale_pads.txt", "$root\work\pads_selftest_stale" -Recurse -Force -ErrorAction SilentlyContinue
Check 'a number left over from pads that are gone is not used: new pads are made' ($said -match 'before False, after True, number (?!98)[1-9]\d$') $said

# --- two copies never start in the same moment (Start-Turn, tools\test_build.ps1): four programs ask at once ---
$tf = "$root\work\selftest_turn"; Remove-Item $tf -Recurse -Force -ErrorAction SilentlyContinue; New-Item -ItemType Directory -Force $tf | Out-Null
$ps = @(1..4 | ForEach-Object { Start-Process powershell -PassThru -WindowStyle Hidden -RedirectStandardOutput "$tf\$_.txt" -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', "`". '$root\tools\test_build.ps1'; Start-Turn 500 '$tf\last'; [DateTime]::UtcNow.Ticks`"" })
foreach ($x in $ps) { [void]$x.WaitForExit(30000) }
$at = @(1..4 | ForEach-Object { [long]"$(Get-Content "$tf\$_.txt" -ErrorAction SilentlyContinue)" } | Sort-Object); Remove-Item $tf -Recurse -Force -ErrorAction SilentlyContinue
$gaps = @(1..3 | ForEach-Object { [int](($at[$_] - $at[$_ - 1]) / 10000) })
Check 'two copies never start in the same moment: four that ask at once get their turns half a second apart' ($at[0] -gt 0 -and -not @($gaps | Where-Object { $_ -lt 400 }).Count) "apart: $($gaps -join ', ') ms"
$noTurn = @(Get-ChildItem "$root\tools\*.ps1", "$root\tests\*.ps1" | Where-Object { $_.Name -notmatch 'selftest' } | ForEach-Object {
    $l = @(Get-Content $_.FullName | Where-Object { $_ -notmatch '^\s*#' }); for ($i = 1; $i -lt $l.Count; $i++) { if ($l[$i] -match 'Start-Process (@launch|(-FilePath )?(\$exe\b|"\$(script:Build|dir[AB]|\(\$dirs\[\$n\]\))\\ac(4|fa)\.exe"))' -and $l[$i - 1] -notmatch '^\s*Start-Turn\b') { "$($_.Name): $($l[$i].Trim().Substring(0, 40))" } } })
Check 'and every start of the game by a test waits for its turn' (-not $noTurn.Count) ($noTurn -join ', ')

""
"$checks checks, $fails failed"
if ($checks -ne $Declared) { "this run made $checks checks, but the script declares $Declared (`$Declared at its top): set it right"; exit ($fails + 1000) }
exit $fails
