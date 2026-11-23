# The cases of tools\menu_suite.ps1. This file returns a list of groups; a group enters a screen from the mission menu, runs its
# cases one after the other, and leaves again.
#
#   Name        the group's name
#   Enter       steps to reach the screen from the mission menu (see below)
#   EnterState  state fields that must hold once there, e.g. @{ garage_page = 2 }
#   Leave       steps back to the mission menu
#   Cases       a list of cases:
#     Name       what is tried
#     Steps      "go x,y [settle]; hover x,y; right x,y; wheel n; wait ms; pad:<keys>" separated by ';'. The mouse steps are the
#                seq.ps1 steps (positions in 1280x720 menu space); "pad:" gives Nav-Keys keys (w/s/a/d = D-pad, space = A,
#                backspace = B, q / e = LB / RB, k = Y, l = X, "wait:<s>")
#     Log        text that must appear in the game's log after the steps     LogRx: the same as regular expressions
#     NoLog      text that must NOT appear
#     State      fields of the state line that must hold afterwards, e.g. @{ garage_page = 2; garage_focus = '3F4' }
#     Settle     ms to wait after the steps (default 300)
#     AllowMiss  $true if a click that "hit nothing" is part of the case
#     Shot       a screenshot name (work\suite_<name>.png) to look at afterwards
# Every click that hits nothing, and any crash text, fails a case by itself.

$acsis = 'go 1119,424 3500; go 180,234 3500'          # mission menu -> ACSIS -> ASSEMBLY
# (B on the assembly screen asks "Apply changes to schematic?": NO is at 638,382)
$leaveGarage = 'pad:backspace,wait:1.5; go 638,382 2500; pad:backspace,wait:2'

# B on the assembly screen asks "Apply changes to schematic?" (it takes input a moment after the screen opens): NO is at 638,382
$apply = 'wait 1500; pad:backspace,wait:1.5; go 638,382 2500'

# A page dot of the assembly screen (page 0 to 5) is at 372 + 63 * page, 129.
function Dot($n) { 'go {0},129 1200' -f (372 + 63 * $n) }

