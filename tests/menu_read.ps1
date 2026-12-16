# The reading pass (tools\run_tests.ps1 -Menus -MenuRead): it checks nothing, it measures. On each screen the pad reaches from the
# mission menu, the D-pad goes down until the highlight comes back round (or stops), then up the same way; on the assembly
# screen LB goes to the first page and RB to the last. Each "sweep" presses only until the game's state stops changing and says
# what it read ("read: s x12, focus: 2328 2329 ... (goes round)"); the row and page cases of tests\menu_cases.ps1 are written
# from that. Pad only; nothing is pressed with A.
$screens = [ordered]@{
    'ACSIS menu' = 'press 1119,424 3500'
    'ACSIS PAINT' = 'press 1119,424 3500; press 181,272 3500'
    'SYSTEM menu' = 'press 1118,605 3500'
    'SYSTEM: CONTROL OPTIONS' = 'press 1118,605 3500; press 210,324 2500'
    'SYSTEM: GAME OPTIONS' = 'press 1118,605 3500; press 210,378 2500'
    'SYSTEM: VIDEO OPTIONS' = 'press 1118,605 3500; press 210,432 2500'
    'SYSTEM: REGULATIONS' = 'press 1118,605 3500; press 210,487 2500'
    'SYSTEM: SAVE GAME' = 'press 1118,605 3500; press 210,162 2500'
    'SYSTEM: LOAD GAME' = 'press 1118,605 3500; press 210,216 2500'
    'SYSTEM: DELETE GAME' = 'press 1118,605 3500; press 210,270 2500'
}
foreach ($k in $screens.Keys) {
    @{ Name = "read: $k"; Enter = $screens[$k]; LeaveTo = 'BC2'
       Cases = @(@{ Name = 'read rows down'; Steps = 'wait 1000; sweep:s,30,focus' }, @{ Name = 'read rows up'; Steps = 'sweep:w,30,focus' }) }
}
@{ Name = 'read: ACSIS assembly pages'; Enter = 'press 1119,424 3500; press 180,234 3500'; EnterState = @{ garage_page = 0 }; LeaveTo = 'BC2'
   Cases = @(@{ Name = 'read pages LB'; Steps = 'wait 1000; sweep:q,12,garage_page' }
             @{ Name = 'read pages RB'; Steps = 'sweep:e,12,garage_page' }
             @{ Name = 'read pages LB back'; Steps = 'sweep:q,12,garage_page' }) }
# The settings rows' values: on each settings screen, each row in turn (down from the row it opens on), right until the value
# stops or comes back round, then left the same way. The game logs a value row's change as "[ac4] state: value <row> <text>"
# (its label; MOUSE SPEED: its step). Rows in the D-pad's order down from the one each screen opens on (the reading pass of
# 2026-12-16); a row marked '-' is passed over: OK, and KEY CONFIGURATION (right opens KEYBOARD KEYS). The bars (VIBRATION, GAME
# OPTIONS) say their value in percent. VIDEO OPTIONS is the port's own page.
$settings = [ordered]@{
    'SYSTEM: CONTROL OPTIONS' = @('press 1118,605 3500; press 210,324 2500', @('-232F OK', '2333 KEY TYPE', '-2337 KEY CONFIGURATION', '2338 VIBRATION', '2334 AUTO-SIGHTING', '2335 AUTO-BOOST', '2336 WEAPON AUTO-SWITCH', '2430 INPUT DEVICE', '2431 MOUSE SPEED'))
    'SYSTEM: REGULATIONS' = @('press 1118,605 3500; press 210,487 2500', @('232D REGULATIONS'))
    'SYSTEM: GAME OPTIONS' = @('press 1118,605 3500; press 210,378 2500', @('-232F OK', '2332 BRIGHTNESS', '233D MUSIC', '233E SOUND EFFECTS', '233F VOICE'))
}
foreach ($k in $settings.Keys) {
    $rows = $settings[$k][1]; $cases = @()
    for ($i = 0; $i -lt $rows.Count; $i++) {
        $move = if ($i -eq 0) { 'wait 1000' } else { 'pad:s,wait:0.7' }
        $id = ($rows[$i] -split ' ')[0]
        $rx = if ($id -eq '232D') { 'Ver' } else { '' }   # (REGULATIONS changes its description too: its value is the version label)
        if ($rows[$i] -like '-*') { $cases += @{ Name = "$($rows[$i].Substring(1)): passed over"; Steps = $move } }
        else { $cases += @{ Name = "$($rows[$i]): right, then left"; Steps = "$move; sweeplog:d,160,state: value $id $($rx); sweeplog:a,160,state: value $id $($rx)" } }
    }
    @{ Name = "read values: $k"; Enter = $settings[$k][0]; LeaveTo = 'BC2'; Cases = $cases }
}

# The ways through that the player's-path cases are written from (it checks nothing; the log says what came up): the assembly
# screen's HEAD row opened with A, the second part taken, and B (the apply question answered YES); a mission started from the
# mission menu and paused. The mission group is last: it leaves the game in the mission.
@{ Name = 'read path: a part changed and applied'; Enter = 'press 1119,424 3500; press 180,234 3500'; EnterState = @{ garage_page = 0 }; LeaveTo = 'BC2'
   Cases = @(@{ Name = 'right on HEAD'; Steps = 'wait 1500; pad:d,wait:2' }
             @{ Name = 'right on HEAD again'; Steps = 'pad:d,wait:2' }
             @{ Name = 'left on HEAD'; Steps = 'pad:a,wait:2' }
             @{ Name = 'B asks to apply'; Steps = 'pad:backspace,wait:2.5' }) }
@{ Name = 'read path: a mission started'
   Cases = @(@{ Name = 'left to the mission list (from ACSIS)'; Steps = 'wait 1500; pad:a,wait:1.5' }
             @{ Name = 'A on the mission list'; Steps = 'pad:space,wait:2.5' }
             @{ Name = 'A again'; Steps = 'pad:space,wait:3' }
             @{ Name = 'A again (a briefing or a sortie screen)'; Steps = 'pad:space,wait:4' }
             @{ Name = 'A once more'; Steps = 'pad:space,wait:4' }
             @{ Name = 'until the mission is on'; Steps = 'waitlog:picture: gameplay,90' }
             @{ Name = 'START pauses'; Steps = 'wait 4000; pad:enter,wait:3' }) }
