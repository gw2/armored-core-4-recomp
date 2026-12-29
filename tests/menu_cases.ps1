# The cases of tools\menu_suite.ps1. This file returns a list of groups; a group enters a screen from the mission menu, runs its
# cases one after the other, and leaves again.
#
#   Name        the group's name
#   Enter       steps to reach the screen from the mission menu (see below)
#   EnterState  state fields that must hold once there, e.g. @{ garage_page = 2 }
#   Leave       steps back to the mission menu
#   Input       'Keyboard': a keyboard group, run only with -WithKeyboard (tools\run_tests.ps1 -Keyboard). Its keys are the copy's own
#               keyboard's. It always starts from the fresh test data, and the game logs its controller as the keys drive it
#               ("state: pad buttons=... lt rt l=x,y r=x,y")
#   ShortOpen   $true: in the short suite (tools\menu_suite.ps1 -Short) the group only opens its screen and closes it again
#               (one case of its own, "(opens and closes)"), even when none of its cases is marked Short
#   Cases       a list of cases:
#     Name       what is tried
#     Steps      "go x,y [settle]; hover x,y; right x,y; wheel n; wait ms; pad:<keys>" separated by ';'. The mouse steps are the
#                seq.ps1 steps (positions in 1280x720 menu space); "pad:" gives Nav-Keys keys (w/s/a/d = D-pad, space = A,
#                backspace = B, q / e = LB / RB, k = Y, l = X, "wait:<s>")
#                "kb:<keys>" presses keys of the copy's own keyboard ("kb:enter,wait:0.5,shift+up,lmb,type:abc"), "kbto:<key>,<id>" a key
#                until that button has the highlight
#                "padhold:<LX LY RX RY LT RT>,<ms>" holds the sticks (-32768 to 32767) and triggers (0 to 255) so long
#                "input:<ops>" gives the copy's own mouse and keyboard lines of the test input, separated by "|" ("input:keydown Left Shift|rel 20 0")
#     Toml       what must stand in the copy's own ac4.toml afterwards, e.g. @{ keybind_left_shoulder = '"Z"' }
#     Log        text that must appear in the game's log after the steps     LogRx: the same as regular expressions
#     NoLog      text that must NOT appear
#     State      fields of the state line that must hold afterwards, e.g. @{ garage_page = 2; garage_focus = '3F4' }
#     Settle     ms to wait after the steps (default 300)
#     AllowMiss  $true if a click that "hit nothing" is part of the case
#     Shot       a screenshot name (work\suite_<name>.png) to look at afterwards
#     Short      $true: the case is in the short suite (-Short, the default of tools\run_tests.ps1 -Menus); every case is in the full one
# Every click that hits nothing, and any crash text, fails a case by itself.

$acsis = 'press 1119,424 3500; press 180,234 3500'          # mission menu -> ACSIS -> ASSEMBLY
# (B on the assembly screen asks "Apply changes to schematic?": NO is at 638,382)
$leaveGarage = 'pad:backspace,wait:1.5; press 638,382 2500; pad:backspace,wait:2'

# B on the assembly screen asks "Apply changes to schematic?" (it takes input a moment after the screen opens): NO is at 638,382
$apply = 'wait 1500; pad:backspace,wait:1.5; press 638,382 2500'

# A page dot of the assembly screen (page 0 to 5) is at 372 + 63 * page, 129.
function Dot($n) { 'go {0},129 1200' -f (372 + 63 * $n) }
# The same page with the controller, from the BASE page the assembly screen opens on: RB n times (for getting there; Dot is the mouse test).
function PadPage($n) { (@('pad:e,wait:1.2') * $n) -join '; ' }

# Keys of the on-screen keyboard typed with the pad, one after the other: moved to and pressed. $Before: pad keys pressed ahead of each A ('k,': Y, SHIFT).
function PadType([string]$Keys, [string]$Before = '') { (@($Keys.ToCharArray() | ForEach-Object { "padkey:$_; pad:${Before}wait:0.1,space,wait:0.15" })) -join '; ' }
# The same keys clicked: ten to a row, 80 apart from 280,317, the rows 58 apart (ac4_keyboard.cpp, BuildKeys). $Row: 0 to 3.
function MouseType([int]$Row, [string]$Keys) { $all = @('1234567890', 'qwertyuiop', 'asdfghjkl-', "zxcvbnm,.'")[$Row]; (@($Keys.ToCharArray() | ForEach-Object { 'go {0},{1} 250' -f (280 + 80 * $all.IndexOf($_)), (317 + 58 * $Row) })) -join '; ' }
# X deletes the last letter: all of a name.
$emptyName = 'pad:' + ((@('l,wait:0.1') * 12) -join ',')

# The game stood still (it read no controller for a quarter of a second or more, ac4_hooks.cpp). For a case where it must not.
$stoodStill = 'stall: the game read no controller for \d+ ms'
# LEADERBOARDS has the server's ranking, and the game has had the answer to each of its three requests for it: a list that never came
# must not pass for a quick one.
$boardCame = '(?s)the ranking: \d+ rows from \S*acmp\.duckdns\.org.*(the reader was told the request finished.*){3}'