@(
    @{
        Name = 'Mission menu'
        Cases = @(
            @{ Name = 'every button takes the focus on hover'; HoverAll = $true; Buttons = @('BC3', 'BC2', 'BC4') }
            @{ Name = 'hover over a mission tile'; Steps = 'hover 540,290 400'; Log = 'mission tile' }
        )
    }
    @{
        Name = 'ACSIS menu'
        Enter = 'go 1119,424 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'lists WEAPON ASSEMBLY PAINT SIMULATOR TEST TUTORIAL SCHEMATICS'; Steps = 'wait 100'; Buttons = @('FA1', 'FA0', 'FA2', 'FA3', 'FA4', 'FA5', 'FA6') }
            @{ Name = 'every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'WEAPON opens the assembly screen on the WEAPON page'; Steps = 'go 181,166 3500'; State = @{ garage_page = 2 } }
            @{ Name = 'B on the assembly screen asks to apply; NO comes back to the ACSIS menu'; Steps = $apply; Buttons = @('FA0', 'FA6') }
            @{ Name = 'ASSEMBLY opens the assembly screen on the BASE page'; Steps = 'go 181,234 3500'; State = @{ garage_page = 0 } }
            @{ Name = 'and NO comes back again'; Steps = $apply; Buttons = @('FA0', 'FA6') }
            @{ Name = 'SCHEMATICS opens the schematics list, B returns'; Steps = 'go 181,484 3000'; ButtonsNot = @('FA0'); Show = $true; BackTo = 'FA0' }
        )
    }
    @{
        Name = 'ACSIS assembly'
        Enter = 'go 1119,424 3500; go 180,234 3500'
        EnterState = @{ garage_page = 0 }
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'BASE: every row takes the focus on hover'; HoverAll = $true }
            @{ Name = 'BASE: hover HEAD focuses 3E8'; Steps = 'hover 150,176 500'; State = @{ garage_focus = '3E8' } }
            @{ Name = 'BASE: picker arrow right'; Steps = 'go 694,538 900'; Log = 'part picker arrow right' }
            @{ Name = 'BASE: picker arrow left'; Steps = 'go 400,538 900'; Log = 'part picker arrow left' }
            @{ Name = 'page dot BOOSTER'; Steps = (Dot 1); State = @{ garage_page = 1 } }
            @{ Name = 'BOOSTER: every row takes the focus on hover'; HoverAll = $true }
            @{ Name = 'BOOSTER: picker arrow right'; Steps = 'hover 150,176 400; go 694,538 900'; Log = 'part picker arrow right' }
            @{ Name = 'BOOSTER: picker arrow left'; Steps = 'go 400,538 900'; Log = 'part picker arrow left' }
            @{ Name = 'page dot WEAPON'; Steps = (Dot 2); State = @{ garage_page = 2 } }
            @{ Name = 'WEAPON: every row takes the focus on hover'; HoverAll = $true }
            @{ Name = 'WEAPON: hover R BACK focuses 3F4'; Steps = 'hover 150,278 500'; State = @{ garage_focus = '3F4' } }
            @{ Name = 'WEAPON: picker arrow right'; Steps = 'go 694,538 900'; Log = 'part picker arrow right' }
            @{ Name = 'WEAPON: picker arrow left'; Steps = 'go 400,538 900'; Log = 'part picker arrow left' }
            @{ Name = 'WEAPON: click on the picture presses the slot'; Steps = 'go 555,538 900; go 638,382 700'; Log = 'part picker picture -> pressed slot button 3F4' }
            @{ Name = 'page dot STABILIZER'; Steps = (Dot 3); State = @{ garage_page = 3 }; Buttons = @('410', '411') }
            @{ Name = 'STABILIZER: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'page dot TUNE'; Steps = (Dot 4); State = @{ garage_page = 4 }; Buttons = @('438', '439') }
            @{ Name = 'TUNE: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'page dot FINISH'; Steps = (Dot 5); State = @{ garage_page = 5 }; Buttons = @('41B', '41C') }
            @{ Name = 'FINISH: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'page dot BASE'; Steps = (Dot 0); State = @{ garage_page = 0 } }
            @{ Name = 'page arrow right'; Steps = 'go 295,128 1200'; State = @{ garage_page = 1 } }
            @{ Name = 'page arrow left'; Steps = 'go 122,128 1200'; State = @{ garage_page = 0 } }
            @{ Name = 'RB turns to the next page'; Steps = 'pad:e,wait:1.2'; State = @{ garage_page = 1 } }
            @{ Name = 'LB turns back'; Steps = 'pad:q,wait:1.2'; State = @{ garage_page = 0 } }
        )
    }
    @{
        Name = 'SCHEMATICS list'
        Enter = 'go 1119,262 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'hover a row'; Steps = 'hover 600,300 500'; Log = 'list row' }
            @{ Name = 'hover another row'; Steps = 'hover 600,360 500'; Log = 'list row' }
            @{ Name = 'wheel down scrolls'; Steps = 'wheel -3 600'; Show = $true }
            @{ Name = 'wheel up scrolls back'; Steps = 'wheel 3 600' }
            @{ Name = 'category arrow right'; Steps = 'go 810,141 1200'; Show = $true }
            @{ Name = 'category arrow left'; Steps = 'go 442,141 1200'; Show = $true }
        )
    }
    @{
        Name = 'SYSTEM menu'
        Enter = 'go 1118,605 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'lists the nine items'; Steps = 'wait 100'; Buttons = @('2328', '2329', '232A', '232B', '232C', '2401', '232D', '232E', '2400') }
            @{ Name = 'every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'SAVE GAME opens, B returns'; Steps = 'go 210,162 2500'; ButtonsNot = @('2328'); BackTo = '2328' }
            @{ Name = 'LOAD GAME opens, B returns'; Steps = 'go 210,216 2500'; ButtonsNot = @('2328'); BackTo = '2328' }
            @{ Name = 'DELETE GAME opens, B returns'; Steps = 'go 210,270 2500'; ButtonsNot = @('2328'); BackTo = '2328' }
            @{ Name = 'CONTROL OPTIONS opens, B returns'; Steps = 'go 210,324 2500'; ButtonsNot = @('2328'); BackTo = '2328' }
            @{ Name = 'GAME OPTIONS opens, B returns'; Steps = 'go 210,378 2500'; ButtonsNot = @('2328'); BackTo = '2328' }
            @{ Name = 'VIDEO OPTIONS opens, B returns'; Steps = 'go 210,432 2500'; ButtonsNot = @('2328'); BackTo = '2328' }
            @{ Name = 'REGULATIONS opens, B returns'; Steps = 'go 210,487 2500'; ButtonsNot = @('2328'); BackTo = '2328' }
            @{ Name = 'CONTROL OPTIONS: every button takes the focus on hover'; Open = 'go 210,324 2500'; HoverAll = $true; BackTo = '2328' }
            @{ Name = 'GAME OPTIONS: every button takes the focus on hover'; Open = 'go 210,378 2500'; HoverAll = $true; BackTo = '2328' }
            @{ Name = 'VIDEO OPTIONS: every button takes the focus on hover'; Open = 'go 210,432 2500'; HoverAll = $true; BackTo = '2328' }
            @{ Name = 'REGULATIONS: every button takes the focus on hover'; Open = 'go 210,487 2500'; HoverAll = $true; BackTo = '2328' }
            @{ Name = 'QUIT TO TITLE asks first, B cancels'; Steps = 'go 210,540 1500'; BackTo = '2328' }
            @{ Name = 'QUIT TO DESKTOP asks first, B cancels'; Steps = 'go 210,593 1500'; BackTo = '2328' }
        )
    }
    @{
        Name = 'ACSIS PAINT'
        Enter = 'go 1119,424 3500; go 181,272 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'lists COLOR DECAL EMBLEM EDIT IMAGE FINISH'; Steps = 'wait 100'; Buttons = @('1F40', '1F41', '1F42', '1F43', '1F44') }
            @{ Name = 'every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'COLOR: every button takes the focus on hover'; Open = 'go 200,166 2500'; HoverAll = $true; BackTo = '1F40' }
            @{ Name = 'DECAL: every button takes the focus on hover'; Open = 'go 200,240 2500'; HoverAll = $true; BackTo = '1F40' }
            @{ Name = 'COLOR opens, B returns'; Steps = 'go 200,166 2500'; ButtonsNot = @('1F40'); Shot = 'paint_color'; BackTo = '1F40' }
            @{ Name = 'DECAL opens, B returns'; Steps = 'go 200,240 2500'; ButtonsNot = @('1F40'); Shot = 'paint_decal'; BackTo = '1F40' }
            @{ Name = 'EMBLEM opens, B returns'; Steps = 'go 200,314 2500'; ButtonsNot = @('1F40'); Shot = 'paint_emblem'; BackTo = '1F40' }
            @{ Name = 'EDIT IMAGE opens, B returns'; Steps = 'go 200,388 2500'; ButtonsNot = @('1F40'); Shot = 'paint_edit'; BackTo = '1F40' }
            @{ Name = 'FINISH asks to apply the changes; NO leaves PAINT for the ACSIS menu'; Steps = 'go 200,462 2500'; Buttons = @('6', '7', '2'); Shot = 'paint_finish'; BackTo = 'FA0' }
        )
    }
    @{
        Name = 'ACSIS PAINT: EMBLEM and EDIT IMAGE'
        Enter = 'go 1119,424 3500; go 181,272 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'EMBLEM lists SELECT and REMOVE'; Steps = 'go 200,314 2500'; Show = $true; Shot = 'emb_open' }
            @{ Name = 'EMBLEM: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'SELECT opens the emblem grid'; Steps = 'go 198,210 2500'; Show = $true; Shot = 'emb_select' }
            @{ Name = 'the grid: hover the left half of tile 2 selects tile 2'; Steps = 'hover 285,208 700'; Log = 'image grid tile 1 selected'; Shot = 'emb_h2' }
            @{ Name = 'the grid: hover the middle of tile 9 (row 2, column 3) selects it'; Steps = 'hover 387,281 700'; Log = 'image grid tile 8 selected'; Shot = 'emb_h9' }
            @{ Name = 'the grid: hover the right half of tile 6 selects tile 6'; Steps = 'hover 650,208 700'; Log = 'image grid tile 5 selected'; Shot = 'emb_h6' }
            @{ Name = 'the grid: hover the top edge of tile 13 selects it'; Steps = 'hover 230,324 700'; Log = 'image grid tile 12 selected'; Shot = 'emb_h13' }
            @{ Name = 'the grid: hover the gap between two tiles changes nothing'; Steps = 'hover 267,208 700'; NoLog = 'image grid tile' }
            @{ Name = 'the grid: a wheel step scrolls a row'; Steps = 'wheel -3 800'; Shot = 'emb_wheel' }
            @{ Name = 'the grid: a click on a tile picks it and closes the grid'; Steps = 'hover 467,208 600; go 467,208 2500'; Buttons = @('32C8', '32C9'); Shot = 'emb_picked' }
            @{ Name = 'REMOVE asks to remove the emblem'; Steps = 'go 198,288 2000'; Shot = 'emb_remove'; Buttons = @('6', '7') }
            @{ Name = 'NO keeps it'; Steps = 'go 731,382 1800'; Buttons = @('32C8', '32C9') }
            @{ Name = 'REMOVE, then YES removes it'; Steps = 'go 198,288 2000; go 546,382 2000'; Shot = 'emb_removed'; Buttons = @('32C8', '32C9') }
            @{ Name = 'SELECT, then B leaves the grid'; Steps = 'go 198,210 2500; pad:backspace,wait:1.5'; Buttons = @('32C8', '32C9') }
            @{ Name = 'B leaves EMBLEM for the PAINT menu'; Steps = 'pad:backspace,wait:1.5'; Buttons = @('1F40', '1F44') }
            @{ Name = 'EDIT IMAGE opens the image grid'; Steps = 'go 200,388 2500'; Shot = 'edit_open'; Show = $true }
            @{ Name = 'EDIT IMAGE: hover NEW IMAGE'; Steps = 'hover 227,208 700'; Shot = 'edit_hover' }
            @{ Name = 'EDIT IMAGE: wheel'; Steps = 'wheel -3 800'; Shot = 'edit_wheel' }
            @{ Name = 'EDIT IMAGE: a click on NEW IMAGE opens the EDIT / COPY / DELETE popup'; Steps = 'go 227,208 2500'; Shot = 'edit_new'; Buttons = @('2EEA', '2EEB', '2EEC') }
            @{ Name = 'the popup: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'COPY on a new image'; Steps = 'go 430,384 2000'; Shot = 'edit_copy'; Show = $true }
            @{ Name = 'DELETE on a new image'; Steps = 'go 430,454 2000'; Shot = 'edit_delete'; Show = $true }
            @{ Name = 'EDIT opens the image editor'; Steps = 'go 430,314 3500'; Shot = 'edit_editor'; Show = $true }
            # (the editor's LAYERS list does not follow the pointer: hover and click on a layer do nothing, the wheel works; see ROADMAP)
            @{ Name = 'editor: the wheel moves through the layers'; Steps = 'wheel 3 1000'; Shot = 'edit_lw' }
            @{ Name = 'editor: B asks or leaves'; Steps = 'pad:backspace,wait:2'; Shot = 'edit_b'; Show = $true }
        )
    }
    @{
        Name = 'ACSIS menu: TUTORIAL'
        Enter = 'go 1119,424 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'TUTORIAL asks "Open tutorial?"'; Steps = 'go 181,431 2500'; Shot = 'tutorial_open'; Buttons = @('1', '2') }
            @{ Name = 'CANCEL comes back to the ACSIS menu'; Steps = 'go 731,382 2000'; Buttons = @('FA0', 'FA6') }
            @{ Name = 'TUTORIAL, OK starts tutorial 01; START pauses (CONTINUE, SELECT TUTORIAL, QUIT TUTORIAL)'; Steps = 'go 181,431 2500; go 546,382 500; waitlog:picture: gameplay,40; startuntil:2713'; Shot = 'tutorial_pause'; Buttons = @('2713', '2714', '2710') }
            @{ Name = 'pause menu: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'CONTINUE resumes the tutorial'; Steps = 'go 636,285 2000'; Log = 'click on 2713'; Shot = 'tutorial_resumed'; TopOpen = $false }
            @{ Name = 'START pauses again; SELECT TUTORIAL lists the nine tutorials'; Steps = 'startuntil:2713; go 636,371 2500'; Shot = 'tutorial_select'; Buttons = @('271B', '2723'); TopOpen = $true }
            @{ Name = 'the tutorial list: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'B goes back to the pause menu'; Steps = 'pad:backspace,wait:2'; Buttons = @('2713', '2714', '2710'); TopOpen = $true }
            @{ Name = 'QUIT TUTORIAL leaves for the ACSIS menu'; Steps = 'startuntil:2713; go 636,456 3000'; Shot = 'tutorial_quit'; Log = 'click on 2710'; Buttons = @('FA0', 'FA6') }
        )
    }
    @{
        Name = 'ACSIS menu: TEST (craft test)'
        Enter = 'go 1119,424 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'TEST asks "Perform craft test?"'; Steps = 'go 181,378 2500'; Shot = 'test_open'; Buttons = @('1', '2') }
            @{ Name = 'CANCEL comes back to the ACSIS menu'; Steps = 'go 731,382 2000'; Buttons = @('FA0', 'FA6') }
            @{ Name = 'TEST, OK starts the craft test; START pauses (CONTINUE, RESTART, TARGET SETTINGS, QUIT TEST)'; Steps = 'go 181,378 2500; go 546,382 500; waitlog:picture: gameplay,40; startuntil:2774'; Shot = 'test_pause'; Buttons = @('2774', '2775', '2776', '2778') }
            @{ Name = 'pause menu: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'CONTINUE resumes'; Steps = 'go 632,248 2000'; Log = 'click on 2774'; Shot = 'test_resumed'; TopOpen = $false }
            @{ Name = 'START pauses again; TARGET SETTINGS closes the menu for the target setup'; Steps = 'startuntil:2774; go 632,416 2500'; Log = 'click on 2776'; Shot = 'test_target'; TopOpen = $false }
            @{ Name = 'START brings the pause menu back'; Steps = 'startuntil:2774'; Buttons = @('2774', '2778'); TopOpen = $true }
            @{ Name = 'QUIT TEST asks'; Steps = 'go 632,500 2000'; Log = 'click on 2778'; Shot = 'test_quit_ask'; TopOpen = $true }
            @{ Name = 'QUIT TEST, OK leaves for the ACSIS menu'; Steps = 'go 515,382 6000'; Shot = 'test_quit'; Buttons = @('FA0', 'FA6') }
        )
    }
    @{
        Name = 'ACSIS menu: SIMULATOR'
        Enter = 'go 1119,424 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'SIMULATOR opens the data pack list'; Steps = 'go 181,325 3000'; Shot = 'sim_open'; TopOpen = $true }
            @{ Name = 'the wheel moves the selection through the packs'; Steps = 'wheel -3 1000'; Shot = 'sim_wheel' }
            @{ Name = 'Y shows the AC list'; Steps = 'middle 640,360 1500'; Shot = 'sim_y'; Log = 'middle button -> Y' }
            @{ Name = 'Y goes back to the data packs'; Steps = 'middle 640,360 1500'; Shot = 'sim_y2'; Log = 'middle button -> Y' }
            @{ Name = 'A on a pack lists its opponents'; Steps = 'pad:space,wait:2'; Shot = 'sim_pack' }
            @{ Name = 'A on an opponent shows the map list'; Steps = 'pad:space,wait:3'; Shot = 'sim_opp' }
            @{ Name = 'A on a map asks "Begin combat simulation?"'; Steps = 'pad:space,wait:2.5'; Shot = 'sim_map'; Buttons = @('6', '7') }
            @{ Name = 'NO comes back to the map list'; Steps = 'go 731,382 2000'; Shot = 'sim_no'; TopOpen = $true }
            @{ Name = 'A on the map, YES starts the simulation'; Steps = 'pad:space,wait:2.5; go 546,382 500; waitlog:picture: gameplay,60; wait 5000'; Shot = 'sim_battle'; Show = $true }
            @{ Name = 'START asks "Terminate battle simulation?"'; Steps = 'pad:enter,wait:2.5'; Shot = 'sim_pause'; TopOpen = $true; Buttons = @('1', '2') }
            @{ Name = 'CANCEL goes on with the simulation'; Steps = 'go 763,409 2000'; Shot = 'sim_cancel'; TopOpen = $false }
            @{ Name = 'START again, OK ends the simulation'; Steps = 'pad:enter,wait:2.5; go 513,409 6000'; Shot = 'sim_end'; Show = $true }
        )
    }
    @{
        Name = 'Mouse buttons on the mission menu'
        Cases = @(
            @{ Name = 'Y (middle) goes to the GARAGE view'; Steps = 'middle 640,360 3000'; Log = 'middle button -> Y'; Shot = 'btn_hub_y' }
            @{ Name = 'Y again goes back to MISSION SELECT'; Steps = 'middle 640,360 3000'; Log = 'middle button -> Y'; Shot = 'btn_hub_y2'; Buttons = @('BC2') }
            @{ Name = 'X (side button 1) switches HARD'; Steps = 'x1 640,360 1500'; Log = 'side button 1 -> X'; Shot = 'btn_hub_x' }
            @{ Name = 'X switches it back'; Steps = 'x1 640,360 1500'; Log = 'side button 1 -> X' }
        )
    }
    @{
        Name = 'SCHEMATICS list: Y and X'
        Enter = 'go 1119,262 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'Y (FULL)'; Steps = 'middle 640,360 1500'; Shot = 'btn_sch_y'; Log = 'middle button -> Y' }
            @{ Name = 'Y again (LIST)'; Steps = 'middle 640,360 1500'; Log = 'middle button -> Y' }
            @{ Name = 'X (SORT)'; Steps = 'x1 640,360 1500'; Shot = 'btn_sch_x'; Log = 'side button 1 -> X' }
        )
    }
    @{
        Name = 'ACSIS assembly: X part window and the TUNE page'
        Enter = 'go 1119,424 3500; go 180,234 3500'
        EnterState = @{ garage_page = 0 }
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'X opens the part window'; Steps = 'hover 150,176 400; x1 640,360 1800'; Shot = 'btn_asm_x'; Log = 'side button 1 -> X' }
            @{ Name = 'B closes it'; Steps = 'pad:backspace,wait:1.5'; State = @{ garage_page = 0 } }
            @{ Name = 'TUNE page'; Steps = (Dot 4); State = @{ garage_page = 4 }; Buttons = @('438', '439') }
            @{ Name = 'TUNE: first button opens the tuning panel'; Steps = 'go 350,357 2000'; Shot = 'tune_panel'; Show = $true }
        )
    }
    @{
        Name = 'ACSIS assembly: part window (SELL, DISPLAY, arrows)'
        Enter = 'go 1119,424 3500; go 180,234 3500; hover 150,176 400; x1 640,360 2000'
        EnterState = @{ garage_page = 0 }
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'the part window is the dialog the mouse works on (SELL and DISPLAY)'; Steps = 'wait 100'; Shot = 'pw_open'; Show = $true; Buttons = @('44C', '44D') }
            @{ Name = 'hover DISPLAY focuses it'; Steps = 'hover 625,515 500'; LogRx = 'mouse menu: focus 44D at' }
            @{ Name = 'hover SELL focuses it'; Steps = 'hover 625,454 500'; LogRx = 'mouse menu: focus 44C at' }
            @{ Name = 'right arrow shows the next part'; Steps = 'go 530,387 1200'; Log = 'part window arrow right'; Shot = 'pw_right' }
            @{ Name = 'left arrow shows the previous part'; Steps = 'go 247,387 1200'; Log = 'part window arrow left'; Shot = 'pw_left' }
            @{ Name = 'DISPLAY on an equipped part answers with the game''s message'; Steps = 'go 625,515 1500'; Shot = 'pw_display'; Buttons = @('1') }
            @{ Name = 'its OK closes the message'; Steps = 'go 638,382 1500'; ButtonsNot = @('1'); Buttons = @('44C', '44D'); Shot = 'pw_display_ok' }
            @{ Name = 'DISPLAY again, and the pad A closes the message'; Steps = 'go 625,515 1500; pad:wait:1.5,space,wait:1.5'; ButtonsNot = @('1'); Buttons = @('44C', '44D'); Shot = 'pw_display_a' }
            @{ Name = 'SELL, then NO closes the question'; Steps = 'go 625,454 1800; go 733,440 1500'; Buttons = @('44C', '44D'); Shot = 'pw_sell_no2' }
            @{ Name = 'SELL, then YES on the equipped part is refused'; Steps = 'go 625,454 1800; go 542,440 2000'; Shot = 'pw_sell_yes'; Show = $true }
            @{ Name = 'SELL asks "Sell this part?"'; Steps = 'go 625,454 1800'; Shot = 'pw_sell'; Show = $true }
            @{ Name = 'B answers it and the window is back'; Steps = 'pad:backspace,wait:1.5'; Shot = 'pw_sell_no'; Show = $true }
        )
    }
    @{
        Name = 'ACSIS assembly: tuning'
        Enter = 'go 1119,424 3500; go 180,234 3500; ' + (Dot 4)
        EnterState = @{ garage_page = 4 }
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'TUNE offers AUTO and MANUAL'; Steps = 'wait 100'; Buttons = @('438', '439'); Show = $true }
            @{ Name = 'AUTO asks "Perform auto-tuning?"'; Steps = 'go 392,357 1800'; Shot = 'tune_auto_ask'; Show = $true }
            @{ Name = 'CANCEL goes back to AUTO / MANUAL'; Steps = 'go 730,382 1500'; Buttons = @('438', '439') }
            @{ Name = 'MANUAL opens the tuning rows'; Steps = 'go 392,420 2000'; Shot = 'tune_manual'; Show = $true }
            @{ Name = 'MANUAL: hovering each row lights it'; Steps = 'hover 178,245 500; hover 178,307 500; hover 178,367 500; hover 178,427 500; hover 178,487 500; hover 178,546 500; hover 178,606 500; hover 178,183 500'; Shot = 'tune_rows'; LogRx = 'mouse menu: focus' ; Show = $true }
            @{ Name = 'MANUAL: CAPACITY opens the tuning panel'; Steps = 'go 178,183 2000'; Shot = 'tune_panel2'; Show = $true }
            @{ Name = 'tuning panel: a click on a bar sets it'; Steps = 'go 300,298 1200'; Shot = 'tune_bar'; LogRx = 'tuning bar 0 \d+ -> \d+' }
            @{ Name = 'tuning panel: a click on the same bar further right'; Steps = 'go 560,298 1200'; LogRx = 'tuning bar 0 \d+ -> \d+' }
            @{ Name = 'tuning panel: the right arrow steps the bar by one'; Steps = 'go 664,298 1200'; LogRx = 'tuning bar 0 \d+ -> \d+ \(\+1\)' }
            @{ Name = 'tuning panel: the left arrow steps it back'; Steps = 'go 120,298 1200'; LogRx = 'tuning bar 0 \d+ -> \d+ \(-1\)' }
            @{ Name = 'tuning panel: a click on the second bar'; Steps = 'go 400,392 1200'; LogRx = 'tuning bar 1 \d+ -> \d+' }
            @{ Name = 'tuning panel: a click on the third bar'; Steps = 'go 400,486 1200'; LogRx = 'tuning bar 2 \d+ -> \d+' }
            @{ Name = 'tuning panel: a click on the fourth bar'; Steps = 'go 400,580 1200'; LogRx = 'tuning bar 3 \d+ -> \d+' }
            @{ Name = 'tuning panel: B asks "Discard tuning adjustments?"'; Steps = 'pad:backspace,wait:1.5'; Shot = 'tune_discard'; Buttons = @('1', '2') }
            @{ Name = 'CANCEL keeps the panel'; Steps = 'go 731,382 1500'; Buttons = @('43B', '43E') }
            @{ Name = 'B and OK discard the changes and go back to the rows'; Steps = 'pad:backspace,wait:1.5; go 546,382 2000'; Buttons = @('42E', '435') }
        )
    }
    @{
        Name = 'SCHEMATICS list: Y with the pad'
        Enter = 'go 1119,262 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'pad Y (FULL)'; Steps = 'wait 1500; pad:k,wait:2'; Shot = 'pad_sch_y1' }
            @{ Name = 'pad Y again (LIST)'; Steps = 'pad:k,wait:2'; Shot = 'pad_sch_y2' }
        )
    }
    @{
        Name = 'Title menu and MULTIPLAYER (leaves the mission menu: the suite starts the game over afterwards)'
        Enter = 'go 1118,605 3500; go 210,540 1500; go 545,382 6000; go 640,360 3000'
        Cases = @(
            @{ Name = 'a click on PRESS START brings up the title menu'; Steps = 'wait 1500'; Buttons = @('1F4', '1F5', '1F6'); Shot = 'title1' }
            @{ Name = 'every title button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'MULTIPLAYER asks "Load game progress data?"'; Steps = 'hover 642,585 600; go 642,585 3000'; Buttons = @('6', '7'); Shot = 'mp0' }
            @{ Name = 'hover NO focuses it'; Steps = 'hover 731,382 500'; Log = 'focus 7' }
            @{ Name = 'NO opens the MULTIPLAYER menu'; Steps = 'hover 731,382 500; go 731,382 3000'; Buttons = @('1B58', '1B5B'); Shot = 'mp1' }
            @{ Name = 'MULTIPLAYER: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'SYSTEM LINK opens'; Steps = 'go 210,226 3000'; ButtonsNot = @('1B58'); Shot = 'mp_link'; Show = $true; BackTo = '1B58' }
            @{ Name = 'SYSTEM LINK: every button takes the focus on hover'; Open = 'go 210,226 3000'; HoverAll = $true; Show = $true }
            @{ Name = 'SYSTEM LINK: ENTER MATCH opens'; Steps = 'go 210,171 3000'; Shot = 'link_enter'; Show = $true; BackTo = '1B58' }
            @{ Name = 'SYSTEM LINK: CREATE MATCH opens'; Steps = 'go 210,226 3000; go 210,250 3000'; Shot = 'link_create'; Show = $true; BackTo = '1B58' }
            @{ Name = 'SPLIT-SCREEN opens'; Steps = 'go 210,288 3000'; ButtonsNot = @('1B58'); Shot = 'mp_split'; Show = $true; BackTo = '1B58' }
            @{ Name = 'SPLIT-SCREEN: CANCEL on the controller prompt goes back to MULTIPLAYER'; Steps = 'go 210,288 3000; go 560,444 2500'; Shot = 'split_cancel'; Buttons = @('1B58', '1B5B') }
            @{ Name = 'SPLIT-SCREEN: START on the pad brings up the setup page'; Steps = 'go 210,288 3000; pad2:enter,wait:2.5'; Shot = 'split_page'; Show = $true }
            @{ Name = 'SPLIT-SCREEN page: lists START SCHEMATICS MAP TIME SYSTEM'; Steps = 'wait 100'; Buttons = @('1C2A', '1C2B', '1C2C', '1C2D', '1C2E') }
            @{ Name = 'SPLIT-SCREEN page: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'SPLIT-SCREEN page: SCHEMATICS opens, B returns'; Steps = 'go 210,234 2500'; ButtonsNot = @('1C2A'); Shot = 'split_schem'; BackTo = '1C2A' }
            @{ Name = 'SPLIT-SCREEN page: MAP opens, B returns'; Steps = 'go 210,302 2500'; ButtonsNot = @('1C2A'); Shot = 'split_map'; Show = $true; BackTo = '1C2A' }
            @{ Name = 'SPLIT-SCREEN page: TIME opens, B returns'; Steps = 'go 210,370 2500'; ButtonsNot = @('1C2A'); Shot = 'split_time'; Show = $true; BackTo = '1C2A' }
            @{ Name = 'SPLIT-SCREEN page: MAP right arrow changes the map'; Steps = 'go 210,302 2000; go 640,301 1200'; Shot = 'split_map_r'; LogRx = 'arrow|click'; BackTo = '1C2A' }
            @{ Name = 'SPLIT-SCREEN page: MAP left arrow'; Steps = 'go 210,302 2000; go 353,301 1200'; Shot = 'split_map_l'; BackTo = '1C2A' }
            @{ Name = 'SPLIT-SCREEN page: TIME right arrow'; Steps = 'go 210,370 2000; go 640,369 1200'; Shot = 'split_time_r'; BackTo = '1C2A' }
            @{ Name = 'SPLIT-SCREEN page: TIME left arrow'; Steps = 'go 210,370 2000; go 353,369 1200'; Shot = 'split_time_l'; BackTo = '1C2A' }
            @{ Name = 'SPLIT-SCREEN page: SCHEMATICS, PLAYER 01'; Steps = 'go 210,234 2000; go 480,207 2500'; Shot = 'split_schem_p1'; Show = $true; BackTo = '1C2A' }
            @{ Name = 'SPLIT-SCREEN page: SCHEMATICS, PLAYER 02 (the second pad is the one that answers)'; Steps = 'go 210,234 2000; go 480,261 2500'; Shot = 'split_schem_p2'; Buttons = @() }
            @{ Name = 'SPLIT-SCREEN page: player 2 presses B and the setup page is back'; Steps = 'pad2:backspace,wait:2'; Buttons = @('1C2A') }
            @{ Name = 'SPLIT-SCREEN page: SYSTEM, PLAYER 01'; Steps = 'go 210,438 2000; go 480,411 2500'; Shot = 'split_sys_p1'; Show = $true; BackTo = '1C2A' }
            @{ Name = 'SPLIT-SCREEN page: SYSTEM, PLAYER 02'; Steps = 'go 210,438 2000; go 480,465 2500'; Shot = 'split_sys_p2'; Show = $true }
            @{ Name = 'SPLIT-SCREEN page: player 2 presses B and the setup page is back'; Steps = 'pad2:backspace,wait:2'; Buttons = @('1C2A') }
            @{ Name = 'SPLIT-SCREEN page: SYSTEM opens, B returns'; Steps = 'go 210,438 2500'; ButtonsNot = @('1C2A'); Shot = 'split_system'; Show = $true; BackTo = '1C2A' }
            @{ Name = 'SPLIT-SCREEN page: B returns to MULTIPLAYER'; Steps = 'wait 100'; BackTo = '1B58' }
            @{ Name = 'SYSTEM opens'; Steps = 'go 210,350 3000'; ButtonsNot = @('1B58'); Shot = 'mp_system'; Show = $true; BackTo = '1B58' }
            # (ONLINE is the last case: its B does not come back to this menu in a way the suite can follow, so the game is started over after it)
            @{ Name = 'ONLINE opens'; Steps = 'go 210,163 3000'; ButtonsNot = @('1B58'); Shot = 'mp_online' }
            @{ Name = 'ONLINE: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'ONLINE: RANKED MATCH needs Xbox Live and stays on the menu'; Steps = 'go 210,161 2500'; Shot = 'on_ranked'; Buttons = @('1B6C', '1B6F') }
            @{ Name = 'ONLINE: LEADERBOARDS opens the ranking'; Steps = 'go 210,346 4500'; Shot = 'on_board'; Log = 'LEADERBOARDS pressed' }
            @{ Name = 'the ranking: B leaves for the MULTIPLAYER menu'; Steps = 'pad:backspace,wait:2.5'; Buttons = @('1B58', '1B5B') }
            @{ Name = 'ONLINE again, PLAYER MATCH brings up the connect form'; Steps = 'go 210,163 3000; go 210,222 3500'; Shot = 'on_player' }
            @{ Name = 'PLAYER MATCH lists QUICK / CUSTOM / CREATE MATCH'; Steps = 'wait 100'; Show = $true }
            @{ Name = 'PLAYER MATCH: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'CREATE MATCH brings up the host form'; Steps = 'go 210,336 3500'; Shot = 'on_create' }
            @{ Name = 'host form: the LIST ON SERVER arrow flips it'; Steps = 'go 1005,305 1200'; Shot = 'on_create_yes' }
            @{ Name = 'host form: a click on PORT opens the numpad'; Steps = 'go 640,241 1800'; Shot = 'on_numpad' }
            @{ Name = 'numpad: B closes it'; Steps = 'pad:backspace,wait:1.5'; Shot = 'on_numpad_b' }
            @{ Name = 'host form: CANCEL closes it'; Steps = 'go 563,398 1800'; Shot = 'on_create_cancel' }
            @{ Name = 'CUSTOM MATCH brings up the connect form'; Steps = 'go 210,259 3500'; Shot = 'on_custom' }
            @{ Name = 'connect form: a click on ADDRESS opens the keyboard'; Steps = 'go 640,305 1800'; Shot = 'on_keyboard' }
            @{ Name = 'keyboard: B closes it'; Steps = 'pad:backspace,wait:1.5'; Shot = 'on_keyboard_b' }
            @{ Name = 'connect form: CANCEL closes it'; Steps = 'go 563,462 1800'; Shot = 'on_custom_cancel' }
            @{ Name = 'the PLAYER MATCH menu answers the mouse again'; Steps = 'hover 210,182 600; hover 210,259 600'; LogRx = 'mouse menu: focus 1B' }
        )
    }
)
