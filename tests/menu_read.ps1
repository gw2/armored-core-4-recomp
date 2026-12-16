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
