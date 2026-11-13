# Crawls the SYSTEM menu once and writes what it finds to work\menu_crawl.txt and
# a screenshot of every screen to work\crawl_<n>_<name>.png:
#   - which button has focus when the System screen first appears
#   - for each button: press Down the counted number of times from the top, open it with A,
#     wait for the screen, screenshot it, back out with B, and note which button has focus then
# The point is to learn the menu's behaviour once, so later navigation can use counted
# presses (menu_map.ps1) instead of checking the highlight after every press.
. "$PSScriptRoot\nav.ps1"
. "$PSScriptRoot\menu_map.ps1"

$root = Split-Path $PSScriptRoot -Parent
$items = @(
    @{ n = 'save';    y = 162 }, @{ n = 'load';    y = 216 }, @{ n = 'delete';  y = 270 },
    @{ n = 'control'; y = 324 }, @{ n = 'game';    y = 378 }, @{ n = 'video';   y = 432 },
    @{ n = 'regs';    y = 487 }, @{ n = 'title';   y = 540 }, @{ n = 'desktop'; y = 593 })
$out = New-Object System.Collections.Generic.List[string]

# Which System button is highlighted: scan the left edge of each button.
function Focused {
    for ($i = 0; $i -lt $items.Count; $i++) {
        $y = $items[$i].y - 10
        foreach ($x in 322, 330, 345) { if (Nav-Lit $x $y) { return $i } }
    }
    return -1
}

$out.Add("focus when the System screen first appears: $(Focused)")
$skip = @('save', 'load', 'delete', 'title', 'desktop')    # these act on save data or leave; just record position
foreach ($k in 0..($items.Count - 1)) {
    $it = $items[$k]
    # from the top: Up wraps, so go to the top by pressing Down until item 0 is lit, then count
    $guard = 0
    while ((Focused) -ne 0 -and $guard -lt 12) { Nav-Keys 'w,wait:0.25' | Out-Null; $guard++ }
    if ($k -gt 0) { Nav-Keys ((1..$k | ForEach-Object { 's,wait:0.25' }) -join ',') | Out-Null }
    Start-Sleep -Milliseconds 400
    $at = Focused
    $out.Add("press Down x$k from the top -> focused item $at ($($items[$at].n)); expected $($it.n)")
    if ($skip -contains $it.n) { continue }
    Nav-Keys 'space,wait:1.6' | Out-Null
    Nav-Shot ("crawl_{0}_{1}" -f $k, $it.n) | Out-Null
    Nav-Keys 'backspace,wait:1.4' | Out-Null
    $back = Focused
    $out.Add("  opened $($it.n); after B the System screen shows focus on item $back")
}
Set-Content -Path "$root\work\menu_crawl.txt" -Value $out
$out