@(
    @{
        Name = 'Mission menu'
        Cases = @(
            @{ Name = 'every button takes the focus on hover'; HoverAll = $true; Buttons = @('BC3', 'BC2', 'BC4') }
            @{ Name = 'MISSION LIST: hover tile 3 selects it'; Steps = 'hover 249,290 700'; Log = 'mission tile 3 selected'; Shot = 'ml_t3' }
            @{ Name = 'MISSION LIST: hover tile 4 selects it'; Steps = 'hover 539,290 700'; Log = 'mission tile 4 selected'; Shot = 'ml_t4' }
            @{ Name = 'MISSION LIST: hover tile 5 selects it'; Steps = 'hover 829,290 700'; Log = 'mission tile 5 selected'; Shot = 'ml_t5' }
            @{ Name = 'MISSION LIST: hover tile 6 selects it'; Steps = 'hover 249,386 700'; Log = 'mission tile 6 selected'; Shot = 'ml_t6' }
            @{ Name = 'MISSION LIST: hover tile 7 selects it'; Steps = 'hover 539,386 700'; Log = 'mission tile 7 selected'; Shot = 'ml_t7' }
            @{ Name = 'MISSION LIST: hover tile 8 selects it'; Steps = 'hover 829,386 700'; Log = 'mission tile 8 selected'; Shot = 'ml_t8' }
            @{ Name = 'MISSION LIST: hover tile 9 selects it'; Steps = 'hover 249,482 700'; Log = 'mission tile 9 selected'; Shot = 'ml_t9' }
            @{ Name = 'MISSION LIST: hover tile 10 selects it'; Steps = 'hover 539,482 700'; Log = 'mission tile 10 selected'; Shot = 'ml_t10' }
            @{ Name = 'MISSION LIST: hover tile 0 selects it'; Steps = 'hover 249,193 700'; Log = 'mission tile 0 selected'; Shot = 'ml_t0' }
            @{ Name = 'MISSION LIST: the wheel scrolls the tiles'; Steps = 'wheel -3 800'; Shot = 'ml_wheel'; LogRx = 'wheel scrolls the view: first row 3 of 14' }
            @{ Name = 'MISSION LIST: a click on a tile asks "Accept this mission?"'; Steps = 'go 539,290 2500'; Shot = 'ml_click'; Buttons = @('1', '2') }
            @{ Name = 'CANCEL comes back to the list'; Steps = 'press 731,382 2000'; TopOpen = $false; Shot = 'ml_cancel' }
            @{ Name = 'a click on the first tile asks too'; Steps = 'go 249,193 2500'; Buttons = @('1', '2') }
            @{ Name = 'B closes the question'; Steps = 'wait 800; pad:backspace,wait:2'; TopOpen = $false }
            @{ Name = 'title arrow right: MISSION LIST -> Chapter 1'; Steps = 'go 519,74 1500'; Settle = 900; Shot = 'mpg0'; Log = 'mission title arrow next'; LogRx = @('mouse menu: mission title arrow next', 'state: mission page chapter of 1 missions from ''FIRST STRIKE''') }
            @{ Name = 'title arrow right on Chapter 1: no further page'; Steps = 'go 640,74 1500'; Settle = 900; Shot = 'mpg1'; Log = 'mission title arrow next'; NoLogRx = '(state: value |state: list |mouse menu: (list row|colour set|page dot|part picker arrow|tuning bar|VIBRATION bar|PAINT slider|page turn|controller configuration category|BRIGHTNESS bar|image grid tile)|keyboard keys:|control options:)' }
            @{ Name = 'title arrow left: Chapter 1 -> MISSION LIST'; Steps = 'go 102,74 1500'; Settle = 900; Shot = 'mpg2'; Log = 'mission title arrow previous'; LogRx = @('mouse menu: mission title arrow previous', 'state: mission page MISSION LIST') }
            @{ Name = 'title arrow left: MISSION LIST -> Chapter 6'; Steps = 'go 102,74 1500'; Settle = 900; Shot = 'mpg3'; Log = 'mission title arrow previous'; LogRx = @('mouse menu: mission title arrow previous', 'state: mission page chapter of 1 missions from ''SEED A BARREN EARTH''') }
            @{ Name = 'title arrow left: Chapter 6 -> 5'; Steps = 'go 102,74 1500'; Settle = 900; Shot = 'mpg4'; Log = 'mission title arrow previous'; LogRx = @('mouse menu: mission title arrow previous', 'state: mission page chapter of 9 missions from ''UNSEEN ASSAILANT''') }
            @{ Name = 'title arrow left: Chapter 5 -> 4'; Steps = 'go 102,74 1500'; Settle = 900; Shot = 'mpg5'; Log = 'mission title arrow previous'; LogRx = @('mouse menu: mission title arrow previous', 'state: mission page chapter of 9 missions from ''EGO BOOST''') }
            @{ Name = 'title arrow left: Chapter 4 -> 3'; Steps = 'go 102,74 1500'; Settle = 900; Shot = 'mpg6'; Log = 'mission title arrow previous'; LogRx = @('mouse menu: mission title arrow previous', 'state: mission page chapter of 9 missions from ''AERIAL INTERDICTION''') }
            @{ Name = 'title arrow left: Chapter 3 -> 2'; Steps = 'go 102,74 1500'; Settle = 900; Shot = 'mpg7'; Log = 'mission title arrow previous'; LogRx = @('mouse menu: mission title arrow previous', 'state: mission page chapter of 8 missions from ''SWARMS OF RED EYES''') }
            @{ Name = 'title arrow left: Chapter 2 -> 1'; Steps = 'go 102,74 1500'; Settle = 900; Shot = 'mpg8'; Log = 'mission title arrow previous'; LogRx = @('mouse menu: mission title arrow previous', 'state: mission page chapter of 1 missions from ''FIRST STRIKE''') }
            @{ Name = 'title arrow right: Chapter 1 -> 2'; Steps = 'go 640,74 1500'; Settle = 900; Shot = 'mpg9'; Log = 'mission title arrow next'; LogRx = @('mouse menu: mission title arrow next', 'state: mission page chapter of 8 missions from ''SWARMS OF RED EYES''') }
            @{ Name = 'title arrow right: Chapter 2 -> 3'; Steps = 'go 640,74 1500'; Settle = 900; Shot = 'mpg10'; Log = 'mission title arrow next'; LogRx = @('mouse menu: mission title arrow next', 'state: mission page chapter of 9 missions from ''AERIAL INTERDICTION''') }
            @{ Name = 'LB turns to the previous page'; Steps = 'pad:q,wait:1.5'; Settle = 900; Shot = 'mpg11'; LogRx = 'state: mission page chapter of 8 missions from ''SWARMS OF RED EYES''' }
            @{ Name = 'RB turns to the next page'; Steps = 'pad:e,wait:1.5'; Settle = 900; Shot = 'mpg12'; LogRx = 'state: mission page chapter of 9 missions from ''AERIAL INTERDICTION''' }
            @{ Name = 'chapter page: hover row 2 selects it'; Steps = 'hover 800,309 800'; LogRx = 'chapter list row 1 '; Shot = 'ch_r2' }
            @{ Name = 'chapter page: hover row 3 selects it'; Steps = 'hover 800,419 800'; LogRx = 'chapter list row 2 '; Shot = 'ch_r3' }
            @{ Name = 'chapter page: hover row 1 selects it'; Steps = 'hover 800,199 800'; LogRx = 'chapter list row 0 '; Shot = 'ch_r1' }
            @{ Name = 'chapter page: a click on a row asks "Accept this mission?"'; Steps = 'go 800,309 2500'; Buttons = @('1', '2'); Shot = 'ch_click' }
            @{ Name = 'CANCEL closes it'; Steps = 'press 731,382 2000'; TopOpen = $false }
            @{ Name = 'START (mouse side button 2) opens the key guide'; Steps = 'x2 640,360 2000'; Log = 'side button 2 -> START'; Shot = 'ch_keyguide' }
            @{ Name = 'B closes the key guide'; Steps = 'pad:backspace,wait:2'; Shot = 'ch_keyguide_b'; TopOpen = $false; Buttons = @('BC3', 'BC2', 'BC4') }
        )
    }
    @{
        Name = 'ACSIS menu'
        Enter = 'press 1119,424 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'lists WEAPON ASSEMBLY PAINT SIMULATOR TEST TUTORIAL SCHEMATICS'; Steps = 'wait 100'; Buttons = @('FA1', 'FA0', 'FA2', 'FA3', 'FA4', 'FA5', 'FA6') }
            @{ Name = 'every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'WEAPON opens the assembly screen on the WEAPON page'; Steps = 'press 181,166 3500'; State = @{ garage_page = 2 } }
            @{ Name = 'B on the assembly screen asks to apply; NO comes back to the ACSIS menu'; Steps = $apply; Buttons = @('FA0', 'FA6') }
            @{ Name = 'ASSEMBLY opens the assembly screen on the BASE page'; Steps = 'press 181,234 3500'; State = @{ garage_page = 0 } }
            @{ Name = 'and NO comes back again'; Steps = $apply; Buttons = @('FA0', 'FA6') }
            @{ Name = 'SCHEMATICS opens the schematics list, B returns'; Steps = 'press 181,484 3000'; ButtonsNot = @('FA0'); Show = $true; BackTo = 'FA0' }
        )
    }
    @{
        ShortOpen = $true; Name = 'ACSIS assembly'
        Enter = 'press 1119,424 3500; press 180,234 3500'
        EnterState = @{ garage_page = 0 }
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'BASE: every row takes the focus on hover'; HoverAll = $true }
            @{ Name = 'BASE: hover HEAD focuses 3E8'; Steps = 'hover 150,176 500'; State = @{ garage_focus = '3E8' } }
            @{ Name = 'BASE: picker arrow right'; Steps = 'go 694,538 900'; Log = 'part picker arrow right' }
            @{ Name = 'BASE: picker arrow left'; Steps = 'go 400,538 900'; Log = 'part picker arrow left' }
            # (a click on the picture fits the part shown: "part slot <slot> shown <name> fitted <name>". The first of the two: another part than the fitted one; the second: the same)
            @{ Name = 'BASE: a click on the picture of another head fits it'; Steps = 'hover 150,176 400; go 694,538 900; go 555,538 1500; go 638,382 700'; AllowMiss = $true; LogRx = @('state: part slot 0 shown (\S+) fitted (?!\1\s)\S+', 'state: part slot 0 shown (\S+) fitted \1\s*(\r?\n|$)') }
            @{ Name = 'BASE: and a click on the first head''s picture puts that back'; Steps = 'hover 150,176 400; go 400,538 900; go 555,538 1500; go 638,382 700'; AllowMiss = $true; LogRx = @('state: part slot 0 shown (\S+) fitted (?!\1\s)\S+', 'state: part slot 0 shown (\S+) fitted \1\s*(\r?\n|$)') }
            @{ Name = 'page dot BOOSTER'; Steps = (Dot 1); State = @{ garage_page = 1 } }
            @{ Name = 'BOOSTER: every row takes the focus on hover'; HoverAll = $true }
            @{ Name = 'BOOSTER: picker arrow right'; Steps = 'hover 150,176 400; go 694,538 900'; Log = 'part picker arrow right' }
            @{ Name = 'BOOSTER: picker arrow left'; Steps = 'go 400,538 900'; Log = 'part picker arrow left' }
            @{ Name = 'BOOSTER: a click on the picture of another booster fits it'; Steps = 'hover 150,176 400; go 694,538 900; go 555,538 1500; go 638,382 700'; AllowMiss = $true; LogRx = @('state: part slot 6 shown (\S+) fitted (?!\1\s)\S+', 'state: part slot 6 shown (\S+) fitted \1\s*(\r?\n|$)') }
            @{ Name = 'BOOSTER: and a click on the first booster''s picture puts that back'; Steps = 'hover 150,176 400; go 400,538 900; go 555,538 1500; go 638,382 700'; AllowMiss = $true; LogRx = @('state: part slot 6 shown (\S+) fitted (?!\1\s)\S+', 'state: part slot 6 shown (\S+) fitted \1\s*(\r?\n|$)') }
            @{ Name = 'page dot WEAPON'; Steps = (Dot 2); State = @{ garage_page = 2 } }
            @{ Name = 'WEAPON: every row takes the focus on hover'; HoverAll = $true }
            @{ Name = 'WEAPON: hover R BACK focuses 3F4'; Steps = 'hover 150,278 500'; State = @{ garage_focus = '3F4' } }
            @{ Name = 'WEAPON: picker arrow right'; Steps = 'go 694,538 900'; Log = 'part picker arrow right' }
            @{ Name = 'WEAPON: picker arrow left'; Steps = 'go 400,538 900'; Log = 'part picker arrow left' }
            @{ Name = 'WEAPON: click on the picture presses the slot'; Steps = 'go 555,538 900; go 638,382 700'; Log = 'part picker picture -> pressed slot button 3F4' }
            # (the test save has a second weapon for the back: YAMAGA beside OGOTO)
            @{ Name = 'WEAPON: a click on the picture of another weapon fits it'; Steps = 'hover 150,278 400; go 694,538 900; go 555,538 1500; go 638,382 700'; AllowMiss = $true; LogRx = @('state: part slot 12 shown \S*YAMAGA\S* fitted \S*OGOTO', 'state: part slot 12 shown \S*YAMAGA\S* fitted \S*YAMAGA') }
            @{ Name = 'WEAPON: and a click on the first weapon''s picture puts that back'; Steps = 'hover 150,278 400; go 400,538 900; go 555,538 1500; go 638,382 700'; AllowMiss = $true; LogRx = @('state: part slot 12 shown \S*OGOTO\S* fitted \S*YAMAGA', 'state: part slot 12 shown \S*OGOTO\S* fitted \S*OGOTO') }
            @{ Name = 'page dot STABILIZER'; Steps = (Dot 3); State = @{ garage_page = 3 }; Buttons = @('410', '411') }
            @{ Name = 'STABILIZER: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'page dot TUNE'; Steps = (Dot 4); State = @{ garage_page = 4 }; Buttons = @('438', '439') }
            @{ Name = 'TUNE: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'page dot FINISH'; Steps = (Dot 5); State = @{ garage_page = 5 }; Buttons = @('41B', '41C') }
            @{ Name = 'FINISH: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'page dot BASE'; Steps = ('hover 372,129 700; ' + (Dot 0)); State = @{ garage_page = 0 } }
            @{ Name = 'page arrow right'; Steps = 'go 295,128 1200'; State = @{ garage_page = 1 } }
            @{ Name = 'page arrow left'; Steps = 'go 122,128 1200'; State = @{ garage_page = 0 } }
            @{ Name = 'RB turns to the next page'; Steps = 'pad:e,wait:1.2'; State = @{ garage_page = 1 } }
            @{ Name = 'LB turns back'; Steps = 'pad:q,wait:1.2'; State = @{ garage_page = 0 } }
        )
    }
    @{
        ShortOpen = $true; Name = 'SCHEMATICS list'
        Enter = 'press 1119,262 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'hover a row'; Steps = 'hover 600,300 500'; Log = 'list row' }
            @{ Name = 'hover another row'; Steps = 'hover 600,360 500'; Log = 'list row' }
            @{ Name = 'wheel down scrolls'; Steps = 'wheel -3 600'; Show = $true; LogRx = 'wheel scrolls the view: first row 3 of 10' }
            @{ Name = 'wheel up scrolls back'; Steps = 'wheel 3 600'; LogRx = 'wheel scrolls the view: first row 0 of 10' }
            @{ Name = 'a hover on the category plate changes nothing'; Steps = 'hover 640,141 800'; Settle = 600; NoLogRx = '(state: value |state: list |mouse menu: (list row|colour set|page dot|part picker arrow|tuning bar|VIBRATION bar|PAINT slider|page turn|controller configuration category|BRIGHTNESS bar|image grid tile)|keyboard keys:|control options:)' }
            @{ Name = 'category arrow right 1 changes the category'; Steps = 'go 819,141 1300'; Settle = 700; Shot = 'sc_r1'; LogRx = @('state: value 1388 STOCK-A', 'state: value 1388 x1168') }
            @{ Name = 'category arrow right 2 changes the category'; Steps = 'go 819,141 1300'; Settle = 700; Shot = 'sc_r2'; LogRx = 'state: value 1388 STOCK-B' }
            @{ Name = 'category arrow right 3 changes the category'; Steps = 'go 819,141 1300'; Settle = 700; Shot = 'sc_r3'; LogRx = 'state: value 1388 STOCK-C' }
            @{ Name = 'category arrow right 4 changes the category'; Steps = 'go 819,141 1300'; Settle = 700; Shot = 'sc_r4'; LogRx = 'state: value 1388 STOCK-D' }
            @{ Name = 'category arrow right 5 changes the category'; Steps = 'go 819,141 1300'; Settle = 700; Shot = 'sc_r5'; LogRx = 'state: value 1388 TRADE' }
            @{ Name = 'category arrow right 6 changes the category'; Steps = 'go 819,141 1300'; Settle = 700; Shot = 'sc_r6'; LogRx = 'state: value 1388 COMPANY STANDARD' }
            @{ Name = 'category arrow right 7 changes the category'; Steps = 'go 819,141 1300'; Settle = 700; Shot = 'sc_r7'; LogRx = 'state: value 1388 ENEMY' }
            @{ Name = 'category arrow right 8 changes the category'; Steps = 'go 819,141 1300'; Settle = 700; Shot = 'sc_r8'; LogRx = 'state: value 1388 ALL' }
            @{ Name = 'category arrow left 1 changes the category'; Steps = 'go 441,141 1300'; Settle = 700; Shot = 'sc_l1'; LogRx = 'state: value 1388 ENEMY' }
            @{ Name = 'category arrow left 2 changes the category'; Steps = 'go 441,141 1300'; Settle = 700; Shot = 'sc_l2'; LogRx = 'state: value 1388 COMPANY STANDARD' }
            @{ Name = 'category arrow left 3 changes the category'; Steps = 'go 441,141 1300'; Settle = 700; Shot = 'sc_l3'; LogRx = 'state: value 1388 TRADE' }
            @{ Name = 'category arrow left 4 changes the category'; Steps = 'go 441,141 1300'; Settle = 700; Shot = 'sc_l4'; LogRx = 'state: value 1388 STOCK-D' }
            @{ Name = 'category arrow left 5 changes the category'; Steps = 'go 441,141 1300'; Settle = 700; Shot = 'sc_l5'; LogRx = 'state: value 1388 STOCK-C' }
            @{ Name = 'category arrow left 6 changes the category'; Steps = 'go 441,141 1300'; Settle = 700; Shot = 'sc_l6'; LogRx = 'state: value 1388 STOCK-B' }
            @{ Name = 'category arrow left 7 changes the category'; Steps = 'go 441,141 1300'; Settle = 700; Shot = 'sc_l7'; LogRx = 'state: value 1388 STOCK-A' }
            @{ Name = 'category arrow left 8 changes the category'; Steps = 'go 441,141 1300'; Settle = 700; Shot = 'sc_l8'; LogRx = 'state: value 1388 MAIN' }
            @{ Name = 'RB changes the category'; Steps = 'pad:e,wait:1.3'; Settle = 700; LogRx = 'state: value 1388 STOCK-A' }
            @{ Name = 'LB changes the category'; Steps = 'pad:q,wait:1.3'; Settle = 700; LogRx = 'state: value 1388 MAIN' }
        )
    }
    @{
        Name = 'SYSTEM menu'
        Enter = 'press 1118,605 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'lists the nine items'; Steps = 'wait 100'; Buttons = @('2328', '2329', '232A', '232B', '232C', '2401', '232D', '232E', '2400') }
            @{ Name = 'every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'SAVE GAME opens, B returns'; Steps = 'press 210,162 2500'; ButtonsNot = @('2328'); BackTo = '2328' }
            @{ Name = 'LOAD GAME opens, B returns'; Steps = 'press 210,216 2500'; ButtonsNot = @('2328'); BackTo = '2328' }
            @{ Name = 'DELETE GAME opens, B returns'; Steps = 'press 210,270 2500'; ButtonsNot = @('2328'); BackTo = '2328' }
            @{ Name = 'CONTROL OPTIONS opens, B returns'; Steps = 'press 210,324 2500'; ButtonsNot = @('2328'); BackTo = '2328' }
            @{ Name = 'GAME OPTIONS opens, B returns'; Steps = 'press 210,378 2500'; ButtonsNot = @('2328'); BackTo = '2328' }
            @{ Name = 'VIDEO OPTIONS opens, B returns'; Steps = 'press 210,432 2500'; ButtonsNot = @('2328'); BackTo = '2328' }
            @{ Name = 'REGULATIONS opens, B returns'; Steps = 'press 210,487 2500'; ButtonsNot = @('2328'); BackTo = '2328' }
            @{ Name = 'CONTROL OPTIONS: every button takes the focus on hover'; Open = 'press 210,324 2500'; HoverAll = $true; BackTo = '2328' }
            @{ Name = 'GAME OPTIONS: every button takes the focus on hover'; Open = 'press 210,378 2500'; HoverAll = $true; BackTo = '2328' }
            @{ Name = 'VIDEO OPTIONS: every button takes the focus on hover'; Open = 'press 210,432 2500'; HoverAll = $true; BackTo = '2328' }
            @{ Name = 'REGULATIONS: every button takes the focus on hover'; Open = 'press 210,487 2500'; HoverAll = $true; BackTo = '2328' }
            @{ Name = 'QUIT TO TITLE asks first, B cancels'; Steps = 'press 210,540 1500'; BackTo = '2328' }
            @{ Name = 'QUIT TO DESKTOP asks first, B cancels'; Steps = 'press 210,593 1500'; BackTo = '2328' }
        )
    }
    @{
        Name = 'SYSTEM: CONTROL OPTIONS'
        Fresh = $true   # (starts from the fresh test data: the copy is started again first, see tools\menu_suite.ps1)
        Enter = 'press 1118,605 3500; press 210,324 2500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'lists its rows and buttons'; Steps = 'wait 100'; Buttons = @('232F', '2331', '2333', '2337', '2432'); Shot = 'ctl_open' }
            @{ Name = 'CONTROLLER CONFIGURATION opens with the mouse'; Steps = 'hover 340,245 600; go 340,245 3000'; Buttons = @('232F', '2331'); Shot = 'ctl_pad' }
            @{ Name = 'B returns to CONTROL OPTIONS'; Steps = 'pad:backspace,wait:2'; Buttons = @('2333', '2337'); Shot = 'ctl_pad_b' }
            @{ Name = 'KEYBOARD CONFIGURATION opens with the mouse'; Steps = 'hover 955,245 600; go 955,245 3000'; Shot = 'ctl_kb'; Show = $true; Log = 'keyboard keys: opened'; Buttons = @('2441', '2445') }
            @{ Name = 'B returns to CONTROL OPTIONS (2)'; Steps = 'pad:backspace,wait:2'; Buttons = @('2333', '2337'); Shot = 'ctl_kb_b' }
            @{ Name = 'KEY TYPE: a hover lights the row'; Steps = 'hover 400,191 700'; Log = 'focus' }
            @{ Name = 'KEY TYPE: the right arrow changes the value'; Steps = 'go 797,191 900'; Settle = 500; LogRx = 'state: value 2333 TYPE A' }
            @{ Name = 'KEY TYPE: the left arrow changes it back'; Steps = 'go 592,191 900'; Settle = 500; LogRx = 'state: value 2333 CUSTOM B' }
            @{ Name = 'AUTO-SIGHTING: a hover lights the row'; Steps = 'hover 400,377 700'; Log = 'focus' }
            @{ Name = 'AUTO-SIGHTING: the right arrow changes the value'; Steps = 'go 797,377 900'; Settle = 500; LogRx = 'state: value 2334 OFF' }
            @{ Name = 'AUTO-SIGHTING: the left arrow changes it back'; Steps = 'go 592,377 900'; Settle = 500; LogRx = 'state: value 2334 ON' }
            @{ Name = 'AUTO-BOOST: a hover lights the row'; Steps = 'hover 400,437 700'; Log = 'focus' }
            @{ Name = 'AUTO-BOOST: the right arrow changes the value'; Steps = 'go 797,437 900'; Settle = 500; LogRx = 'state: value 2335 OFF' }
            @{ Name = 'AUTO-BOOST: the left arrow changes it back'; Steps = 'go 592,437 900'; Settle = 500; LogRx = 'state: value 2335 ON' }
            @{ Name = 'WEAPON AUTO-SWITCH: a hover lights the row'; Steps = 'hover 400,496 700'; Log = 'focus' }
            @{ Name = 'WEAPON AUTO-SWITCH: the right arrow changes the value'; Steps = 'go 797,496 900'; Settle = 500; LogRx = 'state: value 2336 ON' }
            @{ Name = 'WEAPON AUTO-SWITCH: the left arrow changes it back'; Steps = 'go 592,496 900'; Settle = 500; LogRx = 'state: value 2336 OFF' }
            @{ Name = 'INPUT DEVICE: a hover lights the row'; Steps = 'hover 400,549 700'; Log = 'focus' }
            @{ Name = 'INPUT DEVICE: the right arrow changes the value'; Steps = 'go 797,549 900'; Settle = 500; LogRx = 'state: value 2430 KEYBOARD' }
            @{ Name = 'INPUT DEVICE: the left arrow changes it back'; Steps = 'go 592,549 900'; Settle = 500; LogRx = 'state: value 2430 CONTROLLER' }
            @{ Name = 'VIBRATION: a hover lights the row'; Steps = 'hover 400,300 700'; Log = 'focus' }
            @{ Name = 'VIBRATION: the left arrow lowers the bar'; Steps = 'go 454,300 900'; Settle = 500; LogRx = @('state: value 2338 99', 'state: value 2338 x1034') }
            @{ Name = 'VIBRATION: the right arrow raises it back'; Steps = 'go 1060,300 900'; Settle = 500; LogRx = @('state: value 2338 100', 'state: value 2338 x1040') }
            @{ Name = 'VIBRATION: a click near the left end of the bar sets it'; Steps = 'go 500,300 900'; Settle = 500; LogRx = @('VIBRATION bar set to [4-6]', 'state: value 2338 5', 'mouse menu: VIBRATION bar set to 5') }
            @{ Name = 'VIBRATION: a click near the right end of the bar sets it'; Steps = 'go 1030,300 900'; Settle = 500; LogRx = @('VIBRATION bar set to 9[7-9]', 'state: value 2338 98', 'mouse menu: VIBRATION bar set to 98') }
            @{ Name = 'VIBRATION: a click in the middle goes to the nearest step'; Steps = 'go 756,300 900'; Settle = 500; LogRx = @('VIBRATION bar set to (49|50|51)', 'state: value 2338 50', 'mouse menu: VIBRATION bar set to 50') }
            @{ Name = 'INPUT DEVICE: KEYBOARD wakes the MOUSE SPEED row'; Steps = 'hover 400,549 600; go 797,549 900'; Settle = 500; LogRx = @('mouse menu: focus 2430 at \(400,549\)', 'state: value 2430 KEYBOARD') }
            @{ Name = 'MOUSE SPEED: a hover lights the row'; Steps = 'hover 400,596 700'; Log = 'focus' }
            @{ Name = 'MOUSE SPEED: the left arrow lowers the bar'; Steps = 'go 454,596 900'; Settle = 500; LogRx = 'state: value 2431 4' }
            @{ Name = 'MOUSE SPEED: the right arrow raises it back'; Steps = 'go 1060,596 900'; Settle = 500; LogRx = 'state: value 2431 5' }
            @{ Name = 'MOUSE SPEED: a click near the left end of the bar sets it'; Steps = 'go 500,596 900'; Settle = 500; LogRx = @('MOUSE SPEED bar set to step 1 ', 'state: value 2431 1', 'control options: MOUSE SPEED bar set to step 1 of 11') }
            @{ Name = 'MOUSE SPEED: a click near the right end of the bar sets it'; Steps = 'go 1030,596 900'; Settle = 500; LogRx = @('MOUSE SPEED bar set to step 11 ', 'state: value 2431 11', 'control options: MOUSE SPEED bar set to step 11 of 11') }
            @{ Name = 'MOUSE SPEED: a click in the middle goes to the nearest step'; Steps = 'go 740,596 900'; Settle = 500; LogRx = @('MOUSE SPEED bar set to step 5 ', 'state: value 2431 5', 'control options: MOUSE SPEED bar set to step 5 of 11') }
            @{ Name = 'B with changes asks to disregard them'; Steps = 'pad:backspace,wait:2'; Buttons = @('1', '2'); Shot = 'ctl_ask' }
            @{ Name = 'CANCEL keeps the screen'; Steps = 'press 731,382 1800'; Buttons = @('232F', '2331') }
            @{ Name = 'DEFAULT asks to return to default settings'; Steps = 'press 375,644 1800'; Buttons = @('6', '7'); Shot = 'ctl_default' }
            @{ Name = 'NO keeps the screen'; Steps = 'press 731,382 1800'; Buttons = @('232F', '2331') }
            @{ Name = 'DEFAULT, YES: INPUT DEVICE goes back to CONTROLLER'; Steps = 'press 375,644 1800; press 546,382 1500'; Buttons = @('232F', '2331'); Shot = 'ctl_default_yes'; LogRx = 'control options: DEFAULT answered YES'; Settle = 600 }
            @{ Name = 'OK returns to the SYSTEM menu'; Steps = 'press 197,644 500; waitbtn:2328,15'; Buttons = @('2328', '2400'); Shot = 'ctl_ok' }
        )
    }
    @{
        Name = 'SYSTEM: CONTROLLER CONFIGURATION'
        Fresh = $true   # (starts from the fresh test data: the copy is started again first, see tools\menu_suite.ps1)
        Enter = 'press 1118,605 3500; press 210,324 2500; press 340,245 3000'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'opens with the mouse'; Steps = 'wait 100'; Buttons = @('232F', '2331'); Shot = 'cc_open' }
            @{ Short = $true; Name = 'pad RB: next category'; Steps = 'pad:e,wait:1.3'; LogRx = 'state: value [0-9A-F]+ \S'; Shot = 'cc_pad_rb' }
            @{ Short = $true; Name = 'pad LB: previous category'; Steps = 'pad:q,wait:1.3'; LogRx = 'state: value [0-9A-F]+ \S' }
            @{ Name = 'category arrow right shows the next category'; Steps = 'go 469,177 1300'; Shot = 'cc_c1'; LogRx = @('mouse menu: list row 3 \(', 'state: value 232F Moves AC left while facing forward\.', 'mouse menu: controller configuration category next', 'state: value 232F Turns AC to face right\.', 'state: value 232F SIGHT') }
            @{ Name = 'category arrow right again'; Steps = 'go 469,177 1300'; Shot = 'cc_c2'; LogRx = @('mouse menu: controller configuration category next', 'state: value 232F Engages AC''s Quick Booster\.', 'state: value 232F BOOST') }
            @{ Name = 'category arrow right again (3)'; Steps = 'go 469,177 1300'; Shot = 'cc_c3'; LogRx = @('mouse menu: controller configuration category next', 'state: value 232F Uses the shoulder weapon\.', 'state: value 232F WEAPON 1') }
            @{ Name = 'category arrow left goes back'; Steps = 'go 292,177 1300'; Shot = 'cc_c4'; LogRx = @('mouse menu: list row 3 \(', 'mouse menu: controller configuration category previous', 'state: value 232F BOOST') }
            @{ Name = 'category arrow left again'; Steps = 'go 292,177 1300'; Shot = 'cc_c5'; LogRx = @('mouse menu: controller configuration category previous', 'state: value 232F Returns AC''s view to level\.', 'state: value 232F SIGHT') }
            @{ Name = 'category arrow left again (3)'; Steps = 'go 292,177 1300'; Shot = 'cc_c6'; LogRx = @('mouse menu: controller configuration category previous', 'state: value 232F Moves AC right while facing forward\.', 'state: value 232F MOVE') }
            @{ Name = 'a hover on row 3 lights it'; Steps = 'hover 400,342 700'; Shot = 'cc_h3'; NoLogRx = '(state: value |state: list |mouse menu: (list row|colour set|page dot|part picker arrow|tuning bar|VIBRATION bar|PAINT slider|page turn|controller configuration category|BRIGHTNESS bar|image grid tile)|keyboard keys:|control options:)' }
            # (DEFAULT asks first, as on CONTROL OPTIONS: until 2026-12-17 the VIDEO OPTIONS screen took this DEFAULT for its own, put the
            # video settings back to standard and kept the question from coming up)
            @{ Name = 'DEFAULT asks to return to default settings'; Steps = 'press 375,634 1800'; Buttons = @('6', '7'); Shot = 'cc_default' }
            @{ Name = 'YES resets the bindings and stays on the screen'; Steps = 'press 546,382 1800'; Buttons = @('232F', '2331'); Shot = 'cc_default_yes' }
            @{ Name = 'OK returns to CONTROL OPTIONS'; Steps = 'press 197,634 500; waitbtn:2333,15'; Buttons = @('2333', '2337'); Shot = 'cc_ok' }
        )
    }
    @{
        Name = 'SYSTEM: GAME OPTIONS'
        Enter = 'press 1118,605 3500; press 210,378 2500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'lists BRIGHTNESS MUSIC SOUND EFFECTS VOICE'; Steps = 'wait 100'; Shot = 'go_open'; Buttons = @('232F', '2331', '2332', '233D', '233E', '233F') }
            @{ Name = 'the wheel, with the pointer on no row, moves down two rows, one for each notch'; Steps = 'hover 1180,60 600; pad:w,wait:0.8; pad:s,wait:0.8; wheel -2 1200'; Show = $true; LogRx = '(?s)state: menu focus (\w+) .*state: menu focus (?!\1)(\w+) .*state: menu focus (?!\1|\2)\w+ ' }
            @{ Name = 'the wheel moves back up'; Steps = 'wheel 2 1200'; State = @{ focus = '232F' } }
            @{ Name = 'BRIGHTNESS: a hover lights the row'; Steps = 'hover 500,200 600'; Log = 'focus' }
            @{ Name = 'BRIGHTNESS: the left arrow lowers the bar'; Steps = 'go 420,200 900'; Settle = 500; LogRx = 'state: value 2332 x741' }
            @{ Name = 'BRIGHTNESS: the right arrow raises it back'; Steps = 'go 1074,200 900'; Settle = 500; LogRx = 'state: value 2332 x748' }
            @{ Name = 'BRIGHTNESS: a click on the bar near the left end sets it'; Steps = 'go 460,200 900'; Settle = 500; LogRx = @('BRIGHTNESS bar set to [2-4]', 'mouse menu: BRIGHTNESS bar set to 3') }
            @{ Name = 'BRIGHTNESS: a click at the far right of the bar sets it'; Steps = 'go 1050,200 900'; Settle = 500; LogRx = @('BRIGHTNESS bar set to (99|100)', 'mouse menu: BRIGHTNESS bar set to 100') }
            @{ Name = 'BRIGHTNESS: a click in the middle of the bar sets it there (the other bars are measured against a normal brightness)'; Steps = 'go 755,200 900'; Settle = 500; LogRx = @('BRIGHTNESS bar set to 5[0-3]', 'mouse menu: BRIGHTNESS bar set to 52') }
            @{ Name = 'MUSIC: a hover lights the row'; Steps = 'hover 500,277 600'; Log = 'focus' }
            @{ Name = 'MUSIC: the left arrow lowers the bar'; Steps = 'go 420,277 900'; Settle = 500; LogRx = @('state: value 233D 99', 'state: value 233D x1048') }
            @{ Name = 'MUSIC: the right arrow raises it back'; Steps = 'go 1074,277 900'; Settle = 500; LogRx = @('state: value 233D 100', 'state: value 233D x1056') }
            @{ Name = 'MUSIC: a click on the bar near the left end sets it'; Steps = 'go 460,277 900'; Settle = 500; LogRx = @('MUSIC bar set to [2-4]', 'state: value 233D 4') }
            @{ Name = 'MUSIC: a click at the far right of the bar sets it'; Steps = 'go 1050,277 900'; Settle = 500; LogRx = @('MUSIC bar set to (79|80)', 'state: value 233D 100') }
            @{ Name = 'SOUND EFFECTS: a hover lights the row'; Steps = 'hover 500,333 600'; Log = 'focus' }
            @{ Name = 'SOUND EFFECTS: the left arrow lowers the bar'; Steps = 'go 420,333 900'; Settle = 500; LogRx = @('state: value 233E 99', 'state: value 233E x1048') }
            @{ Name = 'SOUND EFFECTS: the right arrow raises it back'; Steps = 'go 1074,333 900'; Settle = 500; LogRx = @('state: value 233E 100', 'state: value 233E x1056') }
            @{ Name = 'SOUND EFFECTS: a click on the bar near the left end sets it'; Steps = 'go 460,333 900'; Settle = 500; LogRx = @('SOUND EFFECTS bar set to [2-4]', 'state: value 233E 4') }
            @{ Name = 'SOUND EFFECTS: a click at the far right of the bar sets it'; Steps = 'go 1050,333 900'; Settle = 500; LogRx = @('SOUND EFFECTS bar set to (79|80)', 'state: value 233E 100') }
            @{ Name = 'VOICE: a hover lights the row'; Steps = 'hover 500,391 600'; Log = 'focus' }
            @{ Name = 'VOICE: the left arrow lowers the bar'; Steps = 'go 420,391 900'; Settle = 500; LogRx = @('state: value 233F 99', 'state: value 233F x1048') }
            @{ Name = 'VOICE: the right arrow raises it back'; Steps = 'go 1074,391 900'; Settle = 500; LogRx = @('state: value 233F 100', 'state: value 233F x1056') }
            @{ Name = 'VOICE: a click on the bar near the left end sets it'; Steps = 'go 460,391 900'; Settle = 500; LogRx = @('VOICE bar set to [2-4]', 'state: value 233F 4') }
            @{ Name = 'VOICE: a click at the far right of the bar sets it'; Steps = 'go 1050,391 900'; Settle = 500; LogRx = @('VOICE bar set to (79|80)', 'state: value 233F 100') }
            @{ Name = 'B asks to disregard the changes'; Steps = 'pad:backspace,wait:2'; Buttons = @('1', '2'); Shot = 'go_ask' }
            @{ Name = 'CANCEL keeps the screen'; Steps = 'press 731,382 1800'; Buttons = @('232F', '2331') }
            @{ Name = 'B and OK discard the changes and leave'; Steps = 'pad:backspace,wait:2; press 546,382 500; waitbtn:2328,15'; Buttons = @('2328', '2400'); Shot = 'go_discarded' }
            @{ Name = 'GAME OPTIONS again'; Steps = 'press 210,378 2500'; Shot = 'go_again'; Buttons = @('232F', '2331', '2332', '233D', '233E', '233F'); State = @{ top_vtable = '82049030' } }
            @{ Name = 'DEFAULT asks to return to default settings'; Steps = 'press 375,610 1800'; Buttons = @('6', '7'); Shot = 'go_def' }
            @{ Name = 'NO keeps the screen'; Steps = 'press 731,382 1800'; Buttons = @('232F', '2331') }
            @{ Name = 'OK leaves for the SYSTEM menu'; Steps = 'press 197,610 500; waitbtn:2328,15'; Buttons = @('2328', '2400'); Shot = 'go_ok' }
        )
    }
    @{
        Name = 'SYSTEM: VIDEO OPTIONS'
        Enter = 'press 1118,605 3500; press 210,432 2500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'lists its rows'; Steps = 'wait 100'; Shot = 'vo_open'; Show = $true; Buttons = @('232F', '2331', '2410', '2411', '2412', '2413', '2414', '2415', '2416', '2417', '2418', '2419', '241A') }
            @{ Name = 'DISPLAY MODE: a hover lights the row'; Steps = 'hover 400,215 700; hover 400,177 700'; LogRx = 'mouse menu: focus 2410 at \(400,177\)' }
            # (DISPLAY MODE takes effect at once: its right arrow makes the copy BORDERLESS, covering the screen, so the left arrow puts
            # WINDOWED back in the same case, straight away)
            @{ Name = 'DISPLAY MODE: the right arrow changes the value, and the left arrow puts WINDOWED back at once'; Steps = 'go 793,177 900; go 520,177 900'; LogRx = '(?ms)state: value 2410 (?!WINDOWED)[A-Z].*state: value 2410 WINDOWED\s*$' }
            @{ Name = 'RESOLUTION: a hover lights the row'; Steps = 'hover 400,215 700'; Log = 'focus' }
            @{ Name = 'RESOLUTION: the right arrow changes the value'; Steps = 'go 793,215 1100'; Settle = 600; LogRx = @('state: value 2411 1280 X 720', 'state: video help row 1 shows ''Size of the window, and the resolution F') }
            @{ Name = 'RESOLUTION: the left arrow changes it back'; Steps = 'go 520,215 1100'; Settle = 600; LogRx = 'state: value 2411 AUTO \(1280X720\)' }
            @{ Name = 'ASPECT RATIO: a hover lights the row'; Steps = 'hover 400,253 700'; Log = 'focus' }
            @{ Name = 'ASPECT RATIO: the right arrow changes the value'; Steps = 'go 793,253 1100'; Settle = 600; LogRx = @('state: value 2412 AUTO \(21:9\)', 'state: video help row 2 shows ''Shape of the picture during missions\. AU') }
            @{ Name = 'ASPECT RATIO: the left arrow changes it back'; Steps = 'go 520,253 1100'; Settle = 600; LogRx = 'state: value 2412 16:9' }
            @{ Name = 'FIELD OF VIEW: a hover lights the row'; Steps = 'hover 400,291 700'; Log = 'focus' }
            @{ Name = 'FIELD OF VIEW: the right arrow changes the value'; Steps = 'go 793,291 1100'; Settle = 600; LogRx = @('state: value 2413 110', 'state: video help row 3 shows ''How much the camera sees during missions') }
            @{ Name = 'FIELD OF VIEW: the left arrow changes it back'; Steps = 'go 520,291 1100'; Settle = 600; LogRx = 'state: value 2413 GAME DEFAULT' }
            @{ Name = 'RENDER SCALE: a hover lights the row'; Steps = 'hover 400,329 700'; Log = 'focus' }
            @{ Name = 'RENDER SCALE: the right arrow changes the value'; Steps = 'go 793,329 1100'; Settle = 600; LogRx = @('state: value 2414 2X \(1440P\)', 'state: video help row 4 shows ''Sharper picture, but needs a faster grap') }
            @{ Name = 'RENDER SCALE: the left arrow changes it back'; Steps = 'go 520,329 1100'; Settle = 600; LogRx = 'state: value 2414 1X \(720P\)' }
            @{ Name = 'ANTI-ALIASING: a hover lights the row'; Steps = 'hover 400,367 700'; Log = 'focus' }
            @{ Name = 'ANTI-ALIASING: the right arrow changes the value'; Steps = 'go 793,367 1100'; Settle = 600; LogRx = @('state: value 2415 FXAA', 'state: video help row 5 shows ''Smooths jagged edges in the finished pic') }
            @{ Name = 'ANTI-ALIASING: the left arrow changes it back'; Steps = 'go 520,367 1100'; Settle = 600; LogRx = 'state: value 2415 OFF' }
            @{ Name = 'TEXTURE FILTERING: a hover lights the row'; Steps = 'hover 400,405 700'; Log = 'focus' }
            @{ Name = 'TEXTURE FILTERING: the right arrow changes the value'; Steps = 'go 793,405 1100'; Settle = 600; LogRx = @('state: value 2416 8X', 'state: video help row 6 shows ''Anisotropic filtering: keeps surfaces sh') }
            @{ Name = 'TEXTURE FILTERING: the left arrow changes it back'; Steps = 'go 520,405 1100'; Settle = 600; LogRx = 'state: value 2416 4X' }
            @{ Name = 'VSYNC: a hover lights the row'; Steps = 'hover 400,443 700'; Log = 'focus' }
            @{ Name = 'VSYNC: the right arrow changes the value'; Steps = 'go 793,443 1100'; Settle = 600; LogRx = @('state: value 2417 OFF', 'state: video help row 7 shows ''Waits for the display before showing eac') }
            @{ Name = 'VSYNC: the left arrow changes it back'; Steps = 'go 520,443 1100'; Settle = 600; LogRx = 'state: value 2417 ON' }
            @{ Name = 'FRAME RATE: a hover lights the row'; Steps = 'hover 400,481 700'; Log = 'focus' }
            @{ Name = 'FRAME RATE: the right arrow changes the value'; Steps = 'go 793,481 1100'; Settle = 600; LogRx = @('state: value 2418 90', 'state: video help row 8 shows ''Frames per second in missions\. Higher is') }
            @{ Name = 'FRAME RATE: the left arrow changes it back'; Steps = 'go 520,481 1100'; Settle = 600; LogRx = 'state: value 2418 60 \(ORIGINAL\)' }
            @{ Name = 'VARIABLE REFRESH: a hover lights the row'; Steps = 'hover 400,519 700'; Log = 'focus' }
            @{ Name = 'VARIABLE REFRESH: the right arrow changes the value'; Steps = 'go 793,519 1100'; Settle = 600; LogRx = @('state: value 2419 OFF', 'state: video help row 9 shows ''Lets a G-SYNC or FreeSync display follow') }
            @{ Name = 'VARIABLE REFRESH: the left arrow changes it back'; Steps = 'go 520,519 1100'; Settle = 600; LogRx = 'state: value 2419 ON' }
            @{ Name = 'PERFORMANCE OVERLAY: a hover lights the row'; Steps = 'hover 400,557 700'; Log = 'focus' }
            @{ Name = 'PERFORMANCE OVERLAY: the right arrow changes the value'; Steps = 'go 793,557 1100'; Settle = 600; LogRx = @('state: value 241A FPS', 'state: video help row 10 shows ''Shows the frame rate in the top-left cor') }
            @{ Name = 'PERFORMANCE OVERLAY: the left arrow changes it back'; Steps = 'go 520,557 1100'; Settle = 600; LogRx = 'state: value 241A OFF' }
            @{ Name = 'B with nothing changed leaves'; Steps = 'pad:backspace,wait:2'; Shot = 'vo_b'; Buttons = @('2328', '2400') }
            @{ Name = 'VIDEO OPTIONS again'; Steps = 'press 210,432 2500'; Shot = 'vo_again'; Log = 'video options: opened'; Buttons = @('232F', '2331', '2410', '2411', '2412', '2413', '2414', '2415', '2416', '2417', '2418', '2419', '241A') }
            @{ Name = 'a change, then B asks to disregard it'; Steps = 'focus 400,443 700; pad:d,wait:1.1; pad:backspace,wait:2'; Buttons = @('1', '2'); Shot = 'vo_ask' }
            # (VSYNC is off now, and the menus run at hundreds of frames a second: a press acted up to 13 times, 2026-12-20)
            @{ Name = 'VSYNC off: one press of Left on the question is one step'; Steps = 'pad:a,wait:0.6'; State = @{ focus = '1' }; LogRx = 'state: menu focus 1 '; NoLogRx = '(?s)state: menu focus.*state: menu focus' }
            @{ Name = 'VSYNC off: and one press of Right is one step back'; Steps = 'pad:d,wait:0.6'; State = @{ focus = '2' }; LogRx = 'state: menu focus 2 '; NoLogRx = '(?s)state: menu focus.*state: menu focus' }
            @{ Name = 'CANCEL keeps the screen'; Steps = 'press 731,382 1800'; Shot = 'vo_cancel'; TopOpen = $true }
            @{ Name = 'VSYNC off: Down held for a second goes on at its usual pace (12 to 30 rows)'; Steps = 'pad:hold:s:1000,wait:0.8'; LogRx = '(?s)(?:state: menu focus(?:(?!state: menu focus).)*){12}'; NoLogRx = '(?s)(?:state: menu focus(?:(?!state: menu focus).)*){31}' }
            @{ Name = 'B and OK discard the change and leave'; Steps = 'pad:backspace,wait:2; press 546,382 500; waitbtn:2328,15'; Buttons = @('2328', '2400'); Shot = 'vo_discard' }
            @{ Name = 'VIDEO OPTIONS again (2)'; Steps = 'press 210,432 2500'; Shot = 'vo_again2'; Log = 'video options: opened'; Buttons = @('232F', '2331', '2410', '2411', '2412', '2413', '2414', '2415', '2416', '2417', '2418', '2419', '241A') }
            @{ Name = 'DEFAULT is pressed'; Steps = 'press 375,682 1800'; Shot = 'vo_default'; Show = $true; LogRx = @('state: value 2331 BORDERLESS', 'state: value 2331 AUTO \(') }
            @{ Name = 'OK leaves for the SYSTEM menu'; Steps = 'press 197,682 500; waitbtn:2328,15'; Buttons = @('2328', '2400'); Shot = 'vo_ok' }
            # (OK applied the defaults: DISPLAY MODE BORDERLESS and RESOLUTION AUTO, the screen's size. The copy is put back to WINDOWED,
            # kept with OK, then started again, so it comes back at its own 1152x648 in the test layout: the menu has no 1152x648, and
            # AUTO in a window is 1280x720)
            @{ Name = 'VIDEO OPTIONS again (3)'; Steps = 'press 210,432 2500'; Buttons = @('2410') }
            @{ Name = 'DISPLAY MODE back to WINDOWED'; Steps = 'focus 400,177 700; pad:a,wait:2'; LogRx = '(?m)state: value 2410 WINDOWED\s*$' }
            @{ Name = 'OK keeps it and leaves for the SYSTEM menu'; Steps = 'press 197,682 500; waitbtn:2328,40'; Buttons = @('2328', '2400') }
            @{ Name = 'the copy is started again, back at its own size and place'; Steps = 'restart'; Buttons = @('BC2') }
        )
    }
    @{
        Name = 'SYSTEM: KEYBOARD CONFIGURATION'
        Fresh = $true   # (starts from the fresh test data: the copy is started again first, see tools\menu_suite.ps1)
        Enter = 'press 1118,605 3500; press 210,324 2500; press 955,245 3000'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'opens with the mouse'; Steps = 'wait 100'; Buttons = @('232F', '2331', '2441', '2445'); Shot = 'kc_open' }
            @{ Name = 'every row takes the focus on hover'; HoverAll = $true }
            @{ Name = 'category arrow right shows the next group'; Steps = 'go 469,177 1300'; Shot = 'kc_c1'; Log = 'keyboard keys: group CAMERA: Mouse Look = OFF; Right Stick Up = UP; Right Stick Down = DOWN; Right Stick Left = LEFT; Right Stick Right = RIGHT; R3: Reset View = V / MMB;'; LogRx = @('mouse menu: focus 0 at \(469,177\)', 'mouse menu: controller configuration category next') }
            @{ Name = 'category arrow right again'; Steps = 'go 469,177 1300'; Shot = 'kc_c2'; Log = 'keyboard keys: group BUTTONS: A: Right Weapon = RMB / ENTER; B: Shoulder Weapon = R / BKSP; X: Left Weapon = LMB; Y: Over Boost = X;'; LogRx = @('mouse menu: focus 0 at \(469,177\)', 'mouse menu: controller configuration category next') }
            @{ Name = 'category arrow right again (3)'; Steps = 'go 469,177 1300'; Shot = 'kc_c3'; Log = 'keyboard keys: group TRIGGERS: LT: Boost = SPACE; RT: Quick Boost = C; LB: Switch Left Wpn = Q; RB: Switch Right Wpn = E;'; LogRx = @('mouse menu: focus 0 at \(469,177\)', 'mouse menu: controller configuration category next') }
            @{ Name = 'category arrow left goes back'; Steps = 'go 292,177 1300'; Shot = 'kc_c4'; Log = 'keyboard keys: group BUTTONS: A: Right Weapon = RMB / ENTER; B: Shoulder Weapon = R / BKSP; X: Left Weapon = LMB; Y: Over Boost = X;'; LogRx = @('mouse menu: focus 0 at \(292,177\)', 'mouse menu: controller configuration category previous') }
            @{ Name = 'category arrow left again'; Steps = 'go 292,177 1300'; Shot = 'kc_c5'; Log = 'keyboard keys: group CAMERA: Mouse Look = OFF; Right Stick Up = UP; Right Stick Down = DOWN; Right Stick Left = LEFT; Right Stick Right = RIGHT; R3: Reset View = V / MMB;'; LogRx = @('mouse menu: focus 0 at \(292,177\)', 'mouse menu: controller configuration category previous') }
            @{ Name = 'category arrow left again (3)'; Steps = 'go 292,177 1300'; Shot = 'kc_c6'; Log = 'keyboard keys: group MOVE: Left Stick Up = W; Left Stick Down = S; Left Stick Left = A; Left Stick Right = D; L3: Lock On Target = F;'; LogRx = @('mouse menu: focus 0 at \(292,177\)', 'mouse menu: controller configuration category previous') }
            @{ Name = 'DEFAULT puts the standard keys back and stays'; Steps = 'press 375,634 1800'; Shot = 'kc_default'; Buttons = @('232F', '2331', '2441') }
            @{ Name = 'OK returns to CONTROL OPTIONS'; Steps = 'press 197,634 500; waitbtn:2333,15'; Buttons = @('2333', '2337'); Shot = 'kc_ok' }
        )
    }
    @{
        Name = 'SYSTEM: KEYBOARD CONFIGURATION key change'
        Fresh = $true   # (starts from the fresh test data: the copy is started again first, see tools\menu_suite.ps1)
        Enter = 'press 1118,605 3500; press 210,324 2500; press 955,245 3000'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'a click on a row asks for a key'; Steps = 'go 400,232 1500'; Log = 'click on 2441'; LogRx = 'group MOVE: Left Stick Up = PRESS A KEY;' }
            @{ Name = 'B cancels it, not the screen'; Steps = 'pad:backspace,wait:1.5'; LogRx = 'group MOVE: Left Stick Up = W;'; Buttons = @('232F', '2331', '2441') }
        )
    }
    @{
        Name = 'SYSTEM: REGULATIONS'
        Fresh = $true   # (starts from the fresh test data: the copy is started again first, see tools\menu_suite.ps1)
        Enter = 'press 1118,605 3500; press 210,487 2500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'opens'; Steps = 'wait 100'; Shot = 'rg_open'; State = @{ focus = '232D' }; Buttons = @('232D', '232F', '2331') }
            @{ Name = 'the right arrow shows another regulation version'; Steps = 'go 793,201 1200'; Settle = 600; Shot = 'rg_r'; LogRx = @('state: value 232D Ver 1\.00x', 'state: value 232D This is the default Regulations File\.') }
            @{ Name = 'and its description'; Steps = 'wait 100'; Shot = 'rg_r2'; NoLogRx = '(state: value |state: list |mouse menu: (list row|colour set|page dot|part picker arrow|tuning bar|VIBRATION bar|PAINT slider|page turn|controller configuration category|BRIGHTNESS bar|image grid tile)|keyboard keys:|control options:)' }
            @{ Name = 'the left arrow goes back'; Steps = 'go 520,201 1200'; Settle = 600; Shot = 'rg_l'; LogRx = @('state: value 232D Ver 1\.60x', 'state: value 232D This Regulations File is an update of 1\.') }
            @{ Name = 'DEFAULT asks to go back to the default version'; Steps = 'press 375,610 1800'; Shot = 'rg_def'; Show = $true; Buttons = @('6', '7'); State = @{ focus = '6' } }
        )
    }
    @{
        Name = 'SYSTEM: SAVE GAME'
        Fresh = $true   # (starts from the fresh test data: the copy is started again first, see tools\menu_suite.ps1)
        Enter = 'press 1118,605 3500; press 210,162 2500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'lists the slots'; Steps = 'wait 100'; Shot = 'sv_open'; State = @{ top_vtable = '82041F10'; focus = '23F0' } }
            @{ Name = 'hover slot 2 lights it'; Steps = 'hover 630,398 800'; Shot = 'sv_h2'; LogRx = @('mouse menu: list row 1 \(', 'state: list 23F0 row 1') }
            @{ Name = 'hover slot 3 lights it'; Steps = 'hover 630,565 800'; Shot = 'sv_h3'; LogRx = @('mouse menu: list row 2 \(', 'state: list 23F0 row 2') }
            @{ Name = 'hover slot 1 lights it'; Steps = 'hover 630,231 800'; Shot = 'sv_h1'; LogRx = @('mouse menu: list row 0 \(', 'state: list 23F0 row 0') }
            @{ Name = 'the wheel scrolls the slots'; Steps = 'wheel -3 900'; Shot = 'sv_wheel'; LogRx = @('wheel scrolls the view: first row 3 of 30', 'state: list 23F0 row 3') }
            @{ Name = 'a click on an empty slot (5) asks before saving'; Steps = 'go 630,398 2000'; Shot = 'sv_click'; Show = $true; LogRx = 'state: list 23F0 row 4'; Buttons = @('1', '2'); State = @{ focus = '1' } }
            @{ Name = 'B or NO cancels (nothing is saved)'; Steps = 'pad:backspace,wait:2'; Shot = 'sv_cancel'; Show = $true; State = @{ top_vtable = '82041F10'; focus = '23F0' }; Missing = 'GAMEDAT0004' }
        )
    }
    @{
        Name = 'SYSTEM: LOAD GAME'
        Fresh = $true   # (starts from the fresh test data: the copy is started again first, see tools\menu_suite.ps1)
        Enter = 'press 1118,605 3500; press 210,216 2500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'lists the slots'; Steps = 'wait 100'; Shot = 'ld_open'; State = @{ top_vtable = '82041F10'; focus = '23F0' } }
            @{ Name = 'hover slot 2 lights it'; Steps = 'hover 630,398 800'; Shot = 'ld_h2'; LogRx = @('mouse menu: list row 1 \(', 'state: list 23F0 row 1') }
            @{ Name = 'the wheel scrolls the slots'; Steps = 'wheel -3 900'; Shot = 'ld_wheel'; LogRx = @('wheel scrolls the view: first row 3 of 30', 'state: list 23F0 row 4') }
            @{ Name = 'a click on slot 1 asks before loading'; Steps = 'wheel 3 900; hover 630,231 600; go 630,231 2000'; Shot = 'ld_click'; Show = $true; LogRx = 'state: list 23F0 row 0'; Buttons = @('1', '2'); State = @{ focus = '1' } }
            @{ Name = 'B or NO cancels'; Steps = 'pad:backspace,wait:2'; Shot = 'ld_cancel'; Show = $true; State = @{ top_vtable = '82041F10'; focus = '23F0' }; NoLog = 'movie open' }
        )
    }
    @{
        Name = 'SYSTEM: DELETE GAME'
        Fresh = $true   # (starts from the fresh test data: the copy is started again first, see tools\menu_suite.ps1)
        Enter = 'press 1118,605 3500; press 210,270 2500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'lists the slots'; Steps = 'wait 100'; Shot = 'dl_open'; State = @{ top_vtable = '82041F10'; focus = '23F0' } }
            @{ Name = 'hover slot 2 lights it'; Steps = 'hover 630,398 800'; Shot = 'dl_h2'; LogRx = @('mouse menu: list row 1 \(', 'state: list 23F0 row 1') }
            @{ Name = 'a click on slot 1 asks before deleting'; Steps = 'hover 630,231 600; go 630,231 2000'; Shot = 'dl_click'; Show = $true; LogRx = 'state: list 23F0 row 0'; Buttons = @('1', '2'); State = @{ focus = '1' } }
            @{ Name = 'B or NO cancels (nothing is deleted)'; Steps = 'pad:backspace,wait:2'; Shot = 'dl_cancel'; Show = $true; State = @{ top_vtable = '82041F10'; focus = '23F0' }; Exists = 'GAMEDAT0000' }
        )
    }
    @{
        Name = 'ACSIS assembly: every row and picker, asserted'
        Enter = 'press 1119,424 3500; press 180,234 3500'
        EnterState = @{ garage_page = 0 }
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'BASE HEAD: a hover focuses the row (3E8)'; Steps = 'hover 150,176 800'; State = @{ garage_focus = '3E8' } }
            @{ Name = 'BASE HEAD: picker arrow right shows another part'; Steps = 'go 694,538 1300'; Settle = 600; LogRx = 'mouse menu: part picker arrow right' }
            @{ Name = 'BASE HEAD: picker arrow left shows the first part again'; Steps = 'go 400,538 1300'; Settle = 600; LogRx = 'mouse menu: part picker arrow left' }
            @{ Name = 'BASE CORE: a hover focuses the row (3E9)'; Steps = 'hover 150,227 800'; State = @{ garage_focus = '3E9' } }
            @{ Name = 'BASE CORE: picker arrow right shows another part'; Steps = 'go 694,538 1300'; Settle = 600; LogRx = 'mouse menu: part picker arrow right' }
            @{ Name = 'BASE CORE: picker arrow left shows the first part again'; Steps = 'go 400,538 1300'; Settle = 600; LogRx = 'mouse menu: part picker arrow left' }
            @{ Name = 'BASE ARMS: a hover focuses the row (3EA)'; Steps = 'hover 150,278 800'; State = @{ garage_focus = '3EA' } }
            @{ Name = 'BASE ARMS: picker arrow right shows another part'; Steps = 'go 694,538 1300'; Settle = 600; LogRx = 'mouse menu: part picker arrow right' }
            @{ Name = 'BASE ARMS: picker arrow left shows the first part again'; Steps = 'go 400,538 1300'; Settle = 600; LogRx = 'mouse menu: part picker arrow left' }
            @{ Name = 'BASE LEGS: a hover focuses the row (3EB)'; Steps = 'hover 150,329 800'; State = @{ garage_focus = '3EB' } }
            @{ Name = 'BASE LEGS: picker arrow right shows another part'; Steps = 'go 694,538 1300'; Settle = 600; LogRx = 'mouse menu: part picker arrow right' }
            @{ Name = 'BASE LEGS: picker arrow left shows the first part again'; Steps = 'go 400,538 1300'; Settle = 600; LogRx = 'mouse menu: part picker arrow left' }
            @{ Name = 'BASE FCS: a hover focuses the row (3EC)'; Steps = 'hover 150,380 800'; State = @{ garage_focus = '3EC' } }
            @{ Name = 'BASE FCS: picker arrow right shows another part'; Steps = 'go 694,538 1300'; Settle = 600; LogRx = 'mouse menu: part picker arrow right' }
            @{ Name = 'BASE FCS: picker arrow left shows the first part again'; Steps = 'go 400,538 1300'; Settle = 600; LogRx = 'mouse menu: part picker arrow left' }
            @{ Name = 'BASE GENERATOR: a hover focuses the row (3ED)'; Steps = 'hover 150,431 800'; State = @{ garage_focus = '3ED' } }
            @{ Name = 'BASE GENERATOR: picker arrow right shows another part'; Steps = 'go 694,538 1300'; Settle = 600; LogRx = 'mouse menu: part picker arrow right' }
            @{ Name = 'BASE GENERATOR: picker arrow left shows the first part again'; Steps = 'go 400,538 1300'; Settle = 600; LogRx = 'mouse menu: part picker arrow left' }
            @{ Name = 'page dot BOOSTER changes the page name'; Steps = 'go 435,129 1300'; State = @{ garage_page = 1 }; Settle = 700; LogRx = @('mouse menu: page turn 0 -> 1:', 'mouse menu: page dot 1') }
            @{ Name = 'BOOSTER MAIN: a hover focuses the row (3EE)'; Steps = 'hover 150,176 800'; State = @{ garage_focus = '3EE' } }
            @{ Name = 'BOOSTER MAIN: picker arrow right shows another part'; Steps = 'go 694,538 1300'; Settle = 600; LogRx = 'mouse menu: part picker arrow right' }
            @{ Name = 'BOOSTER MAIN: picker arrow left shows the first part again'; Steps = 'go 400,538 1300'; Settle = 600; LogRx = 'mouse menu: part picker arrow left' }
            @{ Name = 'BOOSTER BACK: a hover focuses the row (3EF)'; Steps = 'hover 150,227 800'; State = @{ garage_focus = '3EF' } }
            @{ Name = 'BOOSTER BACK: picker arrow right shows another part'; Steps = 'go 694,538 1300'; Settle = 600; LogRx = 'mouse menu: part picker arrow right' }
            @{ Name = 'BOOSTER BACK: picker arrow left shows the first part again'; Steps = 'go 400,538 1300'; Settle = 600; LogRx = 'mouse menu: part picker arrow left' }
            @{ Name = 'BOOSTER SIDE: a hover focuses the row (3F0)'; Steps = 'hover 150,278 800'; State = @{ garage_focus = '3F0' } }
            @{ Name = 'BOOSTER SIDE: picker arrow right shows another part'; Steps = 'go 694,538 1300'; Settle = 600; LogRx = 'mouse menu: part picker arrow right' }
            @{ Name = 'BOOSTER SIDE: picker arrow left shows the first part again'; Steps = 'go 400,538 1300'; Settle = 600; LogRx = 'mouse menu: part picker arrow left' }
            @{ Name = 'BOOSTER OVER: a hover focuses the row (3F1)'; Steps = 'hover 150,329 800'; State = @{ garage_focus = '3F1' } }
            @{ Name = 'BOOSTER OVER: picker arrow right shows another part'; Steps = 'go 694,538 1300'; Settle = 600; LogRx = 'mouse menu: part picker arrow right' }
            @{ Name = 'BOOSTER OVER: picker arrow left shows the first part again'; Steps = 'go 400,538 1300'; Settle = 600; LogRx = 'mouse menu: part picker arrow left' }
            @{ Name = 'page dot WEAPON changes the page name'; Steps = 'go 498,129 1300'; State = @{ garage_page = 2 }; Settle = 700; LogRx = @('mouse menu: page turn 1 -> 2:', 'mouse menu: page dot 2') }
            @{ Name = 'WEAPON R ARM: a hover focuses the row (3F2)'; Steps = 'hover 150,176 800'; State = @{ garage_focus = '3F2' } }
            @{ Name = 'WEAPON R ARM: picker arrow right is taken'; Steps = 'go 694,538 1300'; Log = 'part picker arrow right' }
            @{ Name = 'WEAPON R ARM: picker arrow left is taken'; Steps = 'go 400,538 1300'; Log = 'part picker arrow left' }
            @{ Name = 'WEAPON L ARM: a hover focuses the row (3F3)'; Steps = 'hover 150,227 800'; State = @{ garage_focus = '3F3' } }
            @{ Name = 'WEAPON L ARM: picker arrow right is taken'; Steps = 'go 694,538 1300'; Log = 'part picker arrow right' }
            @{ Name = 'WEAPON L ARM: picker arrow left is taken'; Steps = 'go 400,538 1300'; Log = 'part picker arrow left' }
            @{ Name = 'WEAPON R BACK: a hover focuses the row (3F4)'; Steps = 'hover 150,278 800'; State = @{ garage_focus = '3F4' } }
            @{ Name = 'WEAPON R BACK: picker arrow right is taken'; Steps = 'go 694,538 1300'; Log = 'part picker arrow right' }
            @{ Name = 'WEAPON R BACK: picker arrow left is taken'; Steps = 'go 400,538 1300'; Log = 'part picker arrow left' }
            @{ Name = 'WEAPON L BACK: a hover focuses the row (3F5)'; Steps = 'hover 150,329 800'; State = @{ garage_focus = '3F5' } }
            @{ Name = 'WEAPON L BACK: picker arrow right is taken'; Steps = 'go 694,538 1300'; Log = 'part picker arrow right' }
            @{ Name = 'WEAPON L BACK: picker arrow left is taken'; Steps = 'go 400,538 1300'; Log = 'part picker arrow left' }
            @{ Name = 'WEAPON SHOULDER: a hover focuses the row (3F6)'; Steps = 'hover 150,380 800'; State = @{ garage_focus = '3F6' } }
            @{ Name = 'WEAPON SHOULDER: picker arrow right is taken'; Steps = 'go 694,538 1300'; Log = 'part picker arrow right' }
            @{ Name = 'WEAPON SHOULDER: picker arrow left is taken'; Steps = 'go 400,538 1300'; Log = 'part picker arrow left' }
            @{ Name = 'WEAPON R HANGAR: a hover focuses the row (3F7)'; Steps = 'hover 150,431 800'; State = @{ garage_focus = '3F7' } }
            @{ Name = 'WEAPON R HANGAR: picker arrow right is taken'; Steps = 'go 694,538 1300'; Log = 'part picker arrow right' }
            @{ Name = 'WEAPON R HANGAR: picker arrow left is taken'; Steps = 'go 400,538 1300'; Log = 'part picker arrow left' }
            @{ Name = 'WEAPON L HANGAR: a hover focuses the row (3F8)'; Steps = 'hover 150,482 800'; State = @{ garage_focus = '3F8' } }
            @{ Name = 'WEAPON L HANGAR: picker arrow right is taken'; Steps = 'go 694,538 1300'; Log = 'part picker arrow right' }
            @{ Name = 'WEAPON L HANGAR: picker arrow left is taken'; Steps = 'go 400,538 1300'; Log = 'part picker arrow left' }
            @{ Name = 'page dot STABILIZER changes the page name'; Steps = 'go 561,129 1300'; State = @{ garage_page = 3 }; Settle = 700; LogRx = @('mouse menu: page turn 2 -> 3:', 'mouse menu: page dot 3') }
            @{ Name = 'page dot TUNE changes the page name'; Steps = 'go 624,129 1300'; State = @{ garage_page = 4 }; Settle = 700; LogRx = @('mouse menu: page turn 3 -> 4:', 'mouse menu: page dot 4') }
            @{ Name = 'page dot FINISH changes the page name'; Steps = 'go 687,129 1300'; State = @{ garage_page = 5 }; Settle = 700; LogRx = @('mouse menu: page turn 4 -> 5:', 'mouse menu: page dot 5') }
            @{ Name = 'FINISH: hover the first button'; Steps = 'hover 200,197 800'; State = @{ garage_focus = '41B' }; Shot = 'fin_h1' }
            @{ Name = 'FINISH: hover the second button'; Steps = 'hover 200,249 800'; State = @{ garage_focus = '41C' }; Shot = 'fin_h2' }
            @{ Name = 'FINISH: a click on the first button asks (YES, NO, CANCEL)'; Steps = 'go 200,197 2000'; Shot = 'fin_c1'; Show = $true; LogRx = 'mouse menu: pressed 41B directly'; Buttons = @('6', '7', '2') }
            @{ Name = 'FINISH: B closes the question'; Steps = 'pad:backspace,wait:2'; Shot = 'fin_b'; Show = $true; Buttons = @('41B', '41C'); ButtonsNot = @('6'); State = @{ garage_page = '5'; garage_focus = '41B' } }
        )
    }
    @{
        Name = 'SCHEMATICS list: rows and views, asserted'
        Enter = 'press 1119,262 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'hover row 1 selects it'; Steps = 'hover 600,295 800'; LogRx = 'mouse menu: list row 0 \(' }
            @{ Name = 'hover row 2 selects it'; Steps = 'hover 600,357 800'; LogRx = 'mouse menu: list row 1 \(' }
            @{ Name = 'hover row 3 selects it'; Steps = 'hover 600,419 800'; LogRx = 'mouse menu: list row 2 \(' }
            @{ Name = 'hover row 4 selects it'; Steps = 'hover 600,481 800'; LogRx = 'mouse menu: list row 3 \(' }
            @{ Name = 'hover row 5 selects it'; Steps = 'hover 600,543 800'; LogRx = 'mouse menu: list row 4 \(' }
            @{ Name = 'the wheel scrolls the list'; Steps = 'wheel -3 900'; Shot = 'sl_wheel'; LogRx = 'mouse menu: list row 4 \(' }
            @{ Name = 'the wheel scrolls it back'; Steps = 'wheel 3 900'; LogRx = 'mouse menu: list row 4 \(' }
            @{ Name = 'Y (mouse middle) changes the view'; Steps = 'middle 640,360 1500'; Shot = 'sl_y'; LogRx = 'mouse menu: list row 1 \(' }
            @{ Name = 'Y again changes it back'; Steps = 'middle 640,360 1500'; LogRx = 'mouse menu: focus 1394 at \(640,360\)' }
            @{ Name = 'X (side button) changes the sort'; Steps = 'x1 640,360 1500'; Shot = 'sl_x'; LogRx = 'mouse menu: side button 1 -> X' }
            @{ Name = 'X again'; Steps = 'x1 640,360 1500'; LogRx = 'mouse menu: side button 1 -> X' }
            @{ Name = 'a click on a row opens the row menu'; Steps = 'hover 600,295 600; go 600,295 2000'; Shot = 'sl_click'; Show = $true; LogRx = 'mouse menu: click on list row 0'; Buttons = @('1', '2'); State = @{ focus = '1' } }
            @{ Name = 'B closes the row menu'; Steps = 'pad:backspace,wait:1.5'; Shot = 'sl_click_b'; Show = $true; State = @{ top_vtable = '82029058'; focus = '1388' } }
        )
    }
    @{
        ShortOpen = $true; Name = 'ACSIS assembly: STABILIZER and TUNE rows, asserted'
        Enter = 'press 1119,424 3500; press 180,234 3500; ' + (PadPage 3)
        EnterState = @{ garage_page = 3 }
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'STABILIZER: hover the first button (410)'; Steps = 'hover 392,420 800'; Log = 'focus 410 at' }
            @{ Name = 'STABILIZER: hover the second button (411)'; Steps = 'hover 392,357 800'; Log = 'focus 411 at' }
            @{ Name = 'STABILIZER: a click on AUTO asks (OK, CANCEL)'; Steps = 'go 392,357 1800'; Shot = 'st_c'; Show = $true; LogRx = 'mouse menu: pressed 411 directly'; Buttons = @('1', '2'); State = @{ garage_page = '3'; focus = '2' } }
        )
    }
    @{
        Name = 'PAINT COLOR: COLOR SET grid, asserted'
        BackYes = $true
        Enter = 'press 1119,424 3500; press 181,272 3500; press 200,166 2500; press 200,210 2500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'COLOR SET opens its grid'; Steps = 'press 200,235 2500'; ButtonsNot = @('1FB8'); Shot = 'cs_open' }
            @{ Name = 'hover tile 2 (row 1, column 2) selects it and shows its colors'; Steps = 'hover 330,560 500; hover 325,498 1500'; Shot = 'cs_h2'; LogRx = @('colour set tile 1 selected', 'mouse menu: colour set tile 1 selected') }
            @{ Name = 'hover tile 7 (row 2, column 3)'; Steps = 'hover 465,538 1500'; Shot = 'cs_h7'; LogRx = @('colour set tile 6 selected', 'mouse menu: colour set tile 6 selected') }
            @{ Name = 'hover tile 12 (row 3, column 4)'; Steps = 'hover 605,578 1500'; Shot = 'cs_h12'; LogRx = @('colour set tile 11 selected', 'mouse menu: colour set tile 11 selected') }
            @{ Name = 'hover tile 13 (row 4, column 1)'; Steps = 'hover 185,618 1500'; Shot = 'cs_h13'; LogRx = @('colour set tile 12 selected', 'mouse menu: colour set tile 12 selected') }
            @{ Name = 'hover tile 1 (row 1, column 1)'; Steps = 'hover 185,498 1500'; Shot = 'cs_h1'; LogRx = @('colour set tile 0 selected', 'mouse menu: colour set tile 0 selected') }
            @{ Name = 'hover the gap between two tiles changes nothing'; Steps = 'hover 255,498 800'; NoLog = 'colour set tile' }
            @{ Name = 'the wheel turns the page on (1 / 4 to 2 / 4)'; Steps = 'hover 255,498 600; wheel -3 1500'; Log = 'wheel turns the COLOR SET page on'; Shot = 'cs_p2'; LogRx = @('state: value 1FC2 PRESET COLOR', 'state: value 1FC2 2') }
            @{ Name = 'the wheel turns the page back'; Steps = 'hover 255,498 600; wheel 3 1500'; Log = 'wheel turns the COLOR SET page back'; Shot = 'cs_p1'; LogRx = @('state: value 1FC2 CORPORATE COLOR', 'state: value 1FC2 1') }
            @{ Name = 'the down arrow turns the page on'; Steps = 'go 395,648 1500'; Log = 'COLOR SET page arrow down'; AllowMiss = $true; Shot = 'cs_ad'; LogRx = @('state: value 1FC2 PRESET COLOR', 'state: value 1FC2 2') }
            @{ Name = 'the up arrow turns the page back'; Steps = 'go 395,468 1500'; Log = 'COLOR SET page arrow up'; AllowMiss = $true; Shot = 'cs_au'; LogRx = @('mouse menu: focus 0 at \(396,468\)', 'state: value 1FC2 CORPORATE COLOR', 'state: value 1FC2 1') }
            @{ Name = 'a click on tile 2 applies its colors to the AC'; Steps = 'go 325,498 2000'; Log = 'colour set tile 1 clicked'; Shot = 'cs_click'; LogRx = @('mouse menu: colour set tile 1 selected', 'mouse menu: colour set tile 1 clicked') }
            @{ Name = 'B returns to the ALL list'; Steps = 'wait 100'; BackTo = '1FB8' }
        )
    }
    @{
        Name = 'PAINT COLOR: PATTERN, asserted'
        BackYes = $true
        Enter = 'press 1119,424 3500; press 181,272 3500; press 200,166 2500; press 200,210 2500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'PATTERN opens its row'; Steps = 'press 200,289 2500'; ButtonsNot = @('1FB9'); Shot = 'pt_open' }
            @{ Name = 'the right arrow changes the pattern'; Steps = 'go 658,540 1500'; Settle = 500; AllowMiss = $true; Shot = 'pt_r'; LogRx = 'state: value 1FCD CAMOUFLAGE 1' }
            @{ Name = 'the right arrow again'; Steps = 'go 658,540 1500'; Settle = 500; AllowMiss = $true; Shot = 'pt_r2'; LogRx = 'state: value 1FCD CAMOUFLAGE 2' }
            @{ Name = 'the left arrow steps back to the first pattern'; Steps = 'go 417,540 1500'; Settle = 500; AllowMiss = $true; Shot = 'pt_l1'; LogRx = 'state: value 1FCD CAMOUFLAGE 1' }
            @{ Name = 'the left arrow again brings back NORMAL'; Steps = 'go 417,540 1500'; Settle = 500; AllowMiss = $true; Shot = 'pt_l'; LogRx = 'state: value 1FCD NORMAL' }
            @{ Name = 'B returns to the ALL list'; Steps = 'wait 100'; BackTo = '1FB9' }
            @{ Name = 'PATTERN again, the right arrow picks another pattern'; Steps = 'go 200,289 2500; go 658,540 1500'; Settle = 500; AllowMiss = $true; LogRx = @('mouse menu: pressed 1FB9 directly', 'state: value 1FCD CAMOUFLAGE 1') }
            @{ Name = 'a click between the arrows confirms it (A): the left picture, the AC as it is now, takes the pattern'; Steps = 'go 540,540 2500'; Shot = 'pt_confirm'; Log = 'pressed 1FCD with A'; LogRx = 'mouse menu: pressed 1FCD with A to the dialog' }
            @{ Name = 'B returns to the ALL list after the confirm'; Steps = 'wait 100'; BackTo = '1FB9' }
        )
    }
    @{
        Name = 'PAINT COLOR: EDIT COLOR (MAIN to DEVICE), asserted'
        BackYes = $true
        Enter = 'press 1119,424 3500; press 181,272 3500; press 200,166 2500; press 200,210 2500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'MAIN opens EDIT COLOR with RGB, HSV and PALLET'; Steps = 'press 200,343 2500'; ButtonsNot = @('1FBA'); Shot = 'ec_open' }
            @{ Name = 'hover Red enters the rows and marks it'; Steps = 'hover 415,528 1800'; Log = 'PAINT colour rows entered'; Shot = 'ec_h_red'; LogRx = 'mouse menu: PAINT colour rows entered' }
            @{ Name = 'hover Green moves the mark'; Steps = 'hover 415,580 1800'; LogRx = 'state: paint colour mode 0 row 1FE1'; Shot = 'ec_h_green' }
            @{ Name = 'hover Blue moves the mark'; Steps = 'hover 415,631 1800'; LogRx = 'state: paint colour mode 0 row 1FE2'; Shot = 'ec_h_blue' }
            @{ Name = 'hover the HSV tab lights the tabs again'; Steps = 'hover 394,476 1800'; Log = 'PAINT colour mode tabs entered'; Shot = 'ec_h_tabs'; LogRx = 'mouse menu: focus 0 at \(394,476\)' }
            @{ Name = 'a far click lands at once (the right end of Red)'; Steps = 'hover 415,528 800; go 590,528 250'; AllowMiss = $true; Shot = 'ec_instant'; LogRx = @('mouse menu: PAINT colour rows entered', 'mouse menu: PAINT slider row 0 clicked at 590', 'state: paint colour mode 0 row 1FE0 values 251,\d+,\d+\s') }
            @{ Name = 'and the value does not go on moving afterwards'; Steps = 'wait 3000'; NoLogRx = '(state: value |state: list |mouse menu: (list row|colour set|page dot|part picker arrow|tuning bar|VIBRATION bar|PAINT slider|page turn|controller configuration category|BRIGHTNESS bar|image grid tile)|keyboard keys:|control options:)' }
            @{ Name = 'a click in the middle of the Red bar sets it'; Steps = 'go 415,528 1500'; Settle = 500; Shot = 'ec_red'; AllowMiss = $true; LogRx = @('mouse menu: PAINT slider row 0 clicked at 416', 'state: paint colour mode 0 row 1FE0 values 128,\d+,\d+\s') }
            @{ Name = 'a click on the left end of the Green bar sets it'; Steps = 'go 250,580 1500'; Settle = 500; Shot = 'ec_green'; AllowMiss = $true; LogRx = @('mouse menu: PAINT slider row 1 clicked at 250', 'state: paint colour mode 0 row 1FE1 values 128,10,\d+\s') }
            @{ Name = 'a click near the right end of the Blue bar sets it'; Steps = 'go 580,631 1500'; Settle = 500; Shot = 'ec_blue'; AllowMiss = $true; LogRx = @('mouse menu: PAINT slider row 2 clicked at 580', 'state: paint colour mode 0 row 1FE2 values 128,10,244\s') }
            @{ Name = 'the Red right arrow steps the value'; Steps = 'go 612,528 1200'; Settle = 500; Shot = 'ec_rr'; AllowMiss = $true; LogRx = @('mouse menu: PAINT slider row 0 clicked at 612', 'state: paint colour mode 0 row 1FE0 values 129,10,244\s') }
            @{ Name = 'the Red left arrow steps it back'; Steps = 'go 218,528 1200'; Settle = 500; Shot = 'ec_rl'; AllowMiss = $true; LogRx = @('mouse menu: PAINT slider row 0 clicked at 218', 'state: paint colour mode 0 row 1FE0 values 128,10,244\s') }
            @{ Name = 'HSV changes the rows to hue, saturation and value'; Steps = 'press 394,476 1500'; Settle = 500; LogRx = 'state: paint colour mode 1 row 1FE3'; Shot = 'ec_hsv' }
            @{ Name = 'a click on the first HSV bar sets it'; Steps = 'go 415,528 1500'; Settle = 500; Shot = 'ec_hsv_bar'; AllowMiss = $true; LogRx = @('mouse menu: PAINT slider row 0 clicked at 416', 'state: paint colour mode 1 row 1FE3 values 180,\d+,\d+\s') }
            @{ Name = 'PALLET shows the grid of color tiles'; Steps = 'press 493,476 2000'; LogRx = 'state: paint colour mode 2 row'; Shot = 'ec_pallet' }
            @{ Name = 'PALLET: the pointer picks the tile under it'; Steps = 'hover 283,584 800'; LogRx = @('mouse menu: palette tile 15 selected', 'state: paint colour mode 2 row \w+ tile 15 page 0\s') }
            @{ Name = 'PALLET: and one in another row'; Steps = 'hover 463,549 800'; LogRx = @('mouse menu: palette tile 7 selected', 'state: paint colour mode 2 row \w+ tile 7 page 0\s') }
            @{ Name = 'PALLET: the arrow below turns the page'; Steps = 'go 395,649 1200'; AllowMiss = $true; LogRx = 'state: paint colour mode 2 row \w+ tile \d+ page 1\s' }
            @{ Name = 'PALLET: the arrow above turns it back'; Steps = 'go 395,522 1200'; AllowMiss = $true; LogRx = 'state: paint colour mode 2 row \w+ tile \d+ page 0\s' }
            @{ Name = 'RGB brings the three rows back'; Steps = 'press 296,476 1800'; LogRx = 'state: paint colour mode 0 row 1FE0'; Shot = 'ec_rgb' }
            @{ Name = 'the mode right arrow goes to HSV'; Steps = 'go 561,476 1500'; Settle = 500; AllowMiss = $true; LogRx = @('mouse menu: PAINT mode arrow right', 'state: paint colour mode 1 row 1FE3'); Shot = 'ec_mr' }
            @{ Name = 'the mode left arrow goes back to RGB'; Steps = 'go 229,476 1500'; Settle = 500; AllowMiss = $true; LogRx = @('mouse menu: PAINT mode arrow left', 'state: paint colour mode 0 row 1FE0'); Shot = 'ec_ml' }
            @{ Name = 'B returns to the ALL list'; Steps = 'wait 100'; BackTo = '1FBA' }
            @{ Name = 'SUB opens EDIT COLOR'; Steps = 'press 200,397 2500'; ButtonsNot = @('1FBB'); Shot = 'ec_SUB' }
            @{ Name = 'SUB: a click on the Red bar sets it'; Steps = 'go 415,528 1500'; Settle = 500; AllowMiss = $true; LogRx = @('mouse menu: PAINT colour rows entered', 'mouse menu: PAINT slider row 0 clicked at 416', 'state: paint colour mode 0 row 1FE0 values 128,\d+,\d+\s') }
            @{ Name = 'SUB: B returns to the ALL list'; Steps = 'wait 100'; BackTo = '1FBB' }
            @{ Name = 'SUPPORT opens EDIT COLOR'; Steps = 'press 200,451 2500'; ButtonsNot = @('1FBC'); Shot = 'ec_SUPPORT' }
            @{ Name = 'SUPPORT: a click on the Red bar sets it'; Steps = 'go 415,528 1500'; Settle = 500; AllowMiss = $true; LogRx = @('mouse menu: PAINT colour rows entered', 'mouse menu: PAINT slider row 0 clicked at 416', 'state: paint colour mode 0 row 1FE0 values 128,\d+,\d+\s') }
            @{ Name = 'SUPPORT: B returns to the ALL list'; Steps = 'wait 100'; BackTo = '1FBC' }
            @{ Name = 'OPTIONAL opens EDIT COLOR'; Steps = 'press 200,505 2500'; ButtonsNot = @('1FBD'); Shot = 'ec_OPTIONAL' }
            @{ Name = 'OPTIONAL: a click on the Red bar sets it'; Steps = 'go 415,528 1500'; Settle = 500; AllowMiss = $true; LogRx = @('mouse menu: PAINT colour rows entered', 'mouse menu: PAINT slider row 0 clicked at 416', 'state: paint colour mode 0 row 1FE0 values 128,\d+,\d+\s') }
            @{ Name = 'OPTIONAL: B returns to the ALL list'; Steps = 'wait 100'; BackTo = '1FBD' }
            @{ Name = 'JOINT opens EDIT COLOR'; Steps = 'press 200,559 2500'; ButtonsNot = @('1FBE'); Shot = 'ec_JOINT' }
            @{ Name = 'JOINT: a click on the Red bar sets it'; Steps = 'go 415,528 1500'; Settle = 500; AllowMiss = $true; LogRx = @('mouse menu: PAINT colour rows entered', 'mouse menu: PAINT slider row 0 clicked at 416', 'state: paint colour mode 0 row 1FE0 values 128,\d+,\d+\s') }
            @{ Name = 'JOINT: B returns to the ALL list'; Steps = 'wait 100'; BackTo = '1FBE' }
            @{ Name = 'DEVICE opens EDIT COLOR'; Steps = 'press 200,613 2500'; ButtonsNot = @('1FBF'); Shot = 'ec_DEVICE' }
            @{ Name = 'DEVICE: a click on the Red bar sets it'; Steps = 'go 415,528 1500'; Settle = 500; AllowMiss = $true; LogRx = @('mouse menu: PAINT colour rows entered', 'mouse menu: PAINT slider row 0 clicked at 416', 'state: paint colour mode 0 row 1FE0 values 128,\d+,\d+\s') }
            @{ Name = 'DEVICE: B returns to the ALL list'; Steps = 'wait 100'; BackTo = '1FBF' }
        )
    }
    @{
        Name = 'PAINT: DECAL, asserted'
        BackYes = $true
        Enter = 'press 1119,424 3500; press 181,272 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'DECAL lists the parts and REMOVE ALL'; Steps = 'press 200,240 2500'; ButtonsNot = @('1F40'); Shot = 'dc_open' }
            @{ Name = 'hover CORE focuses it'; Steps = 'hover 200,288 1000'; LogRx = 'mouse menu: focus'; Shot = 'dc_h2' }
            @{ Name = 'hover LEGS focuses it'; Steps = 'hover 200,522 1000'; LogRx = 'mouse menu: focus'; Shot = 'dc_h5' }
            @{ Name = 'a click on HEAD opens the image list'; Steps = 'go 200,210 2500'; Shot = 'dc_head'; LogRx = @('mouse menu: focus 2AF8 at \(200,210\)', 'mouse menu: pressed 2AF8 directly') }
            @{ Name = 'hover the second tile selects it'; Steps = 'hover 200,300 600; hover 200,380 1000'; LogRx = 'mouse menu: image tile \d+ selected'; Shot = 'dc_t2' }
            @{ Name = 'the down arrow steps the selection'; Steps = 'hover 200,646 600; go 200,646 1500'; AllowMiss = $true; Shot = 'dc_ad'; LogRx = @('image list arrow down', 'state: image list tile \d+ of \d+') }
            @{ Name = 'the up arrow steps it back'; Steps = 'hover 200,218 600; go 200,218 1500'; AllowMiss = $true; Shot = 'dc_au'; LogRx = @('image list arrow up', 'state: image list tile \d+ of \d+') }
            @{ Name = 'a click on a tile opens SELECT / MOVE / LEVEL UP / LEVEL DOWN / REMOVE'; Steps = 'go 200,380 2500'; Buttons = @('2B0C', '2B0D', '2B0E', '2B0F', '2B10'); Shot = 'dc_menu' }
            @{ Name = 'the tile menu: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'B closes the tile menu'; Steps = 'pad:backspace,wait:2'; LogRx = 'state: tile menu hidden'; Shot = 'dc_menu_b' }
            @{ Name = 'the second layer: SELECT opens the images'; Steps = 'go 200,380 2500; go 514,261 3000'; LogRx = 'mouse menu: (pressed|click on) 2B0C'; Shot = 'dc_images'; Show = $true }
            @{ Name = 'a click on the first image opens APPLY DECAL'; Steps = 'go 227,208 3500'; LogRx = @('state: APPLY DECAL is up', 'state: decal size \d+,\d+'); Shot = 'dc_apply' }
            @{ Name = 'APPLY DECAL: the wheel makes the decal as small as it goes, and bigger again'; Steps = 'wheel -70 1200; wheel 10 1200'; LogRx = @('state: decal size 4,4', 'state: decal size 44,44') ; Shot = 'dc_small' }
            @{ Name = 'APPLY DECAL: the wheel with Ctrl changes its width only'; Steps = 'input:keydown Left Ctrl|wait 80|wheel 3|wait 200|keyup Left Ctrl; wait 600'; LogRx = 'state: decal size 56,44' }
            @{ Name = 'APPLY DECAL: the wheel with Alt changes its height only'; Steps = 'input:keydown Left Alt|wait 80|wheel 5|wait 200|keyup Left Alt; wait 600'; LogRx = 'state: decal size 56,64' }
            @{ Name = 'APPLY DECAL: moving the mouse turns the AC'; Steps = ('input:focus|' + ((@('rel 30 0|wait 16') * 50) -join '|') + '; wait 500'); LogRx = 'state: decal view turned to'; NoLogRx = 'state: decal view moved to'; Shot = 'dc_turned' }
            @{ Name = 'APPLY DECAL: moving the mouse with Shift moves the AC'; Steps = ('input:focus|keydown Left Shift|wait 80|' + ((@('rel 20 0|wait 16') * 25) -join '|') + '|wait 80|keyup Left Shift; wait 500'); LogRx = 'state: decal view moved to'; NoLogRx = 'state: decal view turned to'; Shot = 'dc_moved' }
            @{ Name = 'APPLY DECAL: a right click goes back to the layers'; Steps = 'right 640,360 3000'; LogRx = 'state: APPLY DECAL is over'; Shot = 'dc_back'; Show = $true }
            @{ Name = 'APPLY DECAL: a left click puts the decal on the AC, a right click takes it up again'; Steps = 'go 200,380 2500; go 514,261 3000; go 227,208 3500; go 640,360 1500; right 640,360 1500'; AllowMiss = $true; LogRx = '(?s)state: APPLY DECAL is up.*state: decal placed.*state: decal being placed'; NoLogRx = 'state: APPLY DECAL is over' }
            @{ Name = 'APPLY DECAL: a second left click asks "Apply decal to the selected location?"'; Steps = 'go 640,360 1500; go 640,360 2000'; AllowMiss = $true; LogRx = 'state: decal placed'; Buttons = @('6', '7'); Shot = 'dc_ask' }
            @{ Name = 'NO goes back to the decal on the AC'; Steps = 'go 731,382 2000'; LogRx = 'mouse menu: (pressed|click on) 7'; NoLogRx = 'state: APPLY DECAL is over'; TopOpen = $false }
            @{ Name = 'YES puts it on the layer'; Steps = 'go 640,360 1500; go 640,360 2000; go 546,382 3500'; AllowMiss = $true; LogRx = @('state: APPLY DECAL is over', 'state: decal layers of part \d+: 0*10*\s'); Shot = 'dc_applied'; Show = $true }
            @{ Name = 'a layer with a decal: MOVE opens APPLY DECAL, a right click leaves it'; Steps = 'go 200,380 2500; go 514,323 3500; right 640,360 3000'; LogRx = '(?s)state: APPLY DECAL is up.*state: APPLY DECAL is over'; Shot = 'dc_move' }
            @{ Name = 'LEVEL UP moves the decal to the next layer up'; Steps = 'go 200,380 2500; go 514,385 2500'; LogRx = @('mouse menu: (pressed|click on) 2B0E', 'state: decal layers of part \d+: 0*10*\s'); Shot = 'dc_up'; Show = $true }
            @{ Name = 'LEVEL DOWN moves it back down'; Steps = 'go 514,447 2500'; LogRx = @('mouse menu: (pressed|click on) 2B0F', 'state: decal layers of part \d+: 0*10*\s'); Shot = 'dc_down'; Show = $true }
            @{ Name = 'REMOVE asks'; Steps = 'go 514,509 2500'; LogRx = 'mouse menu: (pressed|click on) 2B10'; Buttons = @('6', '7'); Shot = 'dc_rm' }
            @{ Name = 'NO keeps the decal'; Steps = 'go 731,382 2000'; LogRx = 'mouse menu: (pressed|click on) 7'; NoLogRx = 'state: decal layers of part \d+: 0+\s' }
            @{ Name = 'REMOVE, then YES takes it off the layer'; Steps = 'go 514,509 2500; go 546,382 2500'; LogRx = 'state: decal layers of part \d+: 0+\s'; Shot = 'dc_rm_yes' }
            @{ Name = 'B leaves the image list for the parts'; Steps = 'pad:backspace,wait:1.5; pad:backspace,wait:2'; LogRx = 'state: menu focus 2AF8 '; Shot = 'dc_parts' }
            @{ Name = 'REMOVE ALL asks to remove every decal'; Steps = 'press 200,600 2500'; Buttons = @('6', '7'); Shot = 'dc_ra' }
            @{ Name = 'NO keeps them'; Steps = 'wait 600; press 731,382 1800'; ButtonsNot = @('6'); Shot = 'dc_ra_no' }
            @{ Name = 'B returns to the PAINT menu'; Steps = 'wait 100'; BackTo = '1F40' }
        )
    }
    @{
        Name = 'ACSIS PAINT'
        Enter = 'press 1119,424 3500; press 181,272 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'lists COLOR DECAL EMBLEM EDIT IMAGE FINISH'; Steps = 'wait 100'; Buttons = @('1F40', '1F41', '1F42', '1F43', '1F44') }
            @{ Name = 'every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'COLOR: every button takes the focus on hover'; Open = 'press 200,166 2500'; HoverAll = $true; BackTo = '1F40' }
            @{ Name = 'DECAL: every button takes the focus on hover'; Open = 'press 200,240 2500'; HoverAll = $true; BackTo = '1F40' }
            @{ Name = 'COLOR opens, B returns'; Steps = 'press 200,166 2500'; ButtonsNot = @('1F40'); Shot = 'paint_color'; BackTo = '1F40' }
            @{ Name = 'DECAL opens, B returns'; Steps = 'press 200,240 2500'; ButtonsNot = @('1F40'); Shot = 'paint_decal'; BackTo = '1F40' }
            @{ Name = 'EMBLEM opens, B returns'; Steps = 'press 200,314 2500'; ButtonsNot = @('1F40'); Shot = 'paint_emblem'; BackTo = '1F40' }
            @{ Name = 'EDIT IMAGE opens, B returns'; Steps = 'press 200,388 2500'; ButtonsNot = @('1F40'); Shot = 'paint_edit'; BackTo = '1F40' }
            @{ Name = 'FINISH asks to apply the changes'; Steps = 'press 200,462 2500'; Buttons = @('6', '7', '2'); Shot = 'paint_finish' }
            @{ Name = 'FINISH: CANCEL stays in PAINT'; Steps = 'go 825,382 2000'; LogRx = 'mouse menu: (pressed|click on) 2\b'; Buttons = @('1F40', '1F44'); ButtonsNot = @('6') }
            @{ Name = 'FINISH: YES applies them and leaves PAINT for the ACSIS menu'; Steps = 'press 200,462 2500; go 453,382 3500'; LogRx = 'mouse menu: (pressed|click on) 6\b'; Buttons = @('FA0'); ButtonsNot = @('6', '1F40'); Shot = 'paint_yes' }
            @{ Name = 'FINISH: NO leaves PAINT for the ACSIS menu too'; Steps = 'press 181,272 3500; press 200,462 2500; go 640,382 3500'; LogRx = 'mouse menu: (pressed|click on) 7\b'; Buttons = @('FA0'); ButtonsNot = @('6', '1F40'); Shot = 'paint_no' }
        )
    }
    @{
        Name = 'ACSIS PAINT: EMBLEM and EDIT IMAGE'
        BackYes = $true
        Enter = 'press 1119,424 3500; press 181,272 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'EMBLEM lists SELECT and REMOVE'; Steps = 'press 200,314 2500'; Show = $true; Shot = 'emb_open'; Buttons = @('32C8', '32C9') }
            @{ Name = 'EMBLEM: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'EMBLEM shows its current emblem'; Steps = 'wait 100'; NoLogRx = '(state: value |state: list |mouse menu: (list row|colour set|page dot|part picker arrow|tuning bar|VIBRATION bar|PAINT slider|page turn|controller configuration category|BRIGHTNESS bar|image grid tile)|keyboard keys:|control options:)' }
            @{ Name = 'SELECT opens the emblem grid'; Steps = 'press 198,210 2500'; Show = $true; Shot = 'emb_select'; LogRx = 'state: image grid tile \d+ of 47, first row 0' }
            @{ Name = 'the grid: hover the left half of tile 2 selects tile 2'; Steps = 'hover 285,208 700'; Log = 'image grid tile 1 selected'; Shot = 'emb_h2' }
            @{ Name = 'the grid: hover the middle of tile 9 (row 2, column 3) selects it'; Steps = 'hover 387,281 700'; Log = 'image grid tile 8 selected'; Shot = 'emb_h9' }
            @{ Name = 'the grid: hover the right half of tile 6 selects tile 6'; Steps = 'hover 650,208 700'; Log = 'image grid tile 5 selected'; Shot = 'emb_h6' }
            @{ Name = 'the grid: hover the top edge of tile 13 selects it'; Steps = 'hover 230,324 700'; Log = 'image grid tile 12 selected'; Shot = 'emb_h13' }
            @{ Name = 'the grid: hover the gap between two tiles changes nothing'; Steps = 'hover 267,208 700'; NoLog = 'image grid tile' }
            @{ Name = 'the grid: a wheel step scrolls a row'; Steps = 'wheel -3 800'; Shot = 'emb_wheel'; LogRx = 'state: image grid tile 18 of 47' }
            @{ Name = 'the grid: the down arrow moves the selection a row'; Steps = 'go 428,628 1200'; Shot = 'emb_ad'; LogRx = @('image grid arrow down', 'state: image grid tile 24 of 47') }
            @{ Name = 'the grid: the up arrow moves it back'; Steps = 'go 428,153 1200'; Shot = 'emb_au'; LogRx = @('image grid arrow up', 'state: image grid tile 18 of 47') }
            @{ Name = 'the grid: a click on a tile picks it and closes the grid'; Steps = 'hover 467,208 600; go 467,208 2500'; Buttons = @('32C8', '32C9'); Settle = 600; Shot = 'emb_picked'; LogRx = 'mouse menu: image grid tile 3 selected' }
            @{ Name = 'REMOVE asks to remove the emblem'; Steps = 'press 198,288 2000'; Shot = 'emb_remove'; Buttons = @('6', '7') }
            @{ Name = 'NO keeps it'; Steps = 'press 731,382 1800'; Buttons = @('32C8', '32C9') }
            @{ Name = 'REMOVE, then YES removes it'; Steps = 'press 198,288 2000; press 546,382 2000'; Settle = 600; Shot = 'emb_removed'; Buttons = @('32C8', '32C9'); LogRx = 'buttons: dialog_vtable=82047908 6@'; State = @{ focus = '0' } }
            @{ Name = 'SELECT, then B leaves the grid'; Steps = 'press 198,210 2500; pad:backspace,wait:1.5'; Buttons = @('32C8', '32C9') }
            @{ Name = 'B leaves EMBLEM for the PAINT menu (a "Cancel editing?" is answered YES)'; Steps = 'wait 100'; BackTo = '1F40' }
            @{ Name = 'EDIT IMAGE opens the image grid'; Steps = 'press 200,388 2500'; Shot = 'edit_open'; Show = $true; LogRx = 'state: image grid tile 0 of 1, first row 0' }
            @{ Name = 'EDIT IMAGE: NEW IMAGE, the only tile, stays selected on a hover'; Steps = 'hover 227,208 700'; Shot = 'edit_hover'; NoLogRx = 'image grid tile [^0]' }
            @{ Name = 'EDIT IMAGE: the wheel has nowhere to go with one tile'; Steps = 'wheel -3 800'; Shot = 'edit_wheel'; Log = 'mouse wheel event'; NoLogRx = 'image grid tile [^0]' }
            @{ Name = 'EDIT IMAGE: a click on NEW IMAGE opens the EDIT / COPY / DELETE popup'; Steps = 'go 227,208 2500'; Shot = 'edit_new'; Buttons = @('2EEA', '2EEB', '2EEC') }
            @{ Name = 'the popup: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'COPY does nothing on a new image'; Steps = 'press 430,384 2000'; Shot = 'edit_copy'; Show = $true; LogRx = 'state: menu focus 2EEB '; NoLogRx = 'buttons: |state: top='; Buttons = @('2EEA', '2EEB', '2EEC') }
            @{ Name = 'DELETE does nothing on a new image'; Steps = 'press 430,454 2000'; Shot = 'edit_delete'; Show = $true; LogRx = 'state: menu focus 2EEC '; NoLogRx = 'buttons: |state: top='; Buttons = @('2EEA', '2EEB', '2EEC') }
            @{ Name = 'EDIT opens the image editor'; Steps = 'press 430,314 3500'; Shot = 'edit_editor'; Show = $true; LogRx = @('buttons: dialog_vtable=82046140', 'shown 4 layers 16') }
            @{ Name = 'editor: a hover on layer row 1 selects it'; Steps = 'hover 200,279 700'; LogRx = 'mouse menu: list row 0 \('; Shot = 'edit_l1' }
            @{ Name = 'editor: a hover on layer row 3 selects it'; Steps = 'hover 200,479 700'; LogRx = 'mouse menu: list row 2 \('; Shot = 'edit_l3' }
            @{ Name = 'editor: a hover on layer row 2 selects it'; Steps = 'hover 200,379 700'; LogRx = 'mouse menu: list row 1 \('; Shot = 'edit_l2' }
            @{ Name = 'editor: a hover on layer row 4 selects it'; Steps = 'hover 200,579 700'; LogRx = 'mouse menu: list row 3 \('; Shot = 'edit_l4' }
            @{ Name = 'editor: a click on a layer row'; Steps = 'go 200,379 2000'; LogRx = 'mouse menu: click on layer \d+'; Buttons = @('2EFE', '2F02'); Shot = 'edit_lc'; Show = $true }
            @{ Name = 'the layer menu: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'B closes the layer menu'; Steps = 'pad:backspace,wait:1.5'; Shot = 'edit_lb'; LogRx = 'state: layer menu hidden' }
            @{ Name = 'editor: the wheel moves through the layers'; Steps = 'wheel 3 1000'; Shot = 'edit_lw'; LogRx = 'state: layer \d+ selected' }
            @{ Name = 'editor: a hover selects layers again after the layer menu'; Steps = 'hover 200,279 800; hover 200,479 800'; LogRx = 'mouse menu: list row 2 \(' }
            @{ Name = 'editor: B leaves it for the popup'; Steps = 'pad:backspace,wait:2'; Shot = 'edit_b'; Show = $true; Buttons = @('2EEA', '2EEB', '2EEC') }
        )
    }
    # The image editor's canvas, all with the pad, read from the editor's own layer ("state: image layer <n>, at <what>: piece <p> colour <c> place
    # <x> <y> size <w> <h> turn <t> mirror <m>", at 0 the list, 1 a layer's menu, 2 the pieces, 3 the canvas). It opens on the lowest layer, 0 (16 in the list).
    @{
        Name = 'ACSIS PAINT: the image editor''s canvas'
        BackYes = $true
        Enter = 'press 1119,424 3500; press 181,272 3500; press 200,388 2500; pad:space,wait:2.5; press 430,314 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'A on an empty layer brings up its menu'; Steps = 'pad:space,wait:1.5'; LogRx = 'image layer 0, at 1: piece 0 '; Buttons = @('2EFE') }
            @{ Name = 'SELECT opens the pieces'; Steps = 'padto:2EFE; pad:space,wait:1.5'; LogRx = 'image layer 0, at 2: ' }
            @{ Name = 'A takes a piece to the canvas, in the middle, as large as it comes'; Steps = 'pad:d,wait:0.4,space,wait:1.5'; LogRx = 'image layer 0, at 3: piece [1-9]\d* colour 0 place 0 0 size 32 32 turn 0 mirror 0' }
            @{ Name = 'the left stick moves it right'; Steps = 'padhold:32767 0 0 0 0 0,600'; LogRx = 'at 3: .* place [1-9]\d* 0 ' }
            @{ Name = 'and left, past the middle'; Steps = 'padhold:-32768 0 0 0 0 0,3000'; LogRx = 'at 3: .* place -\d+ 0 ' }
            @{ Name = 'and up'; Steps = 'padhold:0 32767 0 0 0 0,600'; LogRx = 'at 3: .* place -?\d+ -\d+ ' }
            @{ Name = 'and down, past the middle'; Steps = 'padhold:0 -32768 0 0 0 0,5000'; LogRx = 'at 3: .* place -?\d+ [1-9]\d* ' }
            @{ Name = 'it stops at the edge'; Steps = 'padhold:32767 0 0 0 0 0,9500'; LogRx = 'at 3: .* place 255 '; NoLogRx = 'place (25[6-9]|2[6-9]\d|[3-9]\d\d) ' }
            @{ Name = 'the D-pad makes it wider and narrower'; Steps = 'pad:d,d,d,a'; LogRx = @('size 35 32 ', 'size 34 32 ') }
            @{ Name = 'and higher and lower'; Steps = 'pad:w,w,w,s'; LogRx = @('size 34 35 ', 'size 34 34 ') }
            @{ Name = 'the right stick turns it both ways'; Steps = 'padhold:0 0 32767 0 0 0,700; padhold:0 0 -32768 0 0 0,1600'; LogRx = @('turn [1-9]\d* ', 'turn -\d+ ') }
            @{ Name = 'X mirrors it across and Y down, each again as it was'; Steps = 'pad:l,wait:0.4,k,wait:0.4,l,wait:0.4,k,wait:0.4'; LogRx = '(?s)mirror 1\b.*mirror 3\b.*mirror 2\b.*mirror 0\b' }
            @{ Name = 'RT and LT change its colour'; Steps = 'padhold:0 0 0 0 0 255,200; padhold:0 0 0 0 0 255,200; padhold:0 0 0 0 255 0,200'; LogRx = '(?s)colour 1 .*colour 2 .*colour 1 ' }
            @{ Name = 'A keeps it on the layer'; Steps = 'pad:space,wait:1.5'; LogRx = @('image layer 0, at 0: piece [1-9]', 'image layers [1-9]\d*(?: 0){15}') }
            @{ Name = 'EDIT brings it up again as it was left'; Steps = 'pad:space,wait:1.5; padto:2EFF; pad:space,wait:1.5'; LogRx = 'image layer 0, at 3: piece [1-9]\d* colour 1 place 255 [1-9]\d* size 34 34 ' }
            @{ Name = 'B drops what is changed now'; Steps = 'pad:d,d,wait:0.5,backspace,wait:1.5; padto:2EFF; pad:space,wait:1.5'; LogRx = '(?s)size 36 34 .*at 1: .*at 3: [^\r\n]*size 34 34 ' }
            @{ Name = 'LEVEL UP and LEVEL DOWN move it to the layer above and back'; Steps = 'pad:backspace,wait:1.5; padto:2F00; pad:space,wait:1.5; padto:2F01; pad:space,wait:1.5'; LogRx = '(?s)image layers 0 [1-9]\d*(?: 0){14}.*image layers [1-9]\d*(?: 0){15}' }
            @{ Name = 'REMOVE asks, and NO keeps it'; Steps = 'padto:2F02; pad:space,wait:1.5'; Buttons = @('6', '7') }
            @{ Name = 'NO: the layer has its piece'; Steps = 'press 731,382 1800'; NoLogRx = 'image layers'; ButtonsNot = @('6', '7') }
            @{ Name = 'REMOVE and YES empties the layer'; Steps = 'padto:2F02; pad:space,wait:1.5; press 546,382 2000'; LogRx = 'image layers(?: 0){16}'; ButtonsNot = @('6', '7') }
            @{ Name = 'B leaves the editor for the popup'; Steps = 'wait 100'; BackTo = '2EEA' }
        )
    }
    @{
        Name = 'ACSIS menu: TUTORIAL'
        Enter = 'press 1119,424 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'TUTORIAL asks "Open tutorial?"'; Steps = 'press 181,431 2500'; Shot = 'tutorial_open'; Buttons = @('1', '2') }
            @{ Short = $true; Name = 'CANCEL comes back to the ACSIS menu'; Steps = 'press 731,382 2000'; Buttons = @('FA0', 'FA6') }
            @{ Name = 'TUTORIAL, OK starts tutorial 01; START pauses (CONTINUE, SELECT TUTORIAL, QUIT TUTORIAL)'; Steps = 'press 181,431 2500; press 546,382 500; waitlog:picture: gameplay,40; startuntil:2713'; Shot = 'tutorial_pause'; Buttons = @('2713', '2714', '2710') }
            @{ Name = 'pause menu: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'CONTINUE resumes the tutorial'; Steps = 'go 636,285 2000'; Log = 'click on 2713'; Shot = 'tutorial_resumed'; TopOpen = $false }
            @{ Name = 'START pauses again; SELECT TUTORIAL lists the nine tutorials'; Steps = 'startuntil:2713; press 636,371 2500'; Shot = 'tutorial_select'; Buttons = @('271B', '2723'); TopOpen = $true }
            @{ Name = 'the tutorial list: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'B goes back to the pause menu'; Steps = 'pad:backspace,wait:2'; Buttons = @('2713', '2714', '2710'); TopOpen = $true }
            @{ Name = 'QUIT TUTORIAL leaves for the ACSIS menu'; Steps = 'startuntil:2713; go 636,456 3000'; Shot = 'tutorial_quit'; Log = 'click on 2710'; Buttons = @('FA0', 'FA6') }
        )
    }
    @{
        Name = 'ACSIS menu: TEST (craft test)'
        Enter = 'press 1119,424 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'TEST asks "Perform craft test?"'; Steps = 'press 181,378 2500'; Shot = 'test_open'; Buttons = @('1', '2') }
            @{ Short = $true; Name = 'CANCEL comes back to the ACSIS menu'; Steps = 'press 731,382 2000'; Buttons = @('FA0', 'FA6') }
            @{ Name = 'TEST, OK starts the craft test; START pauses (CONTINUE, RESTART, TARGET SETTINGS, QUIT TEST)'; Steps = 'press 181,378 2500; press 546,382 500; waitlog:picture: gameplay,40; startuntil:2774'; Shot = 'test_pause'; Buttons = @('2774', '2775', '2776', '2778') }
            @{ Name = 'pause menu: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'RESTART asks a question'; Steps = 'go 632,332 2000'; Log = 'click on 2775'; Shot = 'test_restart_ask'; Show = $true; TopOpen = $true }
            @{ Name = 'the question: a hover on OK focuses it'; Steps = 'hover 763,382 600; hover 513,382 800'; Log = 'focus 1 at' }
            @{ Name = 'the question: a hover on CANCEL focuses it'; Steps = 'hover 763,382 800'; Log = 'focus 2 at' }
            @{ Name = 'the question: the pointer going back and forth between the buttons keeps the game running'; Steps = 'hover 513,382 300; hover 763,382 300; hover 513,382 300; hover 763,382 300; hover 513,382 300; hover 763,382 300'; TopOpen = $true }
            @{ Name = 'CANCEL closes the question and keeps the pause menu'; Steps = 'go 763,382 2000'; Log = 'click on 2'; Buttons = @('2774', '2775', '2776', '2778') }
            @{ Name = 'CONTINUE resumes'; Steps = 'go 632,248 2000'; Log = 'click on 2774'; Shot = 'test_resumed'; TopOpen = $false }
            @{ Name = 'START pauses again; TARGET SETTINGS closes the menu for the target setup'; Steps = 'startuntil:2774; go 632,416 2500'; Log = 'click on 2776'; Shot = 'test_target'; Buttons = @('271A', '271F') }
            @{ Name = 'B leaves the target settings and START brings the pause menu back'; Steps = 'pad:backspace,wait:2; startuntil:2774'; Buttons = @('2774', '2778'); TopOpen = $true }
            @{ Name = 'RESTART, OK restarts the test'; Steps = 'press 632,332 2000; press 513,382 500; waitlog:picture: gameplay,40; wait 4000'; Shot = 'test_restarted'; Show = $true; LogRx = '(?s)picture: menus.*picture: gameplay' }
            @{ Name = 'START pauses the restarted test'; Steps = 'startuntil:2774'; Buttons = @('2774', '2775', '2776', '2778'); TopOpen = $true }
            @{ Name = 'QUIT TEST asks'; Steps = 'go 632,500 2000'; Log = 'click on 2778'; Shot = 'test_quit_ask'; TopOpen = $true }
            @{ Name = 'QUIT TEST, OK leaves for the ACSIS menu'; Steps = 'press 515,382 6000'; Shot = 'test_quit'; Buttons = @('FA0', 'FA6') }
        )
    }
    @{
        Name = 'ACSIS menu: SIMULATOR'
        Enter = 'press 1119,424 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'SIMULATOR opens the data pack list'; Steps = 'press 181,325 3000'; Shot = 'sim_open'; TopOpen = $true }
            @{ Name = 'data packs: a hover on row 4 selects it'; Steps = 'hover 240,555 700'; LogRx = 'mouse menu: list row 3 \(' }
            @{ Name = 'data packs: a hover on row 2 selects it'; Steps = 'hover 240,335 700'; LogRx = 'mouse menu: list row 1 \(' }
            @{ Name = 'data packs: a hover on row 3 selects it'; Steps = 'hover 240,445 700'; LogRx = 'mouse menu: list row 2 \(' }
            @{ Name = 'data packs: a hover on row 1 selects it'; Steps = 'hover 240,225 700'; LogRx = 'mouse menu: list row 0 \(' }
            @{ Name = 'the wheel moves the selection through the packs'; Steps = 'wheel -3 1000'; Shot = 'sim_wheel'; LogRx = 'wheel scrolls the view: first row 3 of 12' }
            @{ Name = 'Y shows the AC list'; Steps = 'middle 640,360 1500'; Shot = 'sim_y'; Log = 'middle button -> Y' }
            @{ Name = 'LINX list: a hover on tile 1 selects it'; Steps = 'hover 249,222 700'; LogRx = 'mouse menu: linx tile \d+ selected'; Shot = 'sim_g1' }
            @{ Name = 'LINX list: a hover on tile 2 selects it'; Steps = 'hover 509,307 700'; LogRx = 'mouse menu: linx tile \d+ selected'; Shot = 'sim_g2' }
            @{ Name = 'LINX list: a hover on tile 3 selects it'; Steps = 'hover 769,392 700'; LogRx = 'mouse menu: linx tile \d+ selected'; Shot = 'sim_g3' }
            @{ Name = 'LINX list: a hover on tile 4 selects it'; Steps = 'hover 509,477 700'; LogRx = 'mouse menu: linx tile \d+ selected'; Shot = 'sim_g4' }
            @{ Name = 'LINX list: a hover on tile 5 selects it'; Steps = 'hover 249,477 700'; LogRx = 'mouse menu: linx tile \d+ selected'; Shot = 'sim_g5' }
            @{ Name = 'LINX list: a hover on tile 6 selects it'; Steps = 'hover 1029,222 700'; LogRx = 'mouse menu: linx tile \d+ selected'; Shot = 'sim_g6' }
            @{ Name = 'LINX list: the gap between two tiles selects nothing'; Steps = 'hover 380,222 700'; NoLog = 'linx tile' }
            @{ Name = 'LINX list: a click on a tile presses it'; Steps = 'go 509,307 1500'; Log = 'click on linx tile'; Shot = 'sim_gc' }
            @{ Name = 'LINX list: B closes the detail and shows the list again'; Steps = 'pad:backspace,wait:1.5'; Shot = 'sim_gb'; State = @{ top_vtable = '820226C8'; focus = '1773' } }
            @{ Name = 'Y goes back to the data packs'; Steps = 'middle 640,360 1500'; Shot = 'sim_y2'; Log = 'middle button -> Y' }
            @{ Name = 'a click on a data pack lists its opponents'; Steps = 'go 240,445 2500'; Shot = 'sim_pack'; Log = 'click on list row 2' }
            @{ Name = 'opponents: a hover on row 3 selects it'; Steps = 'hover 220,480 700'; LogRx = 'mouse menu: list row 2 \(' }
            @{ Name = 'opponents: a hover on row 2 selects it'; Steps = 'hover 220,375 700'; LogRx = 'mouse menu: list row 1 \(' }
            @{ Name = 'opponents: a hover on row 1 selects it'; Steps = 'hover 220,270 700'; LogRx = 'mouse menu: list row 0 \(' }
            @{ Name = 'opponents: a hover on row 3 selects it'; Steps = 'hover 220,480 700'; LogRx = 'mouse menu: list row 2 \(' }

            @{ Name = 'a click on an opponent shows the map list'; Steps = 'go 220,375 3000'; Shot = 'sim_opp'; Log = 'click on list row 1' }
            @{ Name = 'maps: a hover on row 3 selects it'; Steps = 'hover 240,457 700'; LogRx = 'mouse menu: list row 2 \(' }
            @{ Name = 'maps: a hover on row 4 selects it'; Steps = 'hover 240,562 700'; LogRx = 'mouse menu: list row 3 \(' }
            @{ Name = 'maps: a hover on row 2 selects it'; Steps = 'hover 240,352 700'; LogRx = 'mouse menu: list row 1 \(' }
            @{ Name = 'maps: a hover on row 1 selects it'; Steps = 'hover 240,247 700'; LogRx = 'mouse menu: list row 0 \(' }

            @{ Name = 'a click on a map asks "Begin combat simulation?"'; Steps = 'go 240,352 2500'; Shot = 'sim_map'; Buttons = @('6', '7') }
            @{ Name = 'NO comes back to the map list'; Steps = 'press 731,382 2000'; Shot = 'sim_no'; TopOpen = $true }
            @{ Name = 'A on the map, YES starts the simulation'; Steps = 'pad:space,wait:2.5; press 546,382 500; waitlog:picture: gameplay,60; wait 5000'; Shot = 'sim_battle'; Show = $true; LogRx = 'picture: gameplay'; TopOpen = $false }
            @{ Name = 'START asks "Terminate battle simulation?"'; Steps = 'pad:enter,wait:2.5'; Shot = 'sim_pause'; TopOpen = $true; Buttons = @('1', '2') }
            @{ Name = 'the question: a hover on OK focuses it'; Steps = 'hover 763,409 600; hover 513,409 800'; Log = 'focus 1 at' }
            @{ Name = 'the question: a hover on CANCEL focuses it'; Steps = 'hover 763,409 800'; Log = 'focus 2 at' }
            @{ Name = 'the question: the pointer going back and forth between the buttons keeps the game running'; Steps = 'hover 513,409 300; hover 763,409 300; hover 513,409 300; hover 763,409 300; hover 513,409 300; hover 763,409 300; hover 513,409 300'; TopOpen = $true }
            @{ Name = 'CANCEL goes on with the simulation'; Steps = 'press 763,409 2000'; Shot = 'sim_cancel'; TopOpen = $false }
            @{ Name = 'START again, OK ends the simulation'; Steps = 'pad:enter,wait:2.5; press 513,409 6000'; Shot = 'sim_end'; Show = $true; LogRx = 'picture: menus'; State = @{ top_vtable = '82044758'; focus = '1771' } }
        )
    }
    @{
        Name = 'PAINT COLOR: ALL, every row opens its screen'
        BackYes = $true
        Enter = 'press 1119,424 3500; press 181,272 3500; press 200,166 2500; press 200,210 2500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'ALL lists COLOR SET, PATTERN, MAIN, SUB, SUPPORT, OPTIONAL, JOINT, DEVICE'; Steps = 'wait 100'; Buttons = @('1FB8', '1FB9', '1FBA', '1FBB', '1FBC', '1FBD', '1FBE', '1FBF') }
            @{ Name = 'every row takes the focus on hover'; HoverAll = $true }
            @{ Name = 'COLOR SET opens its screen, B returns'; Steps = 'press 200,235 2500'; ButtonsNot = @('1FB8'); Shot = 'pc_COLOR_SET'; BackTo = '1FB8' }
            @{ Name = 'PATTERN opens its screen, B returns'; Steps = 'press 200,289 2500'; ButtonsNot = @('1FB9'); Shot = 'pc_PATTERN'; BackTo = '1FB9' }
            @{ Name = 'MAIN opens its screen, B returns'; Steps = 'press 200,343 2500'; ButtonsNot = @('1FBA'); Shot = 'pc_MAIN'; BackTo = '1FBA' }
            @{ Name = 'SUB opens its screen, B returns'; Steps = 'press 200,397 2500'; ButtonsNot = @('1FBB'); Shot = 'pc_SUB'; BackTo = '1FBB' }
            @{ Name = 'SUPPORT opens its screen, B returns'; Steps = 'press 200,451 2500'; ButtonsNot = @('1FBC'); Shot = 'pc_SUPPORT'; BackTo = '1FBC' }
            @{ Name = 'OPTIONAL opens its screen, B returns'; Steps = 'press 200,505 2500'; ButtonsNot = @('1FBD'); Shot = 'pc_OPTIONAL'; BackTo = '1FBD' }
            @{ Name = 'JOINT opens its screen, B returns'; Steps = 'press 200,559 2500'; ButtonsNot = @('1FBE'); Shot = 'pc_JOINT'; BackTo = '1FBE' }
            @{ Name = 'DEVICE opens its screen, B returns'; Steps = 'press 200,613 2500'; ButtonsNot = @('1FBF'); Shot = 'pc_DEVICE'; BackTo = '1FBF' }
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
        Name = 'SCHEMATICS from the ACSIS menu: COPY'
        Enter = 'press 1119,424 3500; press 181,484 3000'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'a click on a row opens its menu'; Steps = 'hover 600,295 600; go 600,295 2000'; Shot = 'sm_menu'; Show = $true; LogRx = 'mouse menu: click on list row 0' }
            @{ Name = 'COPY opens its dialog'; Steps = 'pad:s,wait:0.8,space,wait:2.5'; Shot = 'sm_copy'; Show = $true; Buttons = @('1398', '1399', '139B', '139C') }
            @{ Name = 'OK with the same name says that the name is identical'; Steps = 'padto:139B; pad:space,wait:2'; Shot = 'sm_same'; Show = $true; State = @{ top_vtable = '82047908' } }
            @{ Name = 'a click where OK is closes the message, and does not bring it up again'; Steps = 'go 644,483 2000'; AllowMiss = $true; Shot = 'sm_click'; Show = $true; State = @{ top_vtable = '82045718' } }
            @{ Name = 'a click on OK now brings the message up again'; Steps = 'go 644,483 2000'; State = @{ top_vtable = '82047908' } }
            @{ Name = 'a right click closes the message only'; Steps = 'right 644,483 2000'; State = @{ top_vtable = '82045718' } }
            @{ Name = 'CANCEL goes back to the schematics'; Steps = 'go 812,483 2000'; Log = 'mouse menu: pressed 139C' }
        )
    }
    @{
        Name = 'ON-SCREEN KEYBOARD: every key, on AC NAME'
        Enter = 'press 1119,424 3500; press 181,484 3000; pad:space,wait:2,s,wait:0.8,space,wait:2.5'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'AC NAME brings up the keyboard, with the name on it'; Steps = 'padto:1398; pad:space,wait:1.5'; LogRx = "overlay: keyboard, key \S+, text '[^']+'" }
            @{ Name = 'X deletes the name'; Steps = $emptyName; LogRx = "overlay: keyboard, key \S+, text ''" }
            @{ Name = 'pad: every key of the number row'; Steps = (PadType '1234567890'); LogRx = "key 0, text '1234567890'" }
            @{ Name = 'pad: a name ends at twelve letters'; Steps = (PadType '123'); LogRx = "text '123456789012'"; NoLogRx = "text '1234567890123" }
            @{ Name = 'pad: every key of the first letter row'; Steps = "$emptyName; $(PadType 'qwertyuiop')"; LogRx = "key p, text 'qwertyuiop'" }
            @{ Name = 'pad: every key of the second letter row'; Steps = "$emptyName; $(PadType 'asdfghjkl-')"; LogRx = "key -, text 'asdfghjkl-'" }
            @{ Name = 'pad: every key of the third letter row'; Steps = "$emptyName; $(PadType "zxcvbnm,.'")"; LogRx = "key ', text 'zxcvbnm,\.''" }
            @{ Name = 'pad: Y (SHIFT) makes the next letter a capital, first letter row'; Steps = "$emptyName; $(PadType 'qwertyuiop' 'k,')"; LogRx = "(?-i)key p, text 'QWERTYUIOP'" }
            @{ Name = 'pad: capitals of the second letter row'; Steps = "$emptyName; $(PadType 'asdfghjkl' 'k,')"; LogRx = "(?-i)key l, text 'ASDFGHJKL'" }
            @{ Name = 'pad: capitals of the third letter row'; Steps = "$emptyName; $(PadType 'zxcvbnm' 'k,')"; LogRx = "(?-i)key m, text 'ZXCVBNM'" }
            @{ Name = 'pad: the keys SHIFT and SPACE'; Steps = "$emptyName; padkey:SHIFT; pad:space,wait:0.2; padkey:a; pad:space,wait:0.2; padkey:SPACE; pad:space,wait:0.2; padkey:a; pad:space,wait:0.5"; LogRx = "key a, text 'A a'" }
            @{ Name = 'pad: CANCEL closes the keyboard and leaves the name'; Steps = 'padkey:CANCEL; pad:space,wait:1.5; padto:1398; pad:space,wait:1.5'; LogRx = @('overlay: closed \(cancelled\)', "overlay: keyboard, key \S+, text '(?!A a')[^']+'") }
            @{ Name = 'pad: OK keeps the name typed: it is there again'; Steps = "$emptyName; $(PadType 'test-1'); padkey:OK; pad:space,wait:1.5; padto:1398; pad:space,wait:1.5"; LogRx = "(?s)overlay: closed \(accepted\).*overlay: keyboard, key \S+, text 'test-1'" }
            @{ Name = 'mouse: every key of the number row'; Steps = "$emptyName; $(MouseType 0 '1234567890')"; AllowMiss = $true; LogRx = "text '1234567890'" }
            @{ Name = 'mouse: every key of the first letter row'; Steps = "$emptyName; $(MouseType 1 'qwertyuiop')"; AllowMiss = $true; LogRx = "text 'qwertyuiop'" }
            @{ Name = 'mouse: every key of the second letter row'; Steps = "$emptyName; $(MouseType 2 'asdfghjkl-')"; AllowMiss = $true; LogRx = "text 'asdfghjkl-'" }
            @{ Name = 'mouse: every key of the third letter row'; Steps = "$emptyName; $(MouseType 3 "zxcvbnm,.'")"; AllowMiss = $true; LogRx = "text 'zxcvbnm,\.''" }
            @{ Name = 'B closes the keyboard, and the new name typed before is still there'; Steps = 'pad:backspace,wait:1.5; padto:1398; pad:space,wait:1.5; pad:backspace,wait:1.5'; LogRx = "(?s)overlay: closed \(cancelled\).*overlay: keyboard, key \S+, text 'test-1'.*overlay: closed \(cancelled\)" }
            @{ Name = 'CANCEL goes back to the schematics'; Steps = 'padto:139B; pad:d,wait:0.4,space,wait:2'; ButtonsNot = @('1398') }
        )
    }
    @{
        Name = 'SCHEMATICS list: Y and X'
        Enter = 'press 1119,262 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'Y (FULL)'; Steps = 'middle 640,360 1500'; Shot = 'btn_sch_y'; Log = 'middle button -> Y' }
            @{ Name = 'Y again (LIST)'; Steps = 'middle 640,360 1500'; Log = 'middle button -> Y' }
            @{ Name = 'X (SORT)'; Steps = 'x1 640,360 1500'; Shot = 'btn_sch_x'; Log = 'side button 1 -> X' }
        )
    }
    @{
        Name = 'ACSIS assembly: X part window and the TUNE page'
        Enter = 'press 1119,424 3500; press 180,234 3500'
        EnterState = @{ garage_page = 0 }
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'X opens the part window'; Steps = 'hover 150,176 400; x1 640,360 1800'; Shot = 'btn_asm_x'; Log = 'side button 1 -> X' }
            @{ Name = 'B closes it'; Steps = 'pad:backspace,wait:1.5'; State = @{ garage_page = 0 } }
            @{ Name = 'TUNE page'; Steps = (Dot 4); State = @{ garage_page = 4 }; Buttons = @('438', '439') }
            @{ Name = 'TUNE: the first button (AUTO) asks (OK, CANCEL)'; Steps = 'press 350,357 2000'; Shot = 'tune_panel'; Show = $true; Buttons = @('1', '2'); State = @{ garage_page = '4'; focus = '2' } }
        )
    }
    @{
        Name = 'ACSIS assembly: part window (SELL, DISPLAY, arrows)'
        Enter = 'press 1119,424 3500; press 180,234 3500; hover 150,176 400; x1 640,360 2000'
        EnterState = @{ garage_page = 0 }
        LeaveTo = 'BC2'
        Cases = @(
            @{ Name = 'the part window is the dialog the mouse works on (SELL and DISPLAY)'; Steps = 'wait 100'; Shot = 'pw_open'; Show = $true; Buttons = @('44C', '44D') }
            @{ Name = 'hover DISPLAY focuses it'; Steps = 'hover 625,515 500'; LogRx = 'mouse menu: focus 44D at' }
            @{ Name = 'hover SELL focuses it'; Steps = 'hover 625,454 500'; LogRx = 'mouse menu: focus 44C at' }
            @{ Name = 'right arrow shows the next part'; Steps = 'go 530,387 1200'; Log = 'part window arrow right'; Shot = 'pw_right' }
            @{ Name = 'left arrow shows the previous part'; Steps = 'go 247,387 1200'; Log = 'part window arrow left'; Shot = 'pw_left' }
            @{ Name = 'DISPLAY on an equipped part answers with the game''s message'; Steps = 'press 625,515 1500'; Shot = 'pw_display'; Buttons = @('1') }
            @{ Name = 'its OK closes the message'; Steps = 'press 638,382 1500'; ButtonsNot = @('1'); Buttons = @('44C', '44D'); Shot = 'pw_display_ok' }
            @{ Name = 'DISPLAY again, and the pad A closes the message'; Steps = 'press 625,515 1500; pad:wait:1.5,space,wait:1.5'; ButtonsNot = @('1'); Buttons = @('44C', '44D'); Shot = 'pw_display_a' }
            @{ Name = 'SELL, then NO closes the question'; Steps = 'press 625,454 1800; press 733,440 1500'; Buttons = @('44C', '44D'); Shot = 'pw_sell_no2' }
            # (YES sells the part though it is equipped: the AC is then "DATA ONLY" and the game does not let the player out of ACSIS with it)
            @{ Name = 'SELL, then YES sells the part'; Steps = 'press 625,454 1800; press 542,440 2000'; Shot = 'pw_sell_yes'; Buttons = @('44C', '44D') }
            @{ Name = 'the button is BUY now, and asks "Purchase?"'; Steps = 'press 625,454 1800'; Shot = 'pw_sell'; Buttons = @('44E', '44F') }
            @{ Name = 'B answers it and the window is back'; Steps = 'pad:backspace,wait:1.5'; Shot = 'pw_sell_no'; Buttons = @('44C', '44D') }
            @{ Name = 'BUY, then OK buys it back'; Steps = 'press 625,454 1800; press 542,440 2000'; Shot = 'pw_buy_ok'; Buttons = @('44C', '44D') }
            @{ Name = 'the AC is whole again: the game lets the player out to the mission menu'; Steps = 'wait 100'; BackTo = 'BC2' }
        )
    }
    @{
        Name = 'ACSIS assembly: tuning'
        Enter = 'press 1119,424 3500; press 180,234 3500; ' + (PadPage 4)
        EnterState = @{ garage_page = 4 }
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'TUNE offers AUTO and MANUAL'; Steps = 'wait 100'; Buttons = @('438', '439'); Show = $true }
            @{ Short = $true; Name = 'AUTO asks "Perform auto-tuning?"'; Steps = 'press 392,357 1800'; Shot = 'tune_auto_ask'; Show = $true; Buttons = @('1', '2'); State = @{ garage_page = '4'; focus = '2' } }
            @{ Short = $true; Name = 'CANCEL goes back to AUTO / MANUAL'; Steps = 'press 730,382 1500'; Buttons = @('438', '439') }
            @{ Name = 'MANUAL opens the tuning rows'; Steps = 'press 392,420 2000'; Shot = 'tune_manual'; Show = $true; Buttons = @('42E', '435'); State = @{ garage_focus = '42E' } }
            @{ Name = 'MANUAL: hover ATTACK focuses it'; Steps = 'hover 178,245 1800'; Shot = 'tune_h_ATTACK'; LogRx = @('mouse menu: focus 42F at', 'mouse menu: focus 42F at \(178,244\)') }
            @{ Name = 'MANUAL: hover ACQUISITION focuses it'; Steps = 'hover 178,307 1800'; Shot = 'tune_h_ACQUISITION'; LogRx = @('mouse menu: focus 430 at', 'mouse menu: focus 430 at \(178,307\)') }
            @{ Name = 'MANUAL: hover PRIMAL ARMOR focuses it'; Steps = 'hover 178,367 1800'; Shot = 'tune_h_PRIMAL_ARMOR'; LogRx = @('mouse menu: focus 431 at', 'mouse menu: focus 431 at \(178,367\)') }
            @{ Name = 'MANUAL: hover BOOST focuses it'; Steps = 'hover 178,427 1800'; Shot = 'tune_h_BOOST'; LogRx = @('mouse menu: focus 432 at', 'mouse menu: focus 432 at \(178,427\)') }
            @{ Name = 'MANUAL: hover SPECIAL BOOST focuses it'; Steps = 'hover 178,487 1800'; Shot = 'tune_h_SPECIAL_BOOST'; LogRx = @('mouse menu: focus 433 at', 'mouse menu: focus 433 at \(178,487\)') }
            @{ Name = 'MANUAL: hover MOBILITY focuses it'; Steps = 'hover 178,546 1800'; Shot = 'tune_h_MOBILITY'; LogRx = @('mouse menu: focus 434 at', 'mouse menu: focus 434 at \(178,546\)') }
            @{ Name = 'MANUAL: hover STEADINESS focuses it'; Steps = 'hover 178,606 1800'; Shot = 'tune_h_STEADINESS'; LogRx = @('mouse menu: focus 435 at', 'mouse menu: focus 435 at \(178,606\)') }
            @{ Name = 'MANUAL: hover CAPACITY focuses it'; Steps = 'hover 178,183 1800'; Shot = 'tune_h_CAPACITY'; LogRx = @('mouse menu: focus 42E at', 'mouse menu: focus 42E at \(178,183\)') }
            @{ Name = 'MANUAL: the wheel, with the pointer on no row, moves down two rows, one for each notch'; Steps = 'hover 900,30 600; wheel -2 1200'; State = @{ garage_focus = '430' } }
            @{ Name = 'MANUAL: the wheel moves back up'; Steps = 'wheel 2 1200'; State = @{ garage_focus = '42E' } }
            @{ Name = 'MANUAL: ATTACK opens its tuning panel'; Steps = 'press 178,245 2000'; Buttons = @('43B', '43C', '43D', '43E'); State = @{ garage_focus = '42F' }; Shot = 'tune_p_ATTACK' }
            @{ Name = 'ATTACK panel: B goes back to the rows'; Steps = 'wait 1500; pad:backspace,wait:2.5'; Buttons = @('42E', '435'); Shot = 'tune_pb_ATTACK' }
            @{ Name = 'MANUAL: ACQUISITION opens its tuning panel'; Steps = 'press 178,307 2000'; Buttons = @('43B', '43C', '43D', '43E'); State = @{ garage_focus = '430' }; Shot = 'tune_p_ACQUISITION' }
            @{ Name = 'ACQUISITION panel: B goes back to the rows'; Steps = 'wait 1500; pad:backspace,wait:2.5'; Buttons = @('42E', '435'); Shot = 'tune_pb_ACQUISITION' }
            @{ Name = 'MANUAL: PRIMAL ARMOR opens its tuning panel'; Steps = 'press 178,367 2000'; Buttons = @('43B', '43C', '43D', '43E'); State = @{ garage_focus = '431' }; Shot = 'tune_p_PRIMAL_ARMOR' }
            @{ Name = 'PRIMAL ARMOR panel: B goes back to the rows'; Steps = 'wait 1500; pad:backspace,wait:2.5'; Buttons = @('42E', '435'); Shot = 'tune_pb_PRIMAL_ARMOR' }
            @{ Name = 'MANUAL: BOOST opens its tuning panel'; Steps = 'press 178,427 2000'; Buttons = @('43B', '43C', '43D', '43E'); State = @{ garage_focus = '432' }; Shot = 'tune_p_BOOST' }
            @{ Name = 'BOOST panel: B goes back to the rows'; Steps = 'wait 1500; pad:backspace,wait:2.5'; Buttons = @('42E', '435'); Shot = 'tune_pb_BOOST' }
            @{ Name = 'MANUAL: SPECIAL BOOST opens its tuning panel'; Steps = 'press 178,487 2000'; Buttons = @('43B', '43C', '43D', '43E'); State = @{ garage_focus = '433' }; Shot = 'tune_p_SPECIAL_BOOST' }
            @{ Name = 'SPECIAL BOOST panel: B goes back to the rows'; Steps = 'wait 1500; pad:backspace,wait:2.5'; Buttons = @('42E', '435'); Shot = 'tune_pb_SPECIAL_BOOST' }
            @{ Name = 'MANUAL: MOBILITY opens its tuning panel'; Steps = 'press 178,546 2000'; Buttons = @('43B', '43C', '43D', '43E'); State = @{ garage_focus = '434' }; Shot = 'tune_p_MOBILITY' }
            @{ Name = 'MOBILITY panel: B goes back to the rows'; Steps = 'wait 1500; pad:backspace,wait:2.5'; Buttons = @('42E', '435'); Shot = 'tune_pb_MOBILITY' }
            @{ Name = 'MANUAL: STEADINESS opens its tuning panel'; Steps = 'press 178,606 2000'; Buttons = @('43B', '43C', '43D', '43E'); State = @{ garage_focus = '435' }; Shot = 'tune_p_STEADINESS' }
            @{ Name = 'STEADINESS panel: B goes back to the rows'; Steps = 'wait 1500; pad:backspace,wait:2.5'; Buttons = @('42E', '435'); Shot = 'tune_pb_STEADINESS' }
            @{ Name = 'MANUAL: CAPACITY opens the tuning panel'; Steps = 'press 178,183 2000'; Shot = 'tune_panel2'; Show = $true; Buttons = @('43B', '43C', '43D', '43E'); State = @{ focus = '43B'; garage_focus = '42E' } }
            @{ Name = 'tuning panel: a click on a bar sets it'; Steps = 'go 300,298 1200'; Shot = 'tune_bar'; Settle = 500; LogRx = @('tuning bar 0 \d+ -> \d+', 'mouse menu: tuning bar 0 50 -> 16 \(-34\)', 'state: value 43B 42 / 309') }
            @{ Name = 'tuning panel: a click on the same bar further right'; Steps = 'go 560,298 1200'; Settle = 500; LogRx = @('tuning bar 0 \d+ -> \d+', 'mouse menu: tuning bar 0 16 -> 42 \(\+26\)', 'state: value 43B 16 / 309') }
            @{ Name = 'tuning panel: the right arrow steps the bar by one'; Steps = 'go 664,298 1200'; Settle = 500; LogRx = @('tuning bar 0 \d+ -> \d+ \(\+1\)', 'mouse menu: tuning bar 0 42 -> 43 \(\+1\)', 'state: value 43B 15 / 309', 'state: value 43B x571') }
            @{ Name = 'tuning panel: the left arrow steps it back'; Steps = 'go 120,298 1200'; Settle = 500; LogRx = @('tuning bar 0 \d+ -> \d+ \(-1\)', 'mouse menu: tuning bar 0 43 -> 42 \(-1\)', 'state: value 43B 16 / 309', 'state: value 43B x561') }
            @{ Name = 'tuning panel: a click on the second bar'; Steps = 'go 400,392 1200'; Settle = 500; LogRx = @('tuning bar 1 \d+ -> \d+', 'mouse menu: focus 43C at \(400,392\)', 'mouse menu: tuning bar 1 50 -> 26 \(-24\)', 'state: value 43C 40 / 309') }
            @{ Name = 'tuning panel: a click on the third bar'; Steps = 'go 400,486 1200'; Settle = 500; LogRx = @('tuning bar 2 \d+ -> \d+', 'mouse menu: focus 43D at \(400,486\)', 'mouse menu: tuning bar 2 0 -> 26 \(\+26\)', 'state: value 43D 14 / 309') }
            @{ Name = 'tuning panel: a click on the fourth bar'; Steps = 'go 400,580 1200'; Settle = 500; LogRx = @('tuning bar 3 \d+ -> \d+', 'mouse menu: focus 43E at \(400,580\)', 'mouse menu: tuning bar 3 0 -> 26 \(\+26\)', 'state: value 43E 0 / 309') }
            @{ Name = 'tuning panel: B asks "Discard tuning adjustments?"'; Steps = 'pad:backspace,wait:1.5'; Shot = 'tune_discard'; Buttons = @('1', '2') }
            @{ Name = 'CANCEL keeps the panel'; Steps = 'press 731,382 1500'; Buttons = @('43B', '43E') }
            @{ Name = 'B and OK discard the changes and go back to the rows'; Steps = 'pad:backspace,wait:1.5; press 546,382 2000'; Buttons = @('42E', '435') }
        )
    }
    @{
        Name = 'SCHEMATICS list: Y with the pad'
        Enter = 'press 1119,262 3500'
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'pad Y (FULL)'; Steps = 'wait 1500; pad:k,wait:2'; Shot = 'pad_sch_y1'; Buttons = @('1392', '1397') }
            @{ Short = $true; Name = 'pad Y again (LIST)'; Steps = 'pad:k,wait:2'; Shot = 'pad_sch_y2'; State = @{ top_vtable = '82029058'; focus = '1388' } }
        )
    }
    @{
        Name = 'ACSIS assembly: STABILIZER manual rows, asserted'
        # (This group is the last before the title group: AUTO and REMOVE ALL change the AC's stabilizers, which the groups after it would see.)
        Enter = 'press 1119,424 3500; press 180,234 3500; ' + (PadPage 3)
        EnterState = @{ garage_page = 3 }
        LeaveTo = 'BC2'
        Cases = @(
            @{ Short = $true; Name = 'MANUAL lists the slot selector, the four rows, REMOVE ALL and >>TUNE'; Steps = 'press 392,420 2000'; Buttons = @('413', '97', '98', '99', '9A', '9B', '9C'); Shot = 'stm_open' }
            @{ Name = 'hover row 1 (97) focuses it'; Steps = 'hover 190,216 800'; LogRx = 'mouse menu: focus 97 at'; Shot = 'stm_h1' }
            @{ Name = 'hover row 2 (98) focuses it and shows its part'; Steps = 'hover 190,268 1200'; Shot = 'stm_h2'; LogRx = @('mouse menu: focus 98 at', 'mouse menu: focus 98 at \(190,268\)') }
            @{ Name = 'hover row 3 (99) focuses it'; Steps = 'hover 190,318 1200'; LogRx = 'mouse menu: focus 99 at'; Shot = 'stm_h3' }
            @{ Name = 'hover row 4 (9A) focuses it and shows its part'; Steps = 'hover 190,369 1200'; Shot = 'stm_h4'; LogRx = @('mouse menu: focus 9A at', 'mouse menu: focus 9A at \(190,369\)') }
            @{ Name = 'hover REMOVE ALL (9B) focuses it'; Steps = 'hover 200,416 800'; LogRx = 'mouse menu: focus 9B at'; Shot = 'stm_h5' }
            @{ Name = 'hover >>TUNE (9C) focuses it'; Steps = 'hover 200,465 800'; LogRx = 'mouse menu: focus 9C at'; Shot = 'stm_h6' }
            @{ Name = 'the wheel, with the pointer on no row, moves up two rows, one for each notch'; Steps = 'hover 900,30 600; wheel 2 1200'; LogRx = 'state: menu focus 9A ' }
            @{ Name = 'the wheel moves back down'; Steps = 'wheel -2 1200'; LogRx = 'state: menu focus 9C ' }
            @{ Name = 'the slot selector: the right arrow (from a row) shows the next group'; Steps = 'go 289,177 1800'; Settle = 600; Shot = 'stm_g1'; LogRx = @('STABILIZER group selector arrow -> key 5813', 'garage_page=3 garage_focus=443 ') }
            @{ Name = 'the slot selector: the right arrow again renames the rows'; Steps = 'go 289,177 1800'; Settle = 600; Shot = 'stm_g2'; LogRx = @('STABILIZER group selector arrow -> key 5813', 'garage_page=3 garage_focus=445 ') }
            @{ Name = 'the slot selector: the left arrow steps back'; Steps = 'go 110,177 1800'; Settle = 600; LogRx = @('STABILIZER group selector left arrow -> key 5812', 'garage_page=3 garage_focus=443 '); AllowMiss = $true; Shot = 'stm_g3' }
            @{ Name = 'the slot selector: the left arrow comes back to the first group'; Steps = 'go 110,177 1800'; Settle = 600; LogRx = @('STABILIZER group selector left arrow -> key 5812', 'garage_page=3 garage_focus=442 '); AllowMiss = $true; Shot = 'stm_g0' }
            @{ Name = 'hover row 2 opens the part window'; Steps = 'hover 190,268 1500'; Shot = 'stm_pw'; LogRx = 'mouse menu: focus 98 at \(190,268\)' }
            @{ Name = 'the part window: the right arrow shows the next option'; Steps = 'go 693,578 1500'; Settle = 500; AllowMiss = $true; Shot = 'stm_pwr'; LogRx = @('STABILIZER part window arrow right', 'state: part slot 18 shown HD-HOGIRE-OPT01 fitted GAN01-SS-HSS0') }
            @{ Name = 'the part window: the left arrow shows the equipped one again'; Steps = 'go 412,578 1500'; Settle = 500; AllowMiss = $true; Shot = 'stm_pwl'; LogRx = @('STABILIZER part window arrow left', 'state: part slot 18 shown GAN01-SS-HSS0 fitted GAN01-SS-HSS0') }
            @{ Name = 'a click on the equipped part says it is equipped'; Steps = 'go 560,578 1500'; LogRx = 'STABILIZER part window picture'; Buttons = @('1'); AllowMiss = $true; Shot = 'stm_eq' }
            @{ Name = 'its OK closes the message'; Steps = 'press 638,382 1500'; ButtonsNot = @('1'); Buttons = @('413', '97', '9B'); Shot = 'stm_eq_ok' }
            @{ Name = 'REMOVE ALL asks "Unequip all stabilizers?"'; Steps = 'press 200,416 2000'; Buttons = @('1', '2'); Shot = 'stm_ra' }
            @{ Name = 'CANCEL keeps them'; Steps = 'wait 600; press 731,382 1800'; Buttons = @('413', '97', '9B'); Shot = 'stm_ra_no' }
            @{ Name = 'REMOVE ALL, then OK takes every stabilizer off (row 2 has none now)'; Steps = 'press 200,416 2000; wait 600; press 546,382 2500; hover 190,268 1500'; Buttons = @('413', '97', '9B'); Shot = 'stm_ra_yes'; LogRx = '(?m)state: part slot 18 shown \S+ fitted -\s*$' }
            @{ Name = '>>TUNE goes to the TUNE page'; Steps = 'press 200,465 2500'; State = @{ garage_page = 4 }; Shot = 'stm_tune' }
            @{ Name = 'the STABILIZER page again offers AUTO and MANUAL'; Steps = (Dot 3); State = @{ garage_page = 3 }; Buttons = @('410', '411'); Shot = 'stm_back' }
            @{ Name = 'AUTO asks "Auto-equip stabilizers?"'; Steps = 'press 392,357 1800'; Buttons = @('1', '2'); Shot = 'stm_auto' }
            @{ Name = 'CANCEL closes the question'; Steps = 'wait 600; press 731,382 1800'; ButtonsNot = @('1', '2') }
            @{ Name = 'AUTO, then OK equips stabilizers again (row 2 has one)'; Steps = 'press 392,357 1800; wait 600; press 546,382 3000; go 561,129 1500; press 392,420 2000; hover 190,268 1500'; AllowMiss = $true; Shot = 'stm_auto_ok'; LogRx = '(?m)state: part slot 18 shown \S+ fitted (?!-)\S+\s*$' }
        )
    }
    # (its own group, so it can be run alone: tools\menu_suite.ps1 -Split)
    @{
        Name = 'SPLIT-SCREEN (leaves the mission menu: the suite starts the game over afterwards)'
        Enter = 'press 1118,605 3500; press 210,540 1500; press 545,382 6000; pad:enter,wait:3; wait 1500; press 642,585 3000; press 731,382 3000'
        # (the PLAYER 01 / PLAYER 02 popups keep their buttons' places relative to the row they open from, so they are answered as a
        # player does on the pad: down until PLAYER 01 or PLAYER 02 has the focus, A: padto)
        Cases = @(
            @{ Name = 'the MULTIPLAYER menu is up'; Steps = 'wait 500'; Buttons = @('1B58', '1B5B') }
            @{ Name = 'SPLIT-SCREEN opens'; Steps = 'press 210,288 3000'; ButtonsNot = @('1B58'); Shot = 'mp_split'; Show = $true; BackTo = '1B58' }
            @{ Name = 'SPLIT-SCREEN: CANCEL on the controller prompt goes back to MULTIPLAYER'; Steps = 'press 210,288 3000; press 560,444 2500'; Shot = 'split_cancel'; Buttons = @('1B58', '1B5B') }
            @{ Name = 'SPLIT-SCREEN: START on the pad brings up the setup page'; Steps = 'press 210,288 3000; pad2:enter,wait:2.5'; Shot = 'split_page'; Show = $true; Buttons = @('1C2A', '1C2B', '1C2C', '1C2D', '1C2E'); State = @{ focus = '1C2A' } }
            @{ Name = 'SPLIT-SCREEN page: lists START SCHEMATICS MAP TIME SYSTEM'; Steps = 'wait 100'; Buttons = @('1C2A', '1C2B', '1C2C', '1C2D', '1C2E') }
            @{ Name = 'SPLIT-SCREEN page: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'SPLIT-SCREEN page: SCHEMATICS opens, B returns'; Steps = 'press 210,234 2500'; ButtonsNot = @('1C2A'); Shot = 'split_schem'; BackTo = '1C2A' }
            @{ Name = 'SPLIT-SCREEN page: MAP opens, B returns'; Steps = 'press 210,302 2500'; ButtonsNot = @('1C2A'); Shot = 'split_map'; Show = $true; BackTo = '1C2A' }
            @{ Name = 'SPLIT-SCREEN page: TIME opens, B returns'; Steps = 'press 210,370 2500'; ButtonsNot = @('1C2A'); Shot = 'split_time'; Show = $true; BackTo = '1C2A' }
            @{ Name = 'SPLIT-SCREEN page: MAP right arrow changes the map'; Steps = 'go 210,302 2000; go 640,301 1200'; Shot = 'split_map_r'; LogRx = 'arrow|click'; BackTo = '1C2A' }
            @{ Name = 'SPLIT-SCREEN page: MAP left arrow'; Steps = 'go 210,302 2000; go 353,301 1200'; Shot = 'split_map_l'; BackTo = '1C2A' }
            @{ Name = 'SPLIT-SCREEN page: TIME right arrow'; Steps = 'go 210,370 2000; go 640,369 1200'; Shot = 'split_time_r'; BackTo = '1C2A' }
            @{ Name = 'SPLIT-SCREEN page: TIME left arrow'; Steps = 'go 210,370 2000; go 353,369 1200'; Shot = 'split_time_l'; BackTo = '1C2A' }
            @{ Name = 'SPLIT-SCREEN page: SCHEMATICS, PLAYER 01'; Steps = 'press 210,234 2000; padto:1C34; pad:space,wait:2.5'; Shot = 'split_schem_p1'; Show = $true; BackTo = '1C2A' }
            @{ Name = 'SPLIT-SCREEN page: SCHEMATICS, PLAYER 02 (the second pad is the one that answers)'; Steps = 'press 210,234 2000; padto:1C35; pad2:space,wait:5'; Shot = 'split_schem_p2'; Buttons = @() }
            @{ Name = 'SPLIT-SCREEN page: player 2 presses B and the setup page is back'; Steps = 'pad2:backspace,wait:2'; Buttons = @('1C2A') }
            @{ Name = 'SPLIT-SCREEN page: SYSTEM, PLAYER 01'; Steps = 'press 210,438 2000; padto:1C34; pad:space,wait:2.5'; Shot = 'split_sys_p1'; Show = $true; BackTo = '1C2A' }
            @{ Name = 'SPLIT-SCREEN page: SYSTEM, PLAYER 02'; Steps = 'press 210,438 2000; padto:1C35; pad2:space; waitbtn:2328,15; wait 1500'; Shot = 'split_sys_p2'; Show = $true }
            @{ Name = 'SPLIT-SCREEN page: player 2 presses B and the setup page is back'; Steps = 'pad2:backspace,wait:2'; Buttons = @('1C2A') }
            @{ Name = 'SPLIT-SCREEN page: SYSTEM opens, B returns'; Steps = 'press 210,438 2500'; ButtonsNot = @('1C2A'); Shot = 'split_system'; Show = $true; BackTo = '1C2A' }
            @{ Name = 'SPLIT-SCREEN match: player 2 picks the schematic above the current one'; Steps = 'press 210,234 2000; padto:1C35; pad2:space,wait:5; pad2:up,wait:1,space,wait:1.5,space,wait:3'; Shot = 'split_pick'; Show = $true }
            @{ Name = 'SPLIT-SCREEN match: the setup page shows the pick'; Steps = 'wait 1500'; Shot = 'split_picked'; Show = $true; Buttons = @('1C2A') }
            @{ Name = 'SPLIT-SCREEN match: START asks to commence'; Steps = 'press 210,166 2500'; Shot = 'split_commence'; Show = $true; Buttons = @('6', '7'); State = @{ focus = '6' } }
            @{ Name = 'SPLIT-SCREEN match: YES starts the match'; Steps = 'press 546,382 500; waitlog:picture: gameplay,60; wait 20000'; Shot = 'split_match'; Show = $true; LogRx = 'picture: gameplay'; TopOpen = $false }
            @{ Name = 'SPLIT-SCREEN match: START pauses'; Steps = 'pad:enter,wait:3'; Shot = 'split_pause'; Show = $true; TopOpen = $true }
            @{ Name = 'SPLIT-SCREEN match: OK ends the match and the setup page is back'; Steps = 'press 513,409 500; waitbtn:1C2A,60; wait 3000'; Shot = 'split_end'; Show = $true; Buttons = @('1C2A') }
            @{ Name = 'SPLIT-SCREEN page: B returns to MULTIPLAYER'; Steps = 'wait 100'; BackTo = '1B58' }
        )
    }
    @{
        Name = 'Title menu and MULTIPLAYER (leaves the mission menu: the suite starts the game over afterwards)'
        Enter = 'press 1118,605 3500; press 210,540 1500; press 545,382 6000; pad:enter,wait:3'
        Cases = @(
            @{ Name = 'START at PRESS START brings up the title menu'; Steps = 'wait 1500'; Buttons = @('1F4', '1F5', '1F6'); Shot = 'title1' }
            @{ Name = 'every title button takes the focus on hover'; HoverAll = $true }
            # (the game loads the MULTIPLAYER menu's texts with this question, before the menu itself comes up: ONLINE's help line is checked here)
            @{ Name = 'MULTIPLAYER asks "Load game progress data?", and ONLINE''s help line names the matchmaking server'; Steps = 'press 642,585 3000'; Buttons = @('6', '7'); Shot = 'mp0'; LogRx = "state: text 10120 'Play over the internet, through a matchmaking server'" }
            @{ Name = 'hover NO focuses it'; Steps = 'hover 731,382 500'; Log = 'focus 7' }
            @{ Name = 'NO opens the MULTIPLAYER menu'; Steps = 'press 731,382 3000'; Buttons = @('1B58', '1B5B'); Shot = 'mp1' }
            @{ Name = 'MULTIPLAYER: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'SYSTEM LINK opens'; Steps = 'press 210,226 3000'; ButtonsNot = @('1B58'); Shot = 'mp_link'; Show = $true; BackTo = '1B58' }
            @{ Name = 'SYSTEM LINK: every button takes the focus on hover'; Open = 'press 210,226 3000'; HoverAll = $true; Show = $true }
            @{ Name = 'SYSTEM LINK: ENTER MATCH opens'; Steps = 'press 210,171 3000'; Shot = 'link_enter'; Show = $true; BackTo = '1B58' }
            @{ Name = 'SYSTEM LINK: CREATE MATCH opens'; Steps = 'press 210,226 3000; press 210,250 3000'; Shot = 'link_create'; Show = $true; BackTo = '1B58' }
            @{ Name = 'SYSTEM opens'; Steps = 'press 210,350 3000'; ButtonsNot = @('1B58'); Shot = 'mp_system'; Show = $true; BackTo = '1B58' }
            # (ONLINE is the last case: its B does not come back to this menu in a way the suite can follow, so the game is started over after it)
            @{ Name = 'ONLINE opens'; Steps = 'press 210,163 3000'; ButtonsNot = @('1B58'); Shot = 'mp_online' }
            @{ Name = 'ONLINE: every button takes the focus on hover'; HoverAll = $true }
            @{ Name = 'ONLINE: RANKED MATCH brings up its form, on 1 VS 1'; Steps = 'press 210,161 3500'; Shot = 'on_ranked'; LogRx = "overlay: ranked form, row \d col \d, server '[^']*', port \d+, error '[^']*', match '1 VS 1'" }
            @{ Name = 'ranked form: MATCH goes right to 4 PILOTS and 8 PILOTS, and left again'; Steps = "padovl:w,row 0 ; padovl:s,row 1 ; padovl:d,match '4 PILOTS'; padovl:d,match '8 PILOTS'; padovl:a,match '4 PILOTS'; padovl:a,match '1 VS 1'"; LogRx = "match '8 PILOTS'" }
            @{ Name = 'ranked form: B closes it, and nothing is searched for'; Steps = 'pad:backspace,wait:1.8'; LogRx = 'overlay: closed \(cancelled\)'; NoLogRx = 'ranked: waiting'; Buttons = @('1B6C', '1B6F') }
            @{ Name = 'ONLINE: TRADE brings up the connect form, and CANCEL goes back to the menu'; Steps = 'hover 210,284 900; press 210,284 2500; padovl:s,row 1 ; padovl:d,col 1; pad:space,wait:1.8'; LogRx = @('online: TRADE pressed', 'overlay: connect form, row \d col \d, server', 'overlay: closed \(cancelled\)'); NoLogRx = 'needs Xbox Live'; Buttons = @('1B6C', '1B6E', '1B6F') }
            @{ Name = 'the server on CUSTOM MATCH''s form answers'; Steps = 'press 210,222 3500; press 210,259 3500; server:acmp.duckdns.org; wait 3000; padovl:backspace,^closed; wait 1500; pad:backspace,wait:2.5'; LogRx = @('overlay: connect form, row \d col \d, server ''acmp\.duckdns\.org''', 'matchmaking: (\d+|No) matches listed'); Buttons = @('1B6C', '1B6D', '1B6E', '1B6F') }
            @{ Name = 'ONLINE: LEADERBOARDS asks which of the two rankings'; Steps = 'press 210,346 2500'; LogRx = "overlay: LEADERBOARDS, row 0, button -?\d+, of 2: '1 VS 1'" }
            @{ Name = 'ONLINE: 1 VS 1 opens the ranking'; Steps = 'pad:space,wait:4.5'; Shot = 'on_board'; Log = 'leaderboards: 1 VS 1'; NoLogRx = $stoodStill }
            @{ Name = 'the ranking: B leaves for the MULTIPLAYER menu'; Steps = 'pad:backspace,wait:2.5'; Buttons = @('1B58', '1B5B') }
            @{ Name = 'ONLINE again, PLAYER MATCH opens its page'; Steps = 'press 210,163 3000; press 210,222 3500'; Shot = 'on_player'; Buttons = @('1B76', '1B77', '1B7A') }
            @{ Name = 'PLAYER MATCH lists QUICK / CUSTOM / CREATE MATCH'; Steps = 'wait 100'; Show = $true; Buttons = @('1B76', '1B77', '1B7A'); State = @{ focus = '1B7A' } }
            @{ Name = 'PLAYER MATCH: every button takes the focus on hover'; HoverAll = $true }
            # (the host form, the connect form and their keys are the port's own overlay (ac4\src\ac4_keyboard.cpp): read from its
            # "overlay:" line, and moved in with the pad as a player does: padovl (a key until the line says so), padkey (an on-screen key))
            @{ Name = 'CREATE MATCH brings up the host form'; Steps = 'press 210,336 3500'; Shot = 'on_create'; LogRx = @("overlay: host form, row \d col \d, server '[^']*', port \d+", 'overlay font: host form: [1-9]\d* texts in the game''s font, 0 in another') }
            @{ Name = 'host form: a click on SERVER opens the keyboard'; Steps = 'go 640,241 2000'; Shot = 'on_host_server'; LogRx = @('overlay: host form, editing SERVER on the keyboard', 'overlay font: host form''s keyboard: [1-9]\d* texts in the game''s font, 0 in another') }
            @{ Name = 'keyboard: B closes it and leaves the host form as it was'; Steps = 'pad:backspace,wait:1.8'; Shot = 'on_host_server_b'; LogRx = 'overlay: host form, row 0 col 0' }
            @{ Name = 'host form: a click on PORT opens the numpad'; Steps = 'go 640,305 2000'; Shot = 'on_numpad'; LogRx = @("overlay: host form, editing PORT on the numpad, key 1, text '\d+'", 'overlay font: host form''s numpad: [1-9]\d* texts in the game''s font, 0 in another') }
            @{ Name = 'numpad: DELETE four times empties the port'; Steps = 'padkey:DELETE; pad:space,wait:0.4,space,wait:0.4,space,wait:0.4,space,wait:0.8'; Shot = 'on_numpad_del'; LogRx = "editing PORT on the numpad, key DELETE, text ''" }
            @{ Name = 'numpad: the keys 5, 0, 0, 3 type the port back'; Steps = 'padkey:5; pad:space,wait:0.4; padkey:0; pad:space,wait:0.4,space,wait:0.4; padkey:3; pad:space,wait:0.8'; Shot = 'on_numpad_5003'; LogRx = "editing PORT on the numpad, key 3, text '5003'" }
            @{ Name = 'numpad: OK keeps the port and shows it on the form'; Steps = 'padkey:OK; pad:space,wait:2'; Shot = 'on_port_5003'; LogRx = "overlay: host form, row \d col \d, server '[^']*', port 5003" }
            @{ Name = 'host form: PORT, DELETE and CANCEL leave the port as it was'; Steps = 'padovl:s,row 1 ; pad:space,wait:1.5; padkey:DELETE; pad:space,wait:0.4; padkey:CANCEL; pad:space,wait:1.5'; Shot = 'on_numpad_cancel'; LogRx = @("key DELETE, text '500'", "overlay: host form, row 1 col 0, server '[^']*', port 5003") }
            @{ Name = 'host form: CANCEL closes it'; Steps = 'padovl:s,row 2 ; padovl:d,col 1; pad:space,wait:1.8'; Shot = 'on_create_cancel'; LogRx = 'overlay: closed \(cancelled\)'; Buttons = @('1B76', '1B77', '1B7A') }
            @{ Name = 'CUSTOM MATCH brings up the connect form'; Steps = 'press 210,259 3500'; Shot = 'on_custom'; LogRx = "overlay: connect form, row \d col \d, server '[^']*', port \d+" }
            @{ Name = 'connect form: a click on SERVER opens the keyboard'; Steps = 'go 640,241 2000'; Shot = 'on_keyboard'; LogRx = 'overlay: connect form, editing SERVER on the keyboard' }
            @{ Name = 'keyboard: a key types into the entry'; Steps = 'padkey:a; pad:space,wait:1'; Shot = 'on_kb_typed'; LogRx = "editing SERVER on the keyboard, key a, text '[^']*a'" }
            @{ Name = 'keyboard: DELETE removes it again'; Steps = 'padkey:DELETE; pad:space,wait:1'; Shot = 'on_kb_del'; LogRx = "editing SERVER on the keyboard, key DELETE, text '([^']*[^a'])?'" }
            # (the keys of this keyboard are another list than a name's: with 123 beside SHIFT. X deletes)
            @{ Name = 'keyboard: every key of the number row types into the server'; Steps = "$(PadType '1234567890'); pad:$((@('l,wait:0.1') * 10) -join ',')"; LogRx = "editing SERVER on the keyboard, key 0, text '[^']*1234567890'" }
            @{ Name = 'keyboard: every key of the first letter row'; Steps = "$(PadType 'qwertyuiop'); pad:$((@('l,wait:0.1') * 10) -join ',')"; LogRx = "editing SERVER on the keyboard, key p, text '[^']*qwertyuiop'" }
            @{ Name = 'keyboard: every key of the second letter row'; Steps = "$(PadType 'asdfghjkl-'); pad:$((@('l,wait:0.1') * 10) -join ',')"; LogRx = "editing SERVER on the keyboard, key -, text '[^']*asdfghjkl-'" }
            @{ Name = 'keyboard: every key of the third letter row'; Steps = "$(PadType "zxcvbnm,.'"); pad:$((@('l,wait:0.1') * 10) -join ',')"; LogRx = "editing SERVER on the keyboard, key ', text '[^']*zxcvbnm,\.''" }
            @{ Name = 'keyboard: a click on the : key types it'; Steps = "go 536,553 400; pad:l,wait:0.3"; LogRx = "editing SERVER on the keyboard, key :, text '[^']*:'" }
            @{ Name = 'keyboard: B closes it and leaves the form as it was'; Steps = 'pad:backspace,wait:1.8'; Shot = 'on_keyboard_b'; LogRx = 'overlay: connect form, row 0 col 0' }
            @{ Name = 'keyboard: the pad alone types an address with a port, and OK puts it on the form'; Steps = "padovl:w,row 0 ; pad:space,wait:1.5; pad:$((@('l,wait:0.1') * 40) -join ','); $(PadType '192.168.1.20:8444'); padkey:OK; pad:space,wait:1.5"; LogRx = "overlay: connect form, row \d col \d, server '192\.168\.1\.20:8444'" }
            # (the form starts with the server it was last given: it is emptied first, on the keys, as a player would)
            @{ Name = 'connect form: CONNECT with no server does not leave the form'; Steps = 'padovl:w,row 0 ; pad:space,wait:1.5; padkey:DELETE; pad:space,wait:0.2,space,wait:0.2,space,wait:0.2,space,wait:0.2,space,wait:0.2,space,wait:0.2,space,wait:0.2,space,wait:0.2,space,wait:0.2,space,wait:0.2,space,wait:0.2,space,wait:0.2,space,wait:0.2,space,wait:0.2,space,wait:0.2,space,wait:0.2,space,wait:0.2,space,wait:0.2,space,wait:0.2,space,wait:0.2,space,wait:0.2,space,wait:0.2,space,wait:0.2,space,wait:0.2; padkey:OK; pad:space,wait:1.5; padovl:s,row 1 ; padovl:a,col 0; pad:space,wait:2.5'; Shot = 'on_connect'; LogRx = "overlay: connect form, row 1 col 0, server '', port \d+, error '.+'" }
            @{ Name = 'connect form: SERVER LIST shows the servers, each with its ping'; Steps = 'padovl:d,col 2; pad:space,wait:6'; LogRx = "overlay: SERVER LIST, row 0, button -?\d+, of [1-9]\d*: '[^']+' '[^']+' '\d+ ms'" }
            @{ Name = 'a server chosen there is on the form'; Steps = 'pad:space,wait:3'; LogRx = "overlay: connect form, row \d col \d, server '[^']+'" }
            @{ Name = 'connect form: CANCEL closes it'; Steps = 'padovl:s,row 1 ; padovl:d,col 1; pad:space,wait:1.8'; Shot = 'on_custom_cancel'; LogRx = 'overlay: closed \(cancelled\)'; Buttons = @('1B76', '1B77', '1B7A') }
            @{ Name = 'the PLAYER MATCH menu answers the mouse again'; Steps = 'hover 210,182 600; hover 210,259 600'; LogRx = 'mouse menu: focus 1B' }
        )
    }
    # (the two screens ONLINE shares with SYSTEM LINK, ENTER MATCH / CREATE MATCH and CREATE MATCH's RULES: which title the game draws on them, by its log)
    @{
        Name = 'pad: the titles of SYSTEM LINK and ONLINE (leaves the mission menu: the suite starts the game over afterwards)'
        Enter = 'press 1118,605 3500; press 210,540 1500; press 545,382 6000; pad:enter,wait:3; wait 1500; press 642,585 3000; press 731,382 3000'
        Cases = @(
            @{ Name = 'SYSTEM LINK has its own title'; Steps = 'press 210,226 3000'; Buttons = @('1B78', '1B79'); LogRx = "state: title of page 3 'SYSTEM LINK'"; NoLogRx = "title of page \d '[^']*MATCH" }
            @{ Name = 'SYSTEM LINK: CREATE MATCH has it too'; Steps = 'press 210,250 3000'; Buttons = @('1B81', '1B84'); LogRx = "state: title of page 6 'SYSTEM LINK'"; NoLogRx = "title of page \d '[^']*MATCH"; BackTo = '1B58' }
            @{ Name = 'ONLINE: CREATE MATCH hosts under the title PLAYER MATCH'; Steps = 'press 210,163 3000; press 210,222 3500; press 210,336 3500; pad:enter; waitbtn:1B84,30; wait 1500'; Buttons = @('1B81', '1B84'); LogRx = @('online: hosting on port', "state: title of page 3 'PLAYER MATCH'", "state: title of page 6 'PLAYER MATCH'"); NoLogRx = "title of page \d '[^']*SYSTEM LINK"; BackTo = '1B58' }
            @{ Name = 'SYSTEM LINK after it has its own title again'; Steps = 'press 210,226 3000'; Buttons = @('1B78', '1B79'); LogRx = "state: title of page 3 'SYSTEM LINK'"; BackTo = '1B58' }
        )
    }
    # (2026-12-19: the game stood still for 3 s each time LEADERBOARDS opened, a second for each of its requests. By pad, so that every full run has it)
    @{
        Name = 'pad: LEADERBOARDS (leaves the mission menu: the suite starts the game over afterwards)'
        Enter = 'press 1118,605 3500; press 210,540 1500; press 545,382 6000; pad:enter,wait:3; wait 1500; press 642,585 3000; press 731,382 3000; press 210,163 3000'
        Cases = @(
            @{ Name = 'TRADE brings up the connect form, and B goes back to the ONLINE menu'; Steps = 'wait 1000; until:s,5,state: .*focus=1B6E\s*$; pad:space,wait:1.5; padovl:backspace,^closed; wait 1500'; LogRx = @('online: TRADE pressed', 'overlay: connect form, row \d col \d, server'); NoLogRx = 'needs Xbox Live'; State = @{ focus = '1B6E' }; Buttons = @('1B6C', '1B6D', '1B6E', '1B6F') }
            @{ Name = 'the server on CUSTOM MATCH''s form answers'; Steps = 'press 210,222 3500; press 210,259 3500; server:acmp.duckdns.org; wait 3000; padovl:backspace,^closed; wait 1500; pad:backspace,wait:2.5'; LogRx = @('overlay: connect form, row \d col \d, server ''acmp\.duckdns\.org''', 'matchmaking: (\d+|No) matches listed'); Buttons = @('1B6C', '1B6D', '1B6E', '1B6F') }
            @{ Name = 'LEADERBOARDS opens the server''s ranking, and the game does not stand still'; Steps = 'press 210,346 2500; pad:space,wait:4.5'; LogRx = $boardCame; NoLogRx = $stoodStill }
            @{ Name = 'down goes to the second pilot'; Steps = 'pad:s,wait:0.8'; LogRx = 'state: board row 1 of \d+' }
            @{ Name = 'down seven rows more scrolls past the eight shown'; Steps = 'pad:s,wait:0.6,s,wait:0.6,s,wait:0.6,s,wait:0.6,s,wait:0.6,s,wait:0.6,s,wait:0.8'; LogRx = '(?s)state: board row 2 of \d+, scroll bar (\d+).*state: board row 8 of \d+(?: \(last\))?, scroll bar (?!\1\b)\d+' }
            @{ Name = 'up goes back a row'; Steps = 'pad:w,wait:0.8'; LogRx = 'state: board row 7 of \d+' }
            @{ Name = 'down reaches the last pilot'; Steps = 'until:s,100,state: board row \d+ of \d+ \(last\)' }
            @{ Name = 'down on the last pilot stays there'; Steps = 'pad:s,wait:0.9'; NoLog = 'state: board row' }
            @{ Name = 'up all the way reaches the first again, scrolled back'; Steps = 'until:w,100,state: board row 0 of \d+' }
            @{ Name = 'up on the first pilot stays there'; Steps = 'pad:w,wait:0.9'; NoLog = 'state: board row' }
            @{ Name = 'B leaves it for the MULTIPLAYER menu, and the game does not stand still'; Steps = 'pad:backspace,wait:2.5'; Buttons = @('1B58', '1B5B'); NoLogRx = $stoodStill }
            @{ Name = 'opened a second time it does not stand still either'; Steps = 'press 210,163 3000; press 210,346 2500; pad:space,wait:4.5'; LogRx = $boardCame; NoLogRx = $stoodStill }
        )
    }
# --- the D-pad round the rows, and the first and last page (written from the reading pass of 2026-12-16, tests\menu_read.ps1) ---
# Each screen: the row it opens on, up from the first row round to the last, down from the last round to the first. Ids are the
# state line's "focus=" ("read: s x9, focus: 2328 2329 ... (goes round)"). The rows between are the reading pass's, not tested here.
# NOT here: the lowest and highest value of each setting: this game logs no setting's value (only its picture shows it).
$padRound = @(
    ,@('SYSTEM menu', 'press 1118,605 3500', '2328', '', '2328', 'SAVE GAME', '2400', 'QUIT TO DESKTOP')
    ,@('SYSTEM: CONTROL OPTIONS', 'press 1118,605 3500; press 210,324 2500', '232F', 's', '2333', 'KEY TYPE', '232F', 'OK')
    ,@('SYSTEM: GAME OPTIONS', 'press 1118,605 3500; press 210,378 2500', '232F', 's', '2332', 'BRIGHTNESS', '232F', 'OK')
    ,@('SYSTEM: VIDEO OPTIONS', 'press 1118,605 3500; press 210,432 2500', '2410', '', '2410', 'DISPLAY MODE', '232F', 'OK')
    ,@('SYSTEM: REGULATIONS', 'press 1118,605 3500; press 210,487 2500', '232D', '', '232D', 'REGULATIONS', '232F', 'OK')
)
foreach ($r in $padRound) {
    $cases = @(@{ Short = $true; Name = "it opens with $($r[2]) highlighted"; Steps = 'wait 1000'; State = @{ focus = $r[2] } })
    if ($r[3]) { $cases += @{ Short = $true; Name = "down reaches $($r[5]), the first row"; Steps = "pad:$($r[3]),wait:0.7"; State = @{ focus = $r[4] } } }
    $cases += @{ Short = $true; Name = "up on the first row goes round to $($r[7]), the last"; Steps = 'pad:w,wait:0.7'; State = @{ focus = $r[6] } }
    $cases += @{ Short = $true; Name = "down on the last row goes round to $($r[5]), the first"; Steps = 'pad:s,wait:0.7'; State = @{ focus = $r[4] } }
    @{ Name = "$($r[0]): the D-pad round the rows"; Enter = $r[1]; LeaveTo = 'BC2'; Cases = $cases }
}
# --- each setting at its lowest and highest value, and one step past each (the values the reading pass found, 2026-12-16) ---
# The game logs a value row's change as "[ac4] state: value <row> <text>" (its label; MOUSE SPEED: its step). Each row: right once,
# left until its lowest, one more left (round: to its highest; stops: nothing), left once, right until its highest, one more right.
# Rows (id, label, how many D-pad downs from the row before, lowest, highest, round|stops), in CONTROL OPTIONS' order down from OK.
# The bars (VIBRATION; GAME OPTIONS' MUSIC, SOUND EFFECTS, VOICE) say their value in percent; BRIGHTNESS says its marker's place on
# its scale ("x439" to "x1056").
$valueRows = @(
    ,@('2333', 'KEY TYPE', 1, 'TYPE A', 'CUSTOM B', 'round')
    ,@('2338', 'VIBRATION', 2, '0', '100', 'stops')
    ,@('2334', 'AUTO-SIGHTING', 1, 'OFF', 'ON', 'round')
    ,@('2335', 'AUTO-BOOST', 1, 'OFF', 'ON', 'round')
    ,@('2336', 'WEAPON AUTO-SWITCH', 1, 'OFF', 'ON', 'round')
    ,@('2430', 'INPUT DEVICE', 1, 'CONTROLLER', 'KEY + CON', 'round')
    ,@('2431', 'MOUSE SPEED', 1, '0', '11', 'stops')
)
function ValueCases($rows) {
$vc = @()
foreach ($r in $rows) {
    $at = { param($v) "state: value $($r[0]) $([regex]::Escape($v))\s*$" }
    $move = (@('pad:s,wait:0.7') * $r[2]) -join '; '
    $vc += @{ Short = $true; Name = "$($r[1]): left to its lowest ($($r[3]))"; Steps = "$move; pad:d,wait:0.8; until:a,130,$(& $at $r[3])"; State = @{ focus = $r[0] } }
    if ($r[5] -eq 'round') { $vc += @{ Short = $true; Name = "$($r[1]): one more left goes round to its highest ($($r[4]))"; Steps = 'pad:a,wait:0.9'; LogRx = "(?m)$(& $at $r[4])" } }
    else { $vc += @{ Short = $true; Name = "$($r[1]): one more left changes nothing (it stays at $($r[3]))"; Steps = 'pad:a,wait:0.9'; NoLog = "state: value $($r[0]) " } }
    $vc += @{ Short = $true; Name = "$($r[1]): right to its highest ($($r[4]))"; Steps = "pad:a,wait:0.8; until:d,130,$(& $at $r[4])" }
    if ($r[5] -eq 'round') { $vc += @{ Short = $true; Name = "$($r[1]): one more right goes round to its lowest ($($r[3]))"; Steps = 'pad:d,wait:0.9'; LogRx = "(?m)$(& $at $r[3])" } }
    else { $vc += @{ Short = $true; Name = "$($r[1]): one more right changes nothing (it stays at $($r[4]))"; Steps = 'pad:d,wait:0.9'; NoLog = "state: value $($r[0]) " } }
}
$vc
}
@{ Name = 'SYSTEM: CONTROL OPTIONS: lowest and highest values'; Enter = 'press 1118,605 3500; press 210,324 2500'; LeaveTo = 'BC2'; Cases = (@(@{ Short = $true; Name = 'it opens with OK (232F) highlighted'; Steps = 'wait 1000'; State = @{ focus = '232F' } }) + @(ValueCases $valueRows)) }
@{ Name = 'SYSTEM: GAME OPTIONS: lowest and highest values'; Enter = 'press 1118,605 3500; press 210,378 2500'; LeaveTo = 'BC2'
   Cases = (@(@{ Short = $true; Name = 'it opens with OK (232F) highlighted'; Steps = 'wait 1000'; State = @{ focus = '232F' } }) + @(ValueCases @(
       ,@('2332', 'BRIGHTNESS', 1, 'x439', 'x1056', 'stops')   # (its marker's place on the scale, in pixels)
       ,@('233D', 'MUSIC', 1, '0', '100', 'stops')
       ,@('233E', 'SOUND EFFECTS', 1, '0', '100', 'stops')
       ,@('233F', 'VOICE', 1, '0', '100', 'stops')))) }
@{
    # An option kept after a restart: AUTO-BOOST set to OFF (the test save has it ON: until 2026-12-21 this set it to ON, which proved nothing),
    # kept with OK and written with SAVE GAME, the game closed and started again (a planned restart, on the same copy of the save), and
    # AUTO-BOOST still OFF there: right turns it ON.
    Name = 'player paths: an option kept after a restart'; Fresh = $true; Enter = 'press 1118,605 3500; press 210,324 2500'; LeaveTo = 'BC2'
    Cases = @(
        @{ Short = $true; Name = 'AUTO-BOOST set to OFF'; Steps = "wait 1000; $((@('pad:s,wait:0.7') * 5) -join '; '); until:d,4,state: value 2335 OFF\s*$"; State = @{ focus = '2335' } }
        @{ Short = $true; Name = 'OK keeps it, and CONTROL OPTIONS closes'; Steps = "$((@('pad:w,wait:0.7') * 5) -join '; '); pad:space,wait:2.5"; State = @{ focus = '232B' } }
        @{ Short = $true; Name = 'SAVE GAME writes it into slot 1'; Steps = 'press 210,162 2500; wait 1000; pad:s,wait:0.8; until:w,40,state: list 23F0 row 0\s*$; pad:space,wait:2; pad:space,wait:4; pad:space,wait:1.5'; State = @{ focus = '23F0' } }
        @{ Short = $true; Name = 'the game is closed and started again (a planned restart)'; Steps = 'restart'; Buttons = @('BC2') }
        @{ Short = $true; Name = 'after the restart AUTO-BOOST is still OFF (right turns it ON)'; Steps = "press 1118,605 3500; press 210,324 2500; wait 1000; $((@('pad:s,wait:0.7') * 5) -join '; '); pad:d,wait:1.2"; LogRx = '(?m)state: value 2335 ON\s*$' }
    )
}
@{
    # The regulation version chosen in SYSTEM: REGULATIONS is part of the save, as on the console: OK keeps it, SAVE GAME writes it, and it is still
    # the chosen one after the game was closed, started again and the save loaded: the screen changes from it (right from 1.20 shows 1.30; from
    # the newest, which the test save has, it shows 1.00).
    Name = 'player paths: the regulation version kept after a restart'; Fresh = $true; Enter = 'press 1118,605 3500; press 210,487 2500'; LeaveTo = 'BC2'
    Cases = @(
        @{ Short = $true; Name = 'the version set to 1.20'; Steps = "wait 1000; pad:d,wait:0.8; until:a,20,state: value 232D Ver 1\.20x\s*$"; State = @{ focus = '232D' } }
        @{ Short = $true; Name = 'OK keeps it, and REGULATIONS closes'; Steps = 'pad:w,wait:0.8; pad:space,wait:3'; State = @{ focus = '232D' }; Buttons = @('2328'); ButtonsNot = @('232F') }
        @{ Short = $true; Name = 'SAVE GAME: slot 1 asks to save there'; Steps = 'press 210,162 2500; wait 1000; pad:s,wait:0.8; until:w,40,state: list 23F0 row 0\s*$; pad:space,wait:1.5'; State = @{ focus = '1' } }
        @{ Short = $true; Name = 'SAVE GAME: OK saves, and the notice closes with A'; Steps = 'pad:space,wait:4; pad:space,wait:1.5'; State = @{ focus = '23F0' } }
        @{ Short = $true; Name = 'the game is closed and started again (a planned restart)'; Steps = 'restart'; Buttons = @('BC2') }
        @{ Short = $true; Name = 'after the restart it is still 1.20 (right shows 1.30)'; Steps = 'press 1118,605 3500; press 210,487 2500; wait 1000; pad:d,wait:1.2'; LogRx = '(?m)state: value 232D Ver 1\.30x\s*$' }
    )
}
@{
    # The console's storage device options are gone: no CHANGE SCHEMATIC / PAINT DATA STORAGE (2341, 2342) in GAME OPTIONS, no CHANGE STORAGE key hint
    # on the save screens (the game sets it as such a screen opens, and the port hides it: said once for each start of the game, so on fresh data).
    Name = 'SYSTEM: no storage device options'; Fresh = $true; Enter = 'press 1118,605 3500'; LeaveTo = 'BC2'
    Cases = @(
        @{ Short = $true; Name = 'GAME OPTIONS has no storage buttons'; Steps = 'wait 700; press 210,378 2500'; Buttons = @('232F', '2331', '2332', '233D', '233E', '233F'); ButtonsNot = @('2341', '2342') }
        @{ Short = $true; Name = 'GAME OPTIONS: up from OK reaches VOICE, the row that took their place'; Steps = 'pad:w,wait:0.8'; State = @{ focus = '233F' } }
        @{ Short = $true; Name = 'SAVE GAME opens without the CHANGE STORAGE hint'; Steps = 'pad:backspace,wait:2; press 210,162 2500'; State = @{ focus = '23F0' }; Shot = 'no_storage_hint' }
    )
}
@{
    # The player's paths by pad: a real save into slot 2, its delete, and a load of slot 1, in the test copy's own folder (never the
    # player's): slot 2 is GAMEDAT0001 there. The save lists log their row ("state: list 23F0 row N"); the questions' OK is 1.
    Name = 'player paths: save, delete, load'; Enter = 'press 1118,605 3500; press 210,162 2500'; LeaveTo = 'BC2'
    Cases = @(
        @{ Short = $true; Name = 'SAVE GAME: slot 2 asks to save there'; Steps = 'wait 1000; pad:s,wait:0.8; until:w,40,state: list 23F0 row 0\s*$; pad:s,wait:0.8; pad:space,wait:1.5'; LogRx = '(?m)state: list 23F0 row 1\s*$'; State = @{ focus = '1' } }
        @{ Short = $true; Name = 'SAVE GAME: OK saves into slot 2 (GAMEDAT0001 is written)'; Steps = 'pad:space,wait:3'; Exists = 'GAMEDAT0001' }
        @{ Short = $true; Name = 'SAVE GAME: the notice afterwards closes with A'; Steps = 'pad:space,wait:1.5'; State = @{ focus = '23F0' } }
        @{ Short = $true; Name = 'DELETE GAME: slot 2 asks to delete it'; Steps = 'pad:backspace,wait:1.5; press 210,270 2500; pad:s,wait:0.8; until:w,40,state: list 23F0 row 0\s*$; pad:s,wait:0.8; pad:space,wait:1.5'; State = @{ focus = '1' } }
        @{ Short = $true; Name = 'DELETE GAME: OK deletes slot 2 (GAMEDAT0001 is gone)'; Steps = 'pad:space,wait:3'; Missing = 'GAMEDAT0001' }
        @{ Short = $true; Name = 'DELETE GAME: the notice afterwards closes with A'; Steps = 'pad:space,wait:1.5'; State = @{ focus = '23F0' } }
        @{ Short = $true; Name = 'LOAD GAME: slot 1 asks to load it'; Steps = 'pad:backspace,wait:1.5; press 210,216 2500; pad:s,wait:0.8; until:w,40,state: list 23F0 row 0\s*$; pad:space,wait:1.5'; State = @{ focus = '1' } }
        @{ Short = $true; Name = 'LOAD GAME: OK loads it (a notice says so)'; Steps = 'pad:space,wait:4'; State = @{ focus = '1' } }
        @{ Short = $true; Name = 'LOAD GAME: the notice closes with A, and the game goes on'; Steps = 'pad:space,wait:3'; Show = $true; Buttons = @('BC3', 'BC2', 'BC4'); TopOpen = $false }
    )
}
$at = { param($v) "state: value 232D $([regex]::Escape($v))\s*$" }
@{
    # (REGULATIONS: the version label, Ver 1.00x to Ver 1.60x and round; the screen's description changes with it)
    Name = 'SYSTEM: REGULATIONS: lowest and highest values'; Enter = 'press 1118,605 3500; press 210,487 2500'; LeaveTo = 'BC2'
    Cases = @(
        @{ Short = $true; Name = 'REGULATIONS: left to its lowest (Ver 1.00x)'; Steps = "wait 1000; pad:d,wait:0.8; until:a,20,$(& $at 'Ver 1.00x')"; State = @{ focus = '232D' } }
        @{ Short = $true; Name = 'REGULATIONS: one more left goes round to its highest (Ver 1.60x)'; Steps = 'pad:a,wait:0.9'; LogRx = "(?m)$(& $at 'Ver 1.60x')" }
        @{ Short = $true; Name = 'REGULATIONS: right to its highest (Ver 1.60x)'; Steps = "pad:a,wait:0.8; until:d,20,$(& $at 'Ver 1.60x')" }
        @{ Short = $true; Name = 'REGULATIONS: one more right goes round to its lowest (Ver 1.00x)'; Steps = 'pad:d,wait:0.9'; LogRx = "(?m)$(& $at 'Ver 1.00x')" }
    )
}
@{
    Name = 'ACSIS assembly: the first and last page'
    Enter = 'press 1119,424 3500; press 180,234 3500'; EnterState = @{ garage_page = 0 }; LeaveTo = 'BC2'
    Cases = @(
        @{ Short = $true; Name = 'LB on the first page (BASE) stays there'; Steps = 'wait 1000; pad:q,wait:1.3'; State = @{ garage_page = 0 } }
        @{ Short = $true; Name = 'RB five times reaches the last page'; Steps = (@('pad:e,wait:1.3') * 5) -join '; '; State = @{ garage_page = 5 } }
        @{ Short = $true; Name = 'RB on the last page stays there'; Steps = 'pad:e,wait:1.3'; State = @{ garage_page = 5 } }
        @{ Short = $true; Name = 'LB five times back to the first page'; Steps = (@('pad:q,wait:1.3') * 5) -join '; '; State = @{ garage_page = 0 } }
    )
}
)

# --- the player's paths: a part changed and applied, and a mission started (by pad, on the copy of the save) ---
# The assembly screen's rows say the part they hold when it changes ("state: value 3E8 <name>": right on HEAD takes the next head).
# B asks "Apply changes to schematic?" (YES 6, NO 7, CANCEL 2). Applied, the next head is the one on the AC: back on the screen,
# left on HEAD gives the head it had before.
@{
    Name = 'player paths: a part changed and applied'; Fresh = $true; Enter = 'press 1119,424 3500; press 180,234 3500'; EnterState = @{ garage_page = 0 }; LeaveTo = 'BC2'
    # (the game says the part the picker shows and the part fitted: "state: part slot 0 shown <name> fitted <name>". Right only shows the next
    # part, A fits it. The names are the test save's)
    Cases = @(
        @{ Short = $true; Name = 'right on HEAD shows the next head, and leaves the fitted one'; Steps = 'wait 1500; pad:d,wait:1.5'; LogRx = '(?m)state: part slot 0 shown GAN01-SS-H fitted SALAUX-HEAD\s*$'; State = @{ garage_focus = '3E8' } }
        @{ Short = $true; Name = 'A fits it'; Steps = 'pad:space,wait:1.5'; LogRx = '(?m)state: part slot 0 shown GAN01-SS-H fitted GAN01-SS-H\s*$' }
        @{ Short = $true; Name = 'B asks to apply (YES first)'; Steps = 'pad:backspace,wait:2'; State = @{ focus = '6' } }
        @{ Short = $true; Name = 'YES applies it and leaves the screen'; Steps = 'pad:space,wait:3'; Buttons = @('FA0') }
        @{ Short = $true; Name = 'back on the screen the new head is still the fitted one, and left shows the head before it'; Steps = 'press 180,234 3500; wait 1500; pad:a,wait:1.5'; LogRx = '(?m)state: part slot 0 shown SALAUX-HEAD fitted GAN01-SS-H\s*$' }
        @{ Short = $true; Name = 'A fits the old head again, and YES keeps it'; Steps = 'pad:space,wait:1.5; pad:backspace,wait:2; pad:space,wait:3'; LogRx = '(?m)state: part slot 0 shown SALAUX-HEAD fitted SALAUX-HEAD\s*$'; Buttons = @('FA0') }
    )
}
# --- the keyboard (Input = 'Keyboard': only with -WithKeyboard; the copy's own keyboard, never a real key) ---
# INPUT DEVICE is the 7th row of CONTROL OPTIONS, down from OK (232F). $kbOn: set to KEY + CON by pad and kept with OK, from the mission
# menu to the SYSTEM menu on CONTROL OPTIONS (232B), as a player turns the keyboard on.
$down7 = (@('pad:s,wait:0.6') * 7) -join '; '; $up7 = (@('pad:w,wait:0.6') * 7) -join '; '
$toDevice = "press 210,324 2500; wait 1000; $down7; until:d,4,state: value 2430 KEY \+ CON\s*$; $up7; pad:space,wait:2.5"
$kbOn = "press 1118,605 3500; $toDevice"
$kbKeys = 'kbto:s,2337; kb:d,wait:0.8; kb:enter,wait:2.5'   # CONTROL OPTIONS: KEYBOARD CONFIGURATION, right of CONTROLLER CONFIGURATION, with the keys
function PadIs([string]$buttons, [string]$rest = 'lt=0 rt=0 l=0,0 r=0,0') { "state: pad buttons=$buttons $rest" }
@{
    Input = 'Keyboard'; Name = 'KEYBOARD: INPUT DEVICE'
    Enter = 'press 1118,605 3500'
    Cases = @(
        @{ Name = 'CONTROLLER: the keys do nothing in the menus'; Steps = 'wait 1000; kb:s,wait:0.4,down,wait:0.4,enter,wait:0.4,backspace,wait:1.5'; NoStateChange = $true; NoLogRx = 'state: pad ' }
        @{ Name = 'KEY + CON, set with the pad and kept with OK'; Steps = $toDevice; State = @{ focus = '232B' }; Toml = @{ mnk_mode = 'true'; ac4_keyboard_only = 'false' } }
        @{ Name = 'KEY + CON: S moves the highlight down'; Steps = 'kb:s,wait:0.8'; State = @{ focus = '232C' } }
        @{ Name = 'KEY + CON: W moves it up'; Steps = 'kb:w,wait:0.8'; State = @{ focus = '232B' } }
        @{ Name = 'KEY + CON: the Down arrow moves it down, one step'; Steps = 'kb:down,wait:0.8'; State = @{ focus = '232C' } }
        @{ Name = 'KEY + CON: the Up arrow moves it up, one step'; Steps = 'kb:up,wait:0.8'; State = @{ focus = '232B' } }
        @{ Name = 'KEY + CON: Enter opens the highlighted screen'; Steps = 'kb:enter,wait:2.5'; State = @{ focus = '232F' } }
        @{ Name = 'KEY + CON: Backspace leaves it'; Steps = 'kb:backspace,wait:2'; State = @{ focus = '232B' } }
        @{ Name = 'KEY + CON: R leaves a screen too (B has two keys)'; Steps = 'kb:enter,wait:2.5; kb:r,wait:2'; State = @{ focus = '232B' }; LogRx = 'state: top=\S+ top_vtable=82048FE8 .* focus=232F' }
        @{ Name = 'KEY + CON: the pad works beside the keyboard'; Steps = 'pad:s,wait:0.8'; State = @{ focus = '232C' } }
        @{ Name = 'CONTROL OPTIONS with the keys: A on INPUT DEVICE goes to KEYBOARD'; Steps = 'kb:w,wait:0.8; kb:enter,wait:3; kbto:s,2430; kb:a,wait:1'; LogRx = '(?m)state: value 2430 KEYBOARD\s*$' }
        @{ Name = 'CONTROL OPTIONS with the keys: D goes on to KEY + CON, the Left arrow back to KEYBOARD'; Steps = 'kb:d,wait:1; kb:left,wait:1'; LogRx = '(?ms)state: value 2430 KEY \+ CON\s*$.*state: value 2430 KEYBOARD\s*$' }
        @{ Name = 'KEYBOARD, kept with Enter on OK'; Steps = 'kbto:w,232F; kb:enter,wait:2.5'; State = @{ focus = '232B' }; Toml = @{ mnk_mode = 'true'; ac4_keyboard_only = 'true' } }
        @{ Name = 'KEYBOARD: the pad is ignored'; Steps = 'pad:s,wait:0.5,s,wait:0.5,space,wait:1.5'; NoStateChange = $true; NoLogRx = 'state: pad ' }
        @{ Name = 'KEYBOARD: the keys work'; Steps = 'kb:s,wait:0.8,s,wait:0.8'; State = @{ focus = '2401' } }
        @{ Name = 'back to CONTROLLER with the keys, kept with OK'; Steps = 'kbto:w,232B; kb:enter,wait:3; kbto:s,2430; kb:a,wait:1; kbto:w,232F; kb:enter,wait:2.5'; LogRx = '(?m)state: value 2430 CONTROLLER\s*$'; State = @{ focus = '232B' }; Toml = @{ mnk_mode = 'false'; ac4_keyboard_only = 'false' } }
        @{ Name = 'CONTROLLER again: the keys do nothing'; Steps = 'kb:s,wait:0.4,down,wait:0.4,enter,wait:1.5'; NoStateChange = $true; NoLogRx = 'state: pad ' }
        @{ Name = 'CONTROLLER again: the pad works'; Steps = 'pad:s,wait:0.8'; State = @{ focus = '232C' } }
    )
}
@{
    Input = 'Keyboard'; Name = 'KEYBOARD: the menus'
    Enter = "$kbOn; pad:backspace,wait:3"
    Cases = @(
        @{ Name = 'mission menu: W goes up to ACSIS (BC2)'; Steps = 'kbto:w,BC2' }
        @{ Name = 'mission menu: Enter opens ACSIS'; Steps = 'kb:enter,wait:3.5'; Buttons = @('FA0') }
        @{ Name = 'ACSIS: S goes down to SCHEMATICS (FA6), W back up to ASSEMBLY (FA0)'; Steps = 'kbto:s,FA6; kbto:w,FA0' }
        @{ Name = 'ASSEMBLY: Enter opens it on BASE'; Steps = 'kb:enter,wait:4.5'; State = @{ garage_page = 0 } }
        @{ Name = 'ASSEMBLY: E (RB) turns to the next page'; Steps = 'kb:e,wait:1.5'; State = @{ garage_page = 1 } }
        @{ Name = 'ASSEMBLY: Q (LB) turns back'; Steps = 'kb:q,wait:1.5'; State = @{ garage_page = 0 } }
        @{ Name = 'ASSEMBLY: S moves down a row'; Steps = 'kb:s,wait:1'; State = @{ garage_focus = '3E9' } }
        @{ Name = 'ASSEMBLY: W moves up a row'; Steps = 'kb:w,wait:1'; State = @{ garage_focus = '3E8' } }
        @{ Name = 'ASSEMBLY: the Down arrow moves down, the Up arrow back'; Steps = 'kb:down,wait:1,up,wait:1'; LogRx = 'garage_focus=3E9'; State = @{ garage_focus = '3E8' } }
        @{ Name = 'ASSEMBLY: Backspace asks to apply (YES first)'; Steps = 'kb:backspace,wait:2'; State = @{ focus = '6' } }
        @{ Name = 'the question: D goes to NO'; Steps = 'kb:d,wait:0.8'; State = @{ focus = '7' } }
        @{ Name = 'the question: the Left arrow goes back to YES, the Right arrow to NO'; Steps = 'kb:left,wait:0.8,right,wait:0.8'; LogRx = ' focus=6\s'; State = @{ focus = '7' } }
        @{ Name = 'the question: Enter on NO leaves ASSEMBLY'; Steps = 'kb:enter,wait:3'; Buttons = @('FA0') }
        @{ Name = 'ACSIS: Backspace goes back to the mission menu'; Steps = 'kb:backspace,wait:3'; Buttons = @('BC2') }
        @{ Name = 'mission menu: Esc is START'; Steps = 'kb:esc,wait:2'; Log = (PadIs '0010') }
    )
}
# (with INPUT DEVICE on the keyboard and MOUSE LOOK on, the mouse is a stick in a mission; APPLY DECAL has the mouse for itself there too)
@{
    Input = 'Keyboard'; Name = 'KEYBOARD: APPLY DECAL with the mouse'
    Enter = "$kbOn; pad:backspace,wait:3; press 1119,424 3500; press 181,272 3500; press 200,240 2500; press 200,210 2500"
    Cases = @(
        @{ Name = 'a click on a layer, SELECT and a click on an image open APPLY DECAL'; Steps = 'go 200,380 2500; go 514,261 3000; go 227,208 3500'; LogRx = 'state: APPLY DECAL is up' }
        @{ Name = 'APPLY DECAL: moving the mouse turns the AC'; Steps = ('input:focus|' + ((@('rel 30 0|wait 16') * 50) -join '|') + '; wait 500'); LogRx = 'state: decal view turned to'; NoLogRx = 'state: decal view moved to'; Shot = 'dc_turned' }
        @{ Name = 'APPLY DECAL: moving the mouse with Shift moves the AC'; Steps = ('input:focus|keydown Left Shift|wait 80|' + ((@('rel 20 0|wait 16') * 25) -join '|') + '|wait 80|keyup Left Shift; wait 500'); LogRx = 'state: decal view moved to'; NoLogRx = 'state: decal view turned to'; Shot = 'dc_moved' }
        @{ Name = 'APPLY DECAL: a right click goes back to the layers'; Steps = 'right 640,360 3000'; LogRx = 'state: APPLY DECAL is over' }
    )
}
# KEYBOARD CONFIGURATION: every group with its rows and standard keys as the screen shows them (ac4\src\ac4_keys_menu.cpp logs the whole
# group whenever it draws it, "keyboard keys: group MOVE: Left Stick Up = W; ..."). Last: the key the test gives the row ('' = it has none).
$keyGroups = @(
    @{ N = 'MOVE'; R = @(
        ,@('Left Stick Up', 'W', 'g')
        ,@('Left Stick Down', 'S', 'h')
        ,@('Left Stick Left', 'A', 'j')
        ,@('Left Stick Right', 'D', 'k')
        ,@('L3: Lock On Target', 'F', 'l')) }
    @{ N = 'CAMERA'; R = @(
        ,@('Mouse Look', 'OFF', '')
        ,@('Right Stick Up', 'UP', 'z')
        ,@('Right Stick Down', 'DOWN', 'n')
        ,@('Right Stick Left', 'LEFT', 'm')
        ,@('Right Stick Right', 'RIGHT', 'b')
        ,@('R3: Reset View', 'V / MMB', 't')) }
    @{ N = 'BUTTONS'; R = @(
        ,@('A: Right Weapon', 'RMB / ENTER', 'y')
        ,@('B: Shoulder Weapon', 'R / BKSP', 'u')
        ,@('X: Left Weapon', 'LMB', 'i')
        ,@('Y: Over Boost', 'X', 'o')) }
    @{ N = 'TRIGGERS'; R = @(
        ,@('LT: Boost', 'SPACE', '1')
        ,@('RT: Quick Boost', 'C', '2')
        ,@('LB: Switch Left Wpn', 'Q', '3')
        ,@('RB: Switch Right Wpn', 'E', '4')) }
    @{ N = 'D-PAD'; R = @(
        ,@('D-Pad Up', 'UP', '5')
        ,@('D-Pad Down', 'DOWN', '6')
        ,@('D-Pad Left', 'LEFT', '7')
        ,@('D-Pad Right', 'RIGHT', '8')) }
    @{ N = 'START'; R = @(
        ,@('Start: Pause', 'ESC / P', '9')
        ,@('Back', 'TAB', '0')) }
    @{ N = 'MOUSE'; R = @(
        ,@('Vertical Speed', '1X', '')
        ,@('Dead Zone Fix', 'MEDIUM', '')) }
)
function GroupShows([string]$group, [string]$row, [string]$value) { "keyboard keys: group $([regex]::Escape($group)): ([^\n]*; )?$([regex]::Escape($row)) = $([regex]::Escape($value));" }
function StandardLine($g) { "keyboard keys: group $($g.N): $((@($g.R | ForEach-Object { "$($_[0]) = $($_[1])" })) -join '; ');" }
$toKeys = 'press 1118,605 3500; press 210,324 2500; press 955,245 3000'
@{
    # (INPUT DEVICE is CONTROLLER here, as it is at first: the keyboard works on this screen all the same)
    Input = 'Keyboard'; Name = 'KEYBOARD CONFIGURATION: the groups and their keys'
    Enter = $toKeys
    Cases = @(
        @{ Name = 'it opens on the first row'; Steps = 'wait 500'; State = @{ focus = '2441' } }
        @{ Name = 'Q on the first group goes round to the last (MOUSE)'; Steps = 'kb:q,wait:1'; Log = (StandardLine $keyGroups[6]) }
        @{ Name = 'E on the last group goes round to the first (MOVE)'; Steps = 'kb:e,wait:1'; Log = (StandardLine $keyGroups[0]) }
        foreach ($i in 1..6) { @{ Name = "E shows $($keyGroups[$i].N) with its standard keys"; Steps = 'kb:e,wait:1'; Log = (StandardLine $keyGroups[$i]) } }
        @{ Name = 'the pad''s RB and LB change the group too'; Steps = 'pad:e,wait:1,q,wait:1'; Log = @((StandardLine $keyGroups[0]), (StandardLine $keyGroups[6])) }
        @{ Name = 'MOVE: S goes down its five rows'; Steps = 'kb:e,wait:1; kb:s,wait:0.6,s,wait:0.6,s,wait:0.6,s,wait:0.8'; State = @{ focus = '2445' } }
        @{ Name = 'MOVE: S on the last row goes to OK'; Steps = 'kb:s,wait:0.8'; State = @{ focus = '232F' } }
        @{ Name = 'W on OK goes to the last row'; Steps = 'kb:w,wait:0.8'; State = @{ focus = '2445' } }
        @{ Name = 'BUTTONS has four rows: coming from the fifth row, the highlight is on one of them'; Steps = 'kb:e,wait:1,e,wait:1'; LogRx = '(?s)keyboard keys: group BUTTONS:.*state: top=\S+ [^\n]* focus=244[1-4]\s' }
        @{ Name = 'START has two rows: W on OK goes to the second'; Steps = 'kb:e,wait:1,e,wait:1,e,wait:1; kbto:s,232F; kb:w,wait:0.8'; State = @{ focus = '2442' } }
        @{ Name = 'Backspace leaves for CONTROL OPTIONS'; Steps = 'kb:backspace,wait:2'; State = @{ focus = '2432' } }
    )
}
@{
    Input = 'Keyboard'; Name = 'KEYBOARD CONFIGURATION: key change'
    Enter = $toKeys
    Cases = @(
        @{ Name = 'Enter on a row asks for a key'; Steps = 'kb:enter,wait:1'; LogRx = (GroupShows 'MOVE' 'Left Stick Up' 'PRESS A KEY') }
        @{ Name = 'Esc cancels it and stays on the screen'; Steps = 'kb:esc,wait:1.5'; Log = (StandardLine $keyGroups[0]); Buttons = @('232F', '2331', '2441'); State = @{ focus = '2441' } }
        @{ Name = 'START on the pad asks for a key, B on the pad cancels it, not the screen'; Steps = 'pad:enter,wait:1; pad:backspace,wait:1.5'; LogRx = (GroupShows 'MOVE' 'Left Stick Up' 'PRESS A KEY'); Log = (StandardLine $keyGroups[0]); State = @{ focus = '2441' } }
        @{ Name = 'Shift alone is no key: it goes on waiting'; Steps = 'kb:enter,wait:0.8,shift,wait:1'; LogRx = (GroupShows 'MOVE' 'Left Stick Up' 'PRESS A KEY'); NoLogRx = 'PRESS A KEY;(?s).*keyboard keys: group' }
        @{ Name = 'Shift and a key together are a key (SHIFT+UP)'; Steps = 'kb:shift+up,wait:1'; LogRx = (GroupShows 'MOVE' 'Left Stick Up' 'SHIFT+UP') }
        @{ Name = 'a key the menu itself uses is taken as the new key (E), and does not change the group'; Steps = 'kb:enter,wait:0.8,e,wait:1.2'; LogRx = (GroupShows 'MOVE' 'Left Stick Up' 'E'); NoLogRx = 'keyboard keys: group CAMERA' }
        @{ Name = 'Backspace is taken as the new key, and does not leave the screen'; Steps = 'kb:enter,wait:0.8,backspace,wait:1.5'; LogRx = (GroupShows 'MOVE' 'Left Stick Up' 'BKSP'); State = @{ focus = '2441' } }
        @{ Name = 'Enter is taken as the new key, and does not ask again'; Steps = 'kb:enter,wait:0.8,enter,wait:1.5'; LogRx = (GroupShows 'MOVE' 'Left Stick Up' 'ENTER'); NoLogRx = 'ENTER;(?s).*PRESS A KEY' }
        @{ Name = 'CAMERA: Enter turns MOUSE LOOK on, and the right stick''s keys are the mouse''s'; Steps = 'kb:e,wait:1,enter,wait:1'; Log = 'group CAMERA: Mouse Look = ON; Right Stick Up = MOUSE; Right Stick Down = MOUSE; Right Stick Left = MOUSE; Right Stick Right = MOUSE; R3: Reset View = V / MMB;' }
        @{ Name = 'CAMERA: with MOUSE LOOK on, Enter on Right Stick Up asks for no key'; Steps = 'kb:s,wait:0.8,enter,wait:1'; NoLog = 'PRESS A KEY'; State = @{ focus = '2442' } }
        @{ Name = 'CAMERA: D on MOUSE LOOK turns it off and the keys come back'; Steps = 'kb:w,wait:0.8,d,wait:1'; Log = (StandardLine $keyGroups[1]) }
        @{ Name = 'CAMERA: A turns it on, A again off'; Steps = 'kb:a,wait:1,a,wait:1'; Log = @('group CAMERA: Mouse Look = ON;', (StandardLine $keyGroups[1])) }
        @{ Name = 'MOUSE: D steps VERTICAL SPEED through all its values and round'; Steps = 'kb:q,wait:1,q,wait:1; ' + ((@('kb:d,wait:0.6') * 7) -join '; ')
           LogRx = '(?s)' + ((@('1.25X', '1.5X', '2X', '3X', '0.5X', '0.75X', '1X') | ForEach-Object { "Vertical Speed = $([regex]::Escape($_));" }) -join '.*') }
        @{ Name = 'MOUSE: A steps it back, Enter on'; Steps = 'kb:a,wait:0.8; kb:enter,wait:0.8'; LogRx = '(?s)Vertical Speed = 0\.75X;.*Vertical Speed = 1X;' }
        @{ Name = 'MOUSE: D steps DEAD ZONE FIX through all its values and round'; Steps = 'kb:s,wait:0.8; ' + ((@('kb:d,wait:0.6') * 4) -join '; '); LogRx = '(?s)Dead Zone Fix = HIGH;.*Dead Zone Fix = OFF;.*Dead Zone Fix = LOW;.*Dead Zone Fix = MEDIUM;' }
        @{ Name = 'MOUSE: A steps it back, Enter on'; Steps = 'kb:a,wait:0.8; kb:enter,wait:0.8'; LogRx = '(?s)Dead Zone Fix = LOW;.*Dead Zone Fix = MEDIUM;' }
    )
}
@{
    # every key row of every group gets a key of its own, then DEFAULT puts all of them back
    Input = 'Keyboard'; Name = 'KEYBOARD CONFIGURATION: every key changed, and DEFAULT'
    Enter = $toKeys
    Cases = @(
        foreach ($gi in 0..5) {
            $kg = $keyGroups[$gi]; $first = $true
            for ($n = 0; $n -lt $kg.R.Count; $n++) {
                $row = $kg.R[$n]; if (-not $row[2]) { continue }
                $id = '{0:X}' -f (0x2441 + $n); $new = $row[2].ToUpper()
                # (to the next group from the first row: every group has that one)
                $go = if ($first -and $gi -gt 0) { 'kbto:w,2441; kb:e,wait:1; ' } else { '' }; $first = $false
                @{ Name = "$($kg.N): $($row[0]) = $new"; Steps = "${go}kbto:s,$id; kb:enter,wait:0.8,$($row[2]),wait:1"
                   LogRx = @((GroupShows $kg.N $row[0] 'PRESS A KEY'), (GroupShows $kg.N $row[0] $new)); State = @{ focus = $id } }
            }
        }
        @{ Name = 'DEFAULT puts the standard keys back (START shown)'; Steps = 'kbto:s,232F; kb:d,wait:0.8; kb:enter,wait:1.2'; Log = (StandardLine $keyGroups[5]); State = @{ focus = '2331' } }
        foreach ($i in 6, 0, 1, 2, 3, 4) { @{ Name = "and every key of $($keyGroups[$i].N)"; Steps = 'kb:e,wait:1'; Log = (StandardLine $keyGroups[$i]) } }
    )
}
@{
    Input = 'Keyboard'; Name = 'KEYBOARD CONFIGURATION: keys kept'
    Enter = "$kbOn; kb:enter,wait:3; $kbKeys"
    Cases = @(
        @{ Name = 'LB changed to Z and kept with OK (written to the settings)'; Steps = 'kb:e,wait:1,e,wait:1,e,wait:1; kbto:s,2443; kb:enter,wait:0.8,z,wait:1; kbto:s,232F; kb:enter,wait:2.5'; LogRx = (GroupShows 'TRIGGERS' 'LB: Switch Left Wpn' 'Z'); State = @{ focus = '2432' }; Toml = @{ keybind_left_shoulder = '"Z"'; keybind_right_shoulder = '"E"'; keybind_lstick_up = '"W"' } }
        @{ Name = 'Z is LB now'; Steps = 'kb:z,wait:1'; Log = (PadIs '0100') }
        @{ Name = 'Q is nothing now'; Steps = 'kb:q,wait:1'; NoLogRx = 'state: pad ' }
        @{ Name = 'a key changed and left with B is not kept (Back = Y)'; Steps = 'kb:enter,wait:2.5; ' + ((@('kb:e,wait:0.8') * 5) -join '; ') + '; kbto:s,2442; kb:enter,wait:0.8,y,wait:1; kb:backspace,wait:2'; LogRx = (GroupShows 'START' 'Back' 'Y'); State = @{ focus = '2432' }; Toml = @{ keybind_back = '"Tab"' } }
        @{ Name = 'so Y is nothing, and Tab is still BACK'; Steps = 'kb:y,wait:1; kb:tab,wait:1'; LogRx = (PadIs '0020'); NoLogRx = 'state: pad buttons=(?!0020|0000)' }
        @{ Name = 'MOUSE LOOK on, kept with OK: the right stick has no keys'; Steps = 'kb:enter,wait:2.5,e,wait:1,enter,wait:1; kbto:s,232F; kb:enter,wait:2.5'; Toml = @{ ac4_mouse_look = 'true'; mnk_mouse = 'true'; keybind_rstick_up = '""'; keybind_rstick_down = '""'; keybind_rstick_left = '""'; keybind_rstick_right = '""' } }
        @{ Name = 'the game is closed and started again (a planned restart)'; Steps = 'restart'; Buttons = @('BC2') }
        @{ Name = 'after the restart Z is still LB, MOUSE LOOK still on (shown on the screen)'; Steps = "press 1118,605 3500; press 210,324 2500; $kbKeys; kb:e,wait:1,e,wait:1,e,wait:1"; LogRx = @((GroupShows 'TRIGGERS' 'LB: Switch Left Wpn' 'Z'), 'group CAMERA: Mouse Look = ON;') }
        @{ Name = 'DEFAULT and OK: the standard keys are kept again'; Steps = 'kbto:s,232F; kb:d,wait:0.8; kb:enter,wait:1.2; kb:a,wait:0.8; kb:enter,wait:2.5'; State = @{ focus = '2432' }; Toml = @{ keybind_left_shoulder = '"Q"'; ac4_mouse_look = 'false'; keybind_rstick_up = '"Up"' } }
        @{ Name = 'Q is LB again'; Steps = 'kb:q,wait:1'; Log = (PadIs '0100') }
    )
}
# The PC keyboard on the ONLINE forms (no match is made or searched: the forms are only filled in and cancelled)
$empty = (@('kb:backspace') * 26) -join '; '
@{
    Input = 'Keyboard'; Name = 'KEYBOARD: typing on the ONLINE forms'
    Enter = "$kbOn; press 210,540 1500; press 545,382 6000; pad:enter,wait:3; wait 1500; press 642,585 3000; press 731,382 3000; press 210,163 3000; press 210,222 3500; press 210,336 3500"
    Cases = @(
        @{ Name = 'host form: it opens on HOST; the Up arrow goes up one row, to PORT'; Steps = 'kb:up,wait:1'; LogRx = 'overlay: host form, row 1 '; NoLogRx = 'overlay: host form, row 0 ' }
        @{ Name = 'host form: S goes down one row, W up one'; Steps = 'kb:s,wait:0.8,w,wait:0.8'; LogRx = '(?s)overlay: host form, row 2 .*overlay: host form, row 1 '; NoLogRx = 'overlay: host form, row 0 ' }
        @{ Name = 'host form: the pad still moves in it (up, to SERVER)'; Steps = 'pad:w,wait:1'; LogRx = 'overlay: host form, row 0 ' }
        @{ Name = 'host form: Enter on SERVER opens the on-screen keyboard'; Steps = 'kb:enter,wait:1.5'; LogRx = 'overlay: host form, editing SERVER on the keyboard' }
        # (the form starts with the server for everybody, as a new player's: three letters typed after it, then everything taken away one at a time)
        @{ Name = 'Backspace empties the entry, a character at a time'; Steps = "kb:type:abc,wait:0.6; $empty"; LogRx = "(?s)editing SERVER on the keyboard, key \S+, text 'acmp\.duckdns\.orgabc'.*text 'acmp\.duckdns\.orgab'.*text 'acmp\.duckdns\.org'.*text 'acmp\.duckdns\.or'.*text 'a'.*text ''" }
        @{ Name = 'letters, digits, dot and dash are typed as they are'; Steps = 'kb:type:test-1.example,wait:1'; LogRx = "editing SERVER on the keyboard, key \S+, text 'test-1\.example'" }
        @{ Name = 'the keys that are pad buttons are only typed (R, X, Q, E, W, A, S, D)'; Steps = 'kb:type:rxqewasd,wait:1'; LogRx = "editing SERVER on the keyboard, key \S+, text 'test-1\.examplerxqewasd'"; NoLogRx = 'overlay: (host form, row|closed)' }
        @{ Name = 'a capital with Shift'; Steps = 'kb:type:Ab,wait:1'; LogRx = "text 'test-1\.examplerxqewasdAb'" }
        @{ Name = 'Esc closes the keyboard and leaves the entry as it was'; Steps = 'kb:esc,wait:1.5'; LogRx = 'overlay: host form, row 0 col 0, server '; NoLogRx = "overlay: host form, row 0 col 0, server '[^']*example" }
        @{ Name = 'Enter keeps what is typed'; Steps = "kb:enter,wait:1.5; $empty; kb:type:abc.example,wait:0.6; kb:enter,wait:1.5"; LogRx = "overlay: host form, row 0 col 0, server 'abc\.example'" }
        @{ Name = 'the keyboard and the pad type in the same entry'; Steps = 'kb:enter,wait:1.5; kb:type:q,wait:0.6; padkey:a; pad:space,wait:0.8'; LogRx = "editing SERVER on the keyboard, key a, text 'abc\.exampleqa'" }
        @{ Name = 'the pad''s B closes the on-screen keyboard and drops that'; Steps = 'pad:backspace,wait:1.5'; LogRx = "overlay: host form, row 0 col 0, server 'abc\.example'" }
        @{ Name = 'the Down arrow goes down one row, to PORT'; Steps = 'kb:down,wait:1'; LogRx = 'overlay: host form, row 1 '; NoLogRx = 'overlay: host form, row 2 ' }
        @{ Name = 'PORT: Enter opens the numpad; only digits are taken'; Steps = 'kb:enter,wait:1.5; ' + ((@('kb:backspace') * 5) -join '; ') + '; kb:type:5x0.04,wait:1'; LogRx = "editing PORT on the numpad, key \S+, text '5004'" }
        @{ Name = 'PORT: Enter keeps it'; Steps = 'kb:enter,wait:1.5'; LogRx = "overlay: host form, row 1 col 0, server 'abc\.example', port 5004" }
        @{ Name = 'Down and the Right arrow go to CANCEL, Enter closes the form'; Steps = 'kb:down,wait:0.8,right,wait:0.8,enter,wait:2'; LogRx = @('overlay: host form, row 2 col 1', 'overlay: closed \(cancelled\)'); Buttons = @('1B76', '1B77', '1B7A') }
        @{ Name = 'the host form again: Esc closes it, and does not host'; Steps = 'press 210,336 3500; kb:esc,wait:2'; LogRx = @('overlay: host form, row', 'overlay: closed \(cancelled\)'); NoLogRx = 'overlay: closed \(accepted\)'; Buttons = @('1B76', '1B77', '1B7A') }
        @{ Name = 'the connect form (CUSTOM MATCH): Backspace closes it'; Steps = 'press 210,259 3500; kb:backspace,wait:2'; LogRx = @('overlay: connect form, row', 'overlay: closed \(cancelled\)'); Buttons = @('1B76', '1B77', '1B7A') }
        @{ Name = 'the connect form (CUSTOM MATCH): Esc closes it'; Steps = 'press 210,259 3500; kb:esc,wait:2'; LogRx = @('overlay: connect form, row', 'overlay: closed \(cancelled\)'); Buttons = @('1B76', '1B77', '1B7A') }
        @{ Name = 'the connect form opened six times: the Enter that opens it never presses CONNECT too'; Steps = ((@('kb:enter,wait:1.8,esc,wait:1.2') * 6) -join '; '); LogRx = '(?s)' + ((@('overlay: connect form, row') * 6) -join '.*'); NoLogRx = "(error '[^']|overlay: closed \(accepted\))"; Buttons = @('1B76', '1B77', '1B7A') }
        @{ Name = 'out of the menus as fast as the keys go (Backspace, twelve times), and the game still runs'; Steps = ((@('kb:backspace') * 12) -join '; ') + '; wait 3000; kb:s,wait:1'; LogRx = 'test input: key S' }
    )
}
# Every key of the standard layout in a mission, with INPUT DEVICE on KEY + CON: what each gives the game ("state: pad ...").
$missionKeys = @(
    ,@('W', 'w', '0000', 'lt=0 rt=0 l=0,1 r=0,0', 'left stick up')
    ,@('S', 's', '0000', 'lt=0 rt=0 l=0,-1 r=0,0', 'left stick down')
    ,@('A', 'a', '0000', 'lt=0 rt=0 l=-1,0 r=0,0', 'left stick left')
    ,@('D', 'd', '0000', 'lt=0 rt=0 l=1,0 r=0,0', 'left stick right')
    ,@('F', 'f', '0040', '', 'L3, lock on')
    ,@('V', 'v', '0080', '', 'R3, reset view')
    ,@('the middle button', 'mmb', '0080', '', 'R3, reset view')
    ,@('the Up arrow', 'up', '0001', 'lt=0 rt=0 l=0,0 r=0,1', 'D-pad and right stick up')
    ,@('the Down arrow', 'down', '0002', 'lt=0 rt=0 l=0,0 r=0,-1', 'D-pad and right stick down')
    ,@('the Left arrow', 'left', '0004', 'lt=0 rt=0 l=0,0 r=-1,0', 'D-pad and right stick left')
    ,@('the Right arrow', 'right', '0008', 'lt=0 rt=0 l=0,0 r=1,0', 'D-pad and right stick right')
    ,@('Enter', 'enter', '1000', '', 'A, right weapon')
    ,@('the right button', 'rmb', '1000', '', 'A, right weapon')
    ,@('R', 'r', '2000', '', 'B, shoulder weapon')
    ,@('Backspace', 'backspace', '2000', '', 'B, shoulder weapon')
    ,@('the left button', 'lmb', '4000', '', 'X, left weapon')
    ,@('X', 'x', '8000', '', 'Y, Over Boost')
    ,@('Space', 'space', '0000', 'lt=1 rt=0 l=0,0 r=0,0', 'LT, boost')
    ,@('C', 'c', '0000', 'lt=0 rt=1 l=0,0 r=0,0', 'RT, Quick Boost')
    ,@('Q', 'q', '0100', '', 'LB, left weapon switch')
    ,@('E', 'e', '0200', '', 'RB, right weapon switch')
    ,@('Tab', 'tab', '0020', '', 'BACK')
)
@{
    Input = 'Keyboard'; Name = 'KEYBOARD: every standard key in a mission'
    Enter = "$kbOn; pad:backspace,wait:3; pad:a,wait:1.5; pad:space,wait:2.5; pad:a,wait:1; pad:space,wait:2; waitlog:picture: gameplay,90; wait 5000"
    Cases = @(
        # (START asks "Terminate mission?", CANCEL first. The pauses come first: the mission goes on while the keys are tried, and can end)
        @{ Name = 'Esc pauses the mission (CANCEL first)'; Steps = 'kb:esc,wait:2'; Log = (PadIs '0010'); State = @{ focus = '2' } }
        @{ Name = 'Enter on CANCEL goes on with the mission'; Steps = 'kb:enter,wait:6'; TopOpen = $false; NoLog = 'picture: menus' }
        @{ Name = 'P pauses it too'; Steps = 'kb:p,wait:2'; Log = (PadIs '0010'); State = @{ focus = '2' } }
        @{ Name = 'Backspace goes on with it too'; Steps = 'kb:backspace,wait:2'; TopOpen = $false; NoLog = 'picture: menus' }
        foreach ($mk in $missionKeys) {
            $want = if ($mk[3]) { PadIs $mk[2] $mk[3] } else { PadIs $mk[2] }
            @{ Name = "$($mk[0]) is $($mk[4])"; Steps = "kb:$($mk[1]),wait:0.6"; Log = @($want, (PadIs '0000')) }
        }
        @{ Name = 'W and Space together: forward with boost'; Steps = 'kb:w+space,wait:1'; Log = 'state: pad buttons=0000 lt=1 rt=0 l=0,1 r=0,0' }
    )
}
# A mission: the mission list (left of ACSIS on the mission menu) asks "Accept this mission?" with CANCEL first; OK starts it, and the
# game shows the mission ("picture: gameplay"). START then opens its pause menu. (Last: the game is left in the mission.)
@{
    # (the mission list is given the input until the state line says it has it, wherever the group before left it: Left and Right both switch
    # between the list and the buttons. With the shared queue any group can come before this one, 2026-12-20)
    Name = 'player paths: a mission started'
    Cases = @(
        @{ Short = $true; Name = 'the mission list asks to accept the mission (CANCEL first)'; Steps = 'wait 1500; padstate:a,\bpane=list\b; wait 1000; pad:space,wait:2.5'; State = @{ focus = '2' } }
        @{ Short = $true; Name = 'OK starts the mission'; Steps = 'pad:a,wait:1; pad:space,wait:2; waitlog:picture: gameplay,90'; Log = 'picture: gameplay'; NoLog = 'bad protection bits' }
        @{ Short = $true; Name = 'START opens the pause menu'; Steps = 'wait 4000; pad:enter,wait:3'; LogRx = 'state: top=(?!0{8})[0-9A-F]+ '; Shot = 'mission_pause' }
    )
}
