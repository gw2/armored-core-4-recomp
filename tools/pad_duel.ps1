# Flies one test copy's AC in a match until the match is over, as a player does with the picture: it turns to the nearest enemy, boosts in and fires,
# through the copy's own test controller (tools\pads.ps1, its .hold file). Started by Nav-Duel (tools\nav.ps1). What the picture would show comes from
# the copy's log (ac4_log_state, ac4\src\ac4_online.cpp): "state: sight <metres> <degrees> <slot>", five times a second, the nearest enemy's distance (never
# a partner's), how far to the right (or left, negative) of straight ahead they are, and which pilot of the AP line it is, then the same of each partner; and
# "state: match AP <own> <others>".
# (For Answer's pilot, tools\pad_duel.ps1 there, with this game's controls. Until 2026-12-26 the pilots of a test match walked straight ahead for 43 s
# and then fired ahead without turning: most shots went past.)
#
#   pad_duel.ps1 -Pad 1 -Log <this copy's log> -PadsDir <dir> [-Strong] [-Quiet] [-Wait 80000 -WaitLog <the other copy's log>] [-Behind <bytes>] [-Seconds 330]
#     -Strong  fires both weapons all along. Without it: only until every pilot has lost AP. (Two who fire all along destroy each other at once, a draw.)
#     -Quiet   never fires     -Wait  fires only once so much damage was shot at others' ACs, by the log -WaitLog (another copy's, from now on)
#     -Near, -Far   metres: it goes on until nearer than Near, and again when farther than Far; it fires from Far on
#     -Behind  how long the log was, in bytes, before this match (another one in the same log)
# Buttons, as the test save has them: RB machine gun, LB heavy weapon, A and X bring out the other weapons (once the ammunition is gone), LT boost, RT quick boost.
# What it does goes to <dir>\duel<Pad>.log.
param([int]$Pad, [string]$Log, [string]$PadsDir, [switch]$Strong, [switch]$Quiet, [double]$Wait = 0, [string]$WaitLog = '', [int]$Near = 80, [int]$Far = 160, [long]$Behind = 0, [int]$Seconds = 330, [switch]$Library)
# How the right stick is held for an angle: the turn, 0 when the enemy is about straight ahead.
function Duel-Turn([double]$deg) {
    $a = [math]::Abs($deg)
    if ($a -le 1.5) { return 0 }
    return [int]([math]::Sign($deg) * [math]::Min(32767, 14000 + 500 * $a))
}
# The left stick, forward or back: on towards the enemy, back in time (an AC glides on), nothing while it still turns.
function Duel-Go([double]$deg, [double]$dist, [double]$rate, [bool]$closing, [int]$near) {
    if ([math]::Abs($deg) -gt 35) { return 0 }
    if ($rate -gt 40 -and $dist - $rate -lt $near) { return -32767 }
    if ($closing) { return 32767 }
    if ($dist -lt $near / 2) { return -32767 }
    return 0
}
# Whether the enemy is near enough to the middle, and near enough, to hit an AC.
function Duel-Aimed([double]$deg, [double]$dist, [int]$far) { return ($dist -le $far -and [math]::Abs($deg) -le [math]::Min(12, [math]::Max(4, 600 / [math]::Max(1, $dist)))) }
# Whether a partner is where the shots go ($partners: metres and degrees of each): -1 or 1, the side to step to for a free line, else 0. (Shots hit partners
# too: two of a team who stood in each other's line destroyed each other, 2026-12-26.)
function Duel-Clear($partners, [double]$dist) {
    foreach ($p in @($partners)) { if ($p -and $p[0] -lt $dist + 60 -and [math]::Abs($p[1]) -le [math]::Min(60, 6 + 1200 / [math]::Max(1, $p[0]))) { if ($p[1] -ge 0) { return -1 } else { return 1 } } }
    return 0
}
# An AC that has fired its heavy shoulder weapon stands braced: it neither moves nor turns until the left stick has been held for about a second with
# the boost let go (read from the ACs' own messages in 22 such moments, 2026-12-26: two pilots who held no stick, or the stick only together with the
# boost, stood so for 170 s, until the match time was over). So a pilot who wants to turn or go somewhere (one who stands and
# hits needs neither) and has not moved for a second walks to one side for a moment, as a player
# does. $still: seconds since the own place last changed ("state: own place"; without it, since the enemy's distance or direction did).
# (It still slides for 2 to 3 s, slower and slower: less than 2 m in that second counts as standing.)
function Duel-Moved([string]$from, [string]$to) {
    $a = @($from -split ' '); $b = @($to -split ' '); if ($a.Count -ne 3 -or $b.Count -ne 3) { return ($from -ne $to) }
    return ([math]::Sqrt([math]::Pow([double]$a[0] - [double]$b[0], 2) + [math]::Pow([double]$a[1] - [double]$b[1], 2) + [math]::Pow([double]$a[2] - [double]$b[2], 2)) -ge 2)
}
# How far apart two places of the log are ("x y z"), over the ground. Without them: 0.
function Duel-Apart([string]$from, [string]$to) {
    $a = @($from -split ' '); $b = @($to -split ' '); if ($a.Count -ne 3 -or $b.Count -ne 3) { return 0.0 }
    return [math]::Sqrt([math]::Pow([double]$a[0] - [double]$b[0], 2) + [math]::Pow([double]$a[2] - [double]$b[2], 2))
}
function Duel-Braced([double]$still, [bool]$moved) { return ($moved -and $still -gt 1) }
if ($Library) { return }
$file = Join-Path $PadsDir "$Pad.hold"; $said = Join-Path $PadsDir "duel$Pad.log"
function Say([string]$t) { Add-Content $said "$(Get-Date -Format HH:mm:ss.fff) $t" -ErrorAction SilentlyContinue }
$script:held = ''
function Hold([int]$lx, [int]$ly, [int]$rx, [int]$lt, [int]$rt, [string]$fire = '') {
    $s = "$lx $ly $rx 0 $lt $rt$(if ($fire) { " $fire" })"
    if ($s -ne $script:held) { try { Set-Content $file $s -ErrorAction Stop; $script:held = $s } catch {} }   # (the pads' own program reads it now and then: the next look writes it)
}
$waited = 0.0; $waitPos = if ($Wait) { (Get-Item -LiteralPath $WaitLog).Length } else { 0L }
$pos = $Behind; $dist = -1.0; $deg = 0.0; $rate = 0.0; $at = 0.0; $slot = -1; $seen = $null; $over = $false; $ap = @(); $full = $null; $hurt = @{}; $partners = @(); $blocked = $false; $here = ''; $view = ''; $viewAt = $null; $walk = $null; $round = 0.0; $again = $false; $missed = 0; $roundFrom = ''; $walkSide = 1; $hitAll = 0
$begun = $null; $inRange = $null; $closing = $true; $aside = $null; $side = 1; $mark = $null; $markDist = 0.0; $moved = $false
$hitSlot = -1; $hitAt = $null; $shotAt = $null; $swapAt = [datetime]::MinValue; $quickAt = [datetime]::MinValue
Say "watching $Log from $Behind$(if ($Strong) { ', the strong one' })$(if ($Quiet) { ', never fires' })$(if ($Wait) { ", fires after $Wait damage in $WaitLog" })"
# It ends too when the pads it was started for are gone (their slots.txt is another one or none): it would press through the menus of the next copies.
$pads = Join-Path $PadsDir 'slots.txt'; $padsAt = (Get-Item $pads -ErrorAction SilentlyContinue).LastWriteTimeUtc
for ($end = (Get-Date).AddSeconds($Seconds); (Get-Date) -lt $end -and -not $over; Start-Sleep -Milliseconds 80) {
    if ((Get-Item $pads -ErrorAction SilentlyContinue).LastWriteTimeUtc -ne $padsAt) { exit }
    # the new whole lines of the log
    $now = Get-Date
    try {
        $s = [IO.File]::Open($Log, 'Open', 'Read', 'ReadWrite,Delete')
        try {
            if ($s.Length -lt $pos) { $pos = 0 }
            [void]$s.Seek($pos, 'Begin'); $buf = New-Object byte[] ($s.Length - $pos); $n = 0
            while ($n -lt $buf.Length -and ($k = $s.Read($buf, $n, $buf.Length - $n)) -gt 0) { $n += $k }
        } finally { $s.Close() }
        $whole = if ($n) { [Array]::LastIndexOf($buf, [byte]10, $n - 1) + 1 } else { 0 }
        foreach ($l in ([Text.Encoding]::UTF8.GetString($buf, 0, $whole) -split "`n")) {
            if ($l -match '^\S+ (\d+):(\d+):([\d.]+)\].*state: sight (\d+) (-?\d+) (\d+)((?: partner \d+ -?\d+)*)') {
                $t = 3600 * [int]$Matches[1] + 60 * [int]$Matches[2] + [double]$Matches[3]; $d = [double]$Matches[4]; $deg = [double]$Matches[5]; $seen = $now; $who = [int]$Matches[6]
                $partners = @([regex]::Matches($Matches[7], 'partner (\d+) (-?\d+)') | ForEach-Object { , @([double]$_.Groups[1].Value, [double]$_.Groups[2].Value) })
                if ($who -ne $slot) { $slot = $who; $dist = -1.0; $rate = 0.0; Say "enemy: pilot $slot, $d m, $deg degrees" }
                if ($dist -ge 0 -and $t -gt $at) { $rate = 0.5 * $rate + 0.5 * ($dist - $d) / ($t - $at) }   # (how fast they come nearer, m/s)
                $dist = $d; $at = $t
            }
            elseif ($l -match 'state: match AP((?: -?\d+)+)') {
                $ap = @($Matches[1].Trim() -split ' ' | ForEach-Object { [int]$_ }); if (-not $full) { $full = $ap }; Say "AP $($ap -join ' / ')"
                for ($i = 0; $i -lt $ap.Count; $i++) { if ($ap[$i] -lt $full[$i]) { $hurt[$i] = $true } }
            }
            elseif ($l -match 'state: own place (-?[\d.]+ -?[\d.]+ -?[\d.]+)') { $here = $Matches[1] }
            elseif ($l.Contains('state: shot ')) { $shotAt = $now }
            elseif ($l.Contains('match over')) { $over = $true }
        }
        $pos += $whole
    } catch {}
    if ($over) { break }
    if ($waited -lt $Wait) {
        try {
            $s = [IO.File]::Open($WaitLog, 'Open', 'Read', 'ReadWrite,Delete')
            try { [void]$s.Seek($waitPos, 'Begin'); $t = New-Object byte[] ($s.Length - $waitPos); $n = $s.Read($t, 0, $t.Length) } finally { $s.Close() }
            $whole = if ($n) { [Array]::LastIndexOf($t, [byte]10, $n - 1) + 1 } else { 0 }; $waitPos += $whole
            foreach ($h in [regex]::Matches([Text.Encoding]::UTF8.GetString($t, 0, $whole), 'state: hit the pilot at \d+ for (\d+)')) { $waited += [double]$h.Groups[1].Value }
        } catch {}
        if ($waited -ge $Wait) { Say "$waited damage was shot: fires from now on" }
    }
    if (-not $seen -or ($now - $seen).TotalSeconds -gt 1.5) { Hold 0 0 0 0 0; continue }   # (no battle now, or this pilot is down)
    if (-not $begun) { $begun = $now; $mark = $now; $markDist = $dist; Say "the battle has begun: $dist m, $deg degrees" }
    $turn = Duel-Turn $deg
    # braced: walk, without boost, until it can move again (and without fire: another heavy shot would brace it again)
    $v = if ($here) { $here } else { "$dist $deg" }; $step = if ($dist -le $Far + 60) { Duel-Clear $partners $dist } else { 0 }
    if ((Duel-Moved $view $v) -or -not ($aside -or $step -or -not (Duel-Aimed $deg $dist $Far))) { $view = $v; $viewAt = $now }
    if ($walk -and $now -ge $walk) {
        $walk = $null; $viewAt = $now; $mark = $now; $markDist = $dist; $hitAt = $now
        if ($round) { $aside = $now.AddSeconds($round); $round = 0.0; $again = $true } else { $walkSide = -$walkSide }   # (it was on its way round something: on with that, to the same side, once)
    }
    if (-not $walk -and (Duel-Braced ($now - $viewAt).TotalSeconds $moved)) { $walk = $now.AddSeconds(1.5); $round = if ($aside -and -not $again) { [math]::Max(1, ($aside - $now).TotalSeconds + 1) } else { 0.0 }; $again = $false; $aside = $null; Say "has not moved for 1 s at $dist m, $deg degrees: walk out of it" }
    # something is in the way: up and to one side for a moment, the next time further to that side (the other one undid it: 60 s behind one structure,
    # 2026-12-27), or to the other one when it got nowhere
    if ($aside -and -not $walk) { if ($now -lt $aside) { Hold (32767 * $side) $(if ($missed) { 0 } else { 20000 }) $turn 255 0; continue }; $aside = $null; $again = $false; if ((Duel-Apart $roundFrom $here) -lt 15) { $side = -$side }; $mark = $now; $markDist = $dist; $hitAt = $now }
    $closing = if ($closing) { $dist -gt $Near } else { $dist -gt $Near + 30 }   # (it fires from -Far on, but stays near: from further off most of it goes into the ground)
    $go = Duel-Go $deg $dist $rate $closing $Near
    if (-not $moved) { if ([math]::Abs($dist - $markDist) -gt 5) { $moved = $true } else { $mark = $now } }   # (until BATTLE START nobody can move)
    if ($go -gt 0) {
        if ([math]::Abs($dist - $markDist) -gt 25) { $mark = $now; $markDist = $dist }
        elseif (($now - $mark).TotalSeconds -gt 3) { Say "no nearer for 3 s at $dist m: round it"; $roundFrom = $here; $aside = $now.AddSeconds(2); continue }
    } else { $mark = $now; $markDist = $dist }
    $shoot = Duel-Aimed $deg $dist $Far
    if ($shoot -and -not $inRange) { $inRange = $now; Say "in range $([int]($now - $begun).TotalSeconds) s after the start: $dist m, $deg degrees" }
    if ([bool]$step -ne $blocked) { $blocked = [bool]$step; Say $(if ($blocked) { "a partner is in the line of fire: $(@($partners | ForEach-Object { "$($_[0]) m, $($_[1]) degrees" }) -join '; ')" } else { 'the line is free' }) }
    # (the weaker one stops once every pilot has lost AP: two of the same ACs shoot each other down in the same moment, a draw. Until 2026-12-29 it went on to half
    # its AP; but once Primal Armor is gone two volleys, half a second, take most of an AC's: from 69 % to nothing while both fired)
    $all = $full -and $hurt.Count -ge $full.Count
    $shoot = $shoot -and -not $walk -and -not $step -and -not $Quiet -and $waited -ge $Wait -and ($Strong -or -not $all)
    if ($shoot) {
        # (the shots do nothing: a wall or a hill is between)
        # (what bursts on it takes a little AP all the same: a hit is a fiftieth of an AC's, in one go or in a few seconds)
        if ($slot -ne $hitSlot -or -not $hitAt) { $hitSlot = $slot; $hitAll = $ap[$slot]; $hitAt = $now }
        elseif ($hitAll - $ap[$slot] -ge $full[$slot] / 50) { $hitAll = $ap[$slot]; $hitAt = $now; $missed = 0 }
        # (it fires and no shot comes: the ammunition is gone. The other weapons)
        if (-not $firing) { $firing = $now }
        $last = if ($shotAt -and $shotAt -gt $firing) { $shotAt } else { $firing }
        if (($now - $last).TotalSeconds -gt 4 -and ($now - $swapAt).TotalSeconds -gt $(if ($shotAt -and $shotAt -gt $swapAt) { 8 } else { 20 })) { Say 'no shot for 4 s: the other weapons'; $swapAt = $now; $hitAt = $now.AddSeconds(1.5); Hold 0 0 $turn 0 0 'A,X'; Start-Sleep -Milliseconds 350; Hold 0 0 $turn 0 0; Start-Sleep -Milliseconds 1200; $firing = $null; continue }
        if (($now - $hitAt).TotalSeconds -gt $(if ($missed) { 4 } else { 6 }) -and ($Strong -or $missed -or ($now - $hitAt).TotalSeconds -gt 14)) { $missed++; $roundFrom = $here; $aside = $now.AddSeconds([math]::Min(6, 2 * $missed)); Say "fire without a hit at $dist m, the $missed. time: round it"; $hitAt = $now; continue }   # (further each time. The weaker one waits longer: two who go round together keep it between them)
    } else { $hitAt = $null; $firing = $null }
    $fire = if ($shoot) { 'RightShoulder,LeftShoulder pulse' } else { '' }
    # (on the way in: boost, let go two seconds of five for the energy, and a quick boost now and then on a long way)
    $far_off = $go -gt 0 -and $dist -gt $Near + 40
    $quick = $far_off -and $dist -gt 350 -and [math]::Abs($deg) -le 15 -and ($now - $quickAt).TotalSeconds -ge 2; if ($quick) { $quickAt = $now }
    if ($walk) { Hold $(if ($step) { 32767 * $step } else { 32767 * $(if ($round) { $side } else { $walkSide }) }) 0 $turn 0 0; continue }
    Hold (32767 * $step) $go $turn $(if ($step -or ($far_off -and $now.Second % 5 -lt 3)) { 255 } else { 0 }) $(if ($quick) { 255 } else { 0 }) $fire
}
for ($i = 0; $i -lt 20; $i++) { try { Set-Content $file '0 0 0 0 0 0' -ErrorAction Stop; break } catch { Start-Sleep -Milliseconds 100 } }
Say "ended$(if ($over) { ': the match is over' }), AP $($ap -join ' / ')"
