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
)
