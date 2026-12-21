# The port's own ONLINE forms and on-screen keys, by the "overlay:" lines of the log, moved in with the pad as a player does.
$script:Ac4KeyRows = '1234567890', 'qwertyuiop', 'asdfghjkl-', "zxcvbnm,.'"
function Ac4-Overlay { $m = @(Get-Content $script:Ac4Log -ErrorAction SilentlyContinue | Where-Object { $_ -match '\[ac4\] overlay: ' }) | Select-Object -Last 1; if ($m) { return ($m -replace '^.*\[ac4\] overlay: ', '').TrimEnd() }; return '' }
function Ac4-OverlayPress([string]$Key, [int]$Ms = 1500) {   # (one press, and the overlay's answer; $false: it said nothing)
    $was = Ac4-Overlay; Nav-Keys $Key | Out-Null
    $e = (Get-Date).AddMilliseconds($Ms); while ((Get-Date) -lt $e) { if ((Ac4-Overlay) -cne $was) { return $true }; Start-Sleep -Milliseconds 30 }
    return $false
}
function Ac4-OverlayTo([string]$Key, [string]$Want, [int]$Max = 15) {
    for ($i = 0; $i -lt $Max -and (Ac4-Overlay) -notmatch $Want; $i++) { if (-not (Ac4-OverlayPress $Key)) { Ac4-Note RETRY "'$Key' in the overlay did nothing in 1.5 s: pressed again" } }
    if ((Ac4-Overlay) -notmatch $Want) { return "the overlay did not get to '$Want' ($(Ac4-Overlay))" }
    return ''
}
function Ac4-KeyPlace([string]$Label) { for ($r = 0; $r -lt 4; $r++) { if ($Label.Length -eq 1) { $c = $script:Ac4KeyRows[$r].IndexOf($Label.ToLower()); if ($c -ge 0) { return @($r, $c) } } }; return $null }
function Ac4-OverlayKey([string]$Label) {
    $want = "key $([regex]::Escape($Label)),"
    $to = Ac4-KeyPlace $Label
    for ($i = 0; $i -lt 40 -and (Ac4-Overlay) -cnotmatch $want; $i++) {
        $at = if ((Ac4-Overlay) -notmatch 'on the numpad' -and (Ac4-Overlay) -match 'key (\S),') { Ac4-KeyPlace $Matches[1] } else { $null }
        $key = if ($at -and $to) {
            if ($at[0] -ne $to[0]) { if ($at[0] -lt $to[0]) { 's' } else { 'w' } }
            elseif ((($to[1] - $at[1] + 10) % 10) -le 5) { 'd' } else { 'a' }
        } elseif ($at) { 's' } elseif ($to -and (Ac4-Overlay) -notmatch 'on the numpad') { 'w' } elseif ($i % 12 -eq 11) { 's' } else { 'd' }
        [void](Ac4-OverlayPress $key)
    }
    if ((Ac4-Overlay) -cnotmatch $want) { return "the key $Label was not reached ($(Ac4-Overlay))" }
    return ''
}
function Ac4-FormServer { if ((Ac4-Overlay) -match "form, row \d col \d, server '([^']*)'") { $Matches[1] } else { $null } }
function Ac4-Form([ValidateSet('host', 'connect')][string]$Kind, [string]$Server) {
    $end = (Get-Date).AddSeconds(15); while ((Get-Date) -lt $end -and (Ac4-Overlay) -notmatch "^$Kind form, row") { Start-Sleep -Milliseconds 100 }
    if ((Ac4-Overlay) -notmatch "^$Kind form, row") { throw "the $Kind form did not come up ($(Ac4-Overlay))" }
    Start-Sleep -Milliseconds 500   # (the press that opened it is let go)
    if ((Ac4-FormServer) -cne $Server) {
        "  the $Kind form says '$(Ac4-FormServer)': $Server is typed with the pad"
        $why = Ac4-OverlayTo 'w' 'row 0 '; if ($why) { throw $why }
        if (-not (Ac4-OverlayPress 'space')) { throw 'A on SERVER did not open the keyboard' }
        if ((Ac4-Overlay) -notmatch "text ''") { $why = Ac4-OverlayKey 'DELETE'; if ($why) { throw $why }; $why = Ac4-OverlayTo 'space' "text ''" 60; if ($why) { throw $why } }
        foreach ($c in $Server.ToCharArray()) { $why = Ac4-OverlayKey "$c"; if ($why) { throw $why }; if (-not (Ac4-OverlayPress 'space')) { throw "A on the key $c typed nothing ($(Ac4-Overlay))" } }
        $why = Ac4-OverlayKey 'OK'; if ($why) { throw $why }
        [void](Ac4-OverlayPress 'space')
        if ((Ac4-FormServer) -cne $Server) { throw "the form does not have the server that was typed ($(Ac4-Overlay))" }
    }
    # (whatever comes after it, the list or the form again with "no matches", may be there at once: the line since START counts, not the last one)
    $had = @(Get-Content $script:Ac4Log).Count; $took = { [bool](@(Get-Content $script:Ac4Log | Select-Object -Skip $had) -match 'overlay: closed \(accepted\)') }
    Nav-Keys 'enter' | Out-Null
    $end = (Get-Date).AddSeconds(5); while ((Get-Date) -lt $end -and -not (& $took)) { Start-Sleep -Milliseconds 100 }
    if (-not (& $took)) { throw "START did not take the $Kind form ($(Ac4-Overlay))" }
    "  the $Kind form taken with START, server $Server"
}
