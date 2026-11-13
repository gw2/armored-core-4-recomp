# A map of the game's menus, measured with tools\menu_crawl.ps1, so the test scripts can
# navigate by counting button presses without looking at the screen.
#
# Keys are pad buttons (see nav.ps1): w/s = Up/Down, a/d = Left/Right, space = A,
# backspace = B. Every screen starts with a known button focused, a press moves focus one
# step, and backing out of a screen puts focus back on the button that opened it.
#
# MISSION MENU (hub)   focus starts on FIRST STRIKE (the mission list)
#     d    -> SCHEMATICS     then s -> ACSIS, s -> SYSTEM          (A opens)
#
# SYSTEM SCREEN        focus starts on the first button; Down/Up wrap
#     0 SAVE GAME    1 LOAD GAME    2 DELETE GAME    3 CONTROL OPTIONS    4 GAME OPTIONS
#     5 VIDEO OPTIONS    6 REGULATIONS    7 QUIT TO TITLE    8 QUIT TO DESKTOP
#     (SAVE, LOAD and DELETE act on save data; the last two leave the screen - the map never
#      opens those)
#
# CONTROL OPTIONS      focus starts on OK; Down from OK wraps to the first row
#     rows, top to bottom: KEY TYPE, KEY CONFIGURATION (Right -> KEYBOARD KEYS), VIBRATION,
#     AUTO-SIGHTING, AUTO-BOOST, WEAPON AUTO-SWITCH, INPUT DEVICE, MOUSE SPEED, then OK, DEFAULT
#     (Right from OK -> DEFAULT)
# GAME OPTIONS         focus starts on OK; rows: BRIGHTNESS, MUSIC, SOUND EFFECTS, VOICE
# VIDEO OPTIONS        focus starts on DISPLAY MODE; 11 rows (DISPLAY MODE, RESOLUTION, ASPECT RATIO,
#                      FIELD OF VIEW, RENDER SCALE, ANTI-ALIASING, TEXTURE FILTERING, VSYNC,
#                      FRAME RATE, VARIABLE REFRESH, PERFORMANCE OVERLAY), then OK, DEFAULT
# REGULATIONS          focus starts on the REGULATIONS row, then OK, DEFAULT
# KEYBOARD CONFIG      (opened from CONTROL OPTIONS) focus starts on the first key row; the
#                      bumpers (pad:leftshoulder / pad:rightshoulder) change the group; then OK, DEFAULT

$script:SystemItems = [ordered]@{
    'save' = 0; 'load' = 1; 'delete' = 2; 'control' = 3; 'game' = 4
    'video' = 5; 'regs' = 6; 'title' = 7; 'desktop' = 8
}
$script:SystemIndex = 0      # which System button has focus (kept up to date by Go)

# Press a string of keys: "s*3" is s three times; items are separated by commas.
function Send([string]$Seq) {
    $keys = foreach ($t in $Seq.Split(',')) {
        $t = $t.Trim()
        if ($t -match '^(.+)\*(\d+)$') { $k = $Matches[1]; 1..[int]$Matches[2] | ForEach-Object { $k } } else { $t }
    }
    Nav-Keys ($keys -join ',') | Out-Null
}

function Go-System {
    # Mission menu -> SYSTEM screen. The mission menu ignores input for 4.2 s after loading (measured: menu_test -MeasureReady).
    Send 'wait:4.4,d,s,s,space,wait:2.2'
    $script:SystemIndex = 0
}

function Go-SystemItem([string]$Name) {
    $to = $script:SystemItems[$Name]
    $n = $script:SystemItems.Count
    $down = ($to - $script:SystemIndex + $n) % $n
    if ($down -le $n / 2) { if ($down) { Send "s*$down" } } else { Send "w*$($n - $down)" }
    $script:SystemIndex = $to
    Send 'wait:0.3,space,wait:1.8'
}

function Go([string]$Name) {
    switch -Regex ($Name) {
        '^system$'        { Go-System }
        '^sys-(\w+)$'     { Go-SystemItem $Matches[1] }
        '^control$'       { Go-SystemItem 'control' }
        '^game$'          { Go-SystemItem 'game' }
        '^video$'         { Go-SystemItem 'video' }
        '^regs$'          { Go-SystemItem 'regs' }
        '^keyboard-keys$' {
            Go-SystemItem 'control'
            Send 's*2,d,wait:0.3,space,wait:1.8'      # OK -> (wrap) KEY TYPE -> KEY CONFIGURATION -> KEYBOARD KEYS
        }
        '^back$'          { Send 'backspace,wait:1.5' }
        default           { "unknown destination '$Name'" }
    }
}
