# Holds what a virtual pad (tools\pads.ps1) should hold in a match, and only while the games are in it: started by Nav-PadHold (nav.ps1).
# Every 200 ms it reads the last "state:" line of each log; while every one says the game shows no menu (InMatch), the pad holds State,
# otherwise nothing. It ends, holding nothing, once a log has a line like Pattern (the match is over) or after Seconds, also if the test
# that started it has stopped or failed. A held stick and triggers therefore never go through a menu on their own.
# Without InMatch: State is held from the start (it was written by Nav-PadHold) until Pattern or Seconds.
param([int]$Pad, [string]$State = '', [string]$Logs = '', [string]$Pattern = '', [string]$InMatch = '', [int]$Seconds = 180, [string]$PadsDir, [string]$Then = '', [double]$After = 0, [string]$Behind = '')
# -Then, -After: that many seconds after the battle has begun (the first "state: match AP" line) State gives way to Then. Its buttons are
# pressed and let go over and over when it ends in "pulse" (pads.ps1 does it): a weapon held since before BATTLE START does not fire. Then can be several, one after the other, each with
# its seconds ("0 0 0 0 0 0 A,X pulse @34; 0 0 0 0 0 0 Y @0.3; 0 0 0 0 0 0 A,X pulse"); the last one stays.
# A button with * after it ("RightShoulder,LeftShoulder*") is pressed only until every pilot of the match has lost AP, by the logs' "state: match AP" lines.
# -Behind: how long each log was, in bytes, with | between them: only what comes after that counts (another match in the same logs).
$logFiles = @($Logs -split '\|' | Where-Object { $_ })   # (one string, the paths with | between them)
$file = Join-Path $PadsDir "$Pad.hold"
$nothing = '0 0 0 0 0 0'
$script:wrote = $null
function Write-Hold([string]$what, [string]$why) {
    $script:wrote = $what
    Add-Content (Join-Path $PadsDir 'letgo.log') "$(Get-Date -Format HH:mm:ss.fff) pad $Pad [$what] $why" -ErrorAction SilentlyContinue
    for ($try = 0; $try -lt 50; $try++) {   # (the pads' own program reads the file now and then)
        try { Set-Content $file $what -ErrorAction Stop; return } catch { Start-Sleep -Milliseconds 100 }
    }
}
# Each log is read as it grows, from where the last look ended, so its last "state:" line is always known (during a match the game logs a lot
# and the state not at all, so a look at its end only would not find it).
$script:readTo = @{}; $script:lastState = @{}; $script:begun = $null; $script:over = $false; $script:full = $null; $script:hurt = @{}
if ($Behind) { $n = 0; foreach ($at in $Behind -split '\|') { $script:readTo[$logFiles[$n++]] = [long]$at } }
function Read-State([string]$path) {
    try {
        $s = [IO.File]::Open($path, 'Open', 'Read', 'ReadWrite,Delete')
        try {
            $from = if ($script:readTo.ContainsKey($path) -and $script:readTo[$path] -le $s.Length) { $script:readTo[$path] } else { 0 }
            $s.Seek($from, 'Begin') | Out-Null
            # (only whole lines, and the next look starts right after the last of them: what the game wrote during the look, or half a line at
            # its end, was skipped before, and with it the line that says the match has begun: the pads then held nothing)
            $buf = New-Object byte[] ($s.Length - $from); $n = 0
            while ($n -lt $buf.Length -and ($k = $s.Read($buf, $n, $buf.Length - $n)) -gt 0) { $n += $k }
            $whole = if ($n) { [Array]::LastIndexOf($buf, [byte]10, $n - 1) + 1 } else { 0 }
            foreach ($line in ([Text.Encoding]::UTF8.GetString($buf, 0, $whole) -split "`n")) { if ($Behind -and $Pattern -and $line -match $Pattern) { $script:over = $true }; if ($line.Contains('state: top=')) { $script:lastState[$path] = $line.TrimEnd() } elseif (-not $script:begun -and $line.Contains('state: match AP')) { $script:begun = Get-Date } }   # (the "state: top=" lines, not "state: value")
            foreach ($m in [regex]::Matches([Text.Encoding]::UTF8.GetString($buf, 0, $whole), 'state: match AP((?: \d+)+)')) {
                $ap = @($m.Groups[1].Value.Trim() -split ' ' | ForEach-Object { [int]$_ }); if (-not $script:full) { $script:full = $ap }
                for ($i = 0; $i -lt $ap.Count; $i++) { if ($i -lt $script:full.Count -and $ap[$i] -lt $script:full[$i]) { $script:hurt[$i] = $true } }
            }
            $script:readTo[$path] = $from + $whole
        } finally { $s.Close() }
    } catch {}
    return $script:lastState[$path]
}
$since = @{}; foreach ($l in $logFiles) { $since[$l] = (Get-Item $l -ErrorAction SilentlyContinue).Length }
$start = (Get-Item $file -ErrorAction SilentlyContinue).LastWriteTimeUtc
$holding = -not $InMatch; $fighting = ''
Add-Content (Join-Path $PadsDir 'letgo.log') "$(Get-Date -Format HH:mm:ss.fff) pad $Pad watching (in match: [$InMatch], over: [$Pattern], logs: $($logFiles.Count))" -ErrorAction SilentlyContinue
# It ends too when the pads it was started for are gone (their slots.txt is another one or none): a match that never began left it holding, and it
# pressed through the menus of the next copies on a pad with the same number (2026-12-20).
$pads = Join-Path $PadsDir 'slots.txt'; $padsAt = (Get-Item $pads -ErrorAction SilentlyContinue).LastWriteTimeUtc
for ($end = (Get-Date).AddSeconds($Seconds); (Get-Date) -lt $end; Start-Sleep -Milliseconds 200) {
    if ((Get-Item $pads -ErrorAction SilentlyContinue).LastWriteTimeUtc -ne $padsAt) { exit }
    if (-not $InMatch -and (Get-Item $file -ErrorAction SilentlyContinue).LastWriteTimeUtc -ne $start) { exit }   # (held anew since: not ours)
    if ($Behind) { foreach ($l in $logFiles) { [void](Read-State $l) }; if ($script:over) { break } }
    elseif ($Pattern -and $logFiles -and (Select-String -Path $logFiles -Pattern $Pattern -Quiet -ErrorAction SilentlyContinue)) { break }
    if ($InMatch) {
        if ($null -ne $script:wrote -and ((Get-Content $file -ErrorAction SilentlyContinue) -join '') -ne $script:wrote) { exit }   # (somebody else holds or let go since)
        $in = $logFiles.Count -gt 0
        foreach ($l in $logFiles) { if ((Read-State $l) -notmatch $InMatch) { $in = $false } }
        if ($in -and -not $holding) { Write-Hold $State 'in the match'; $holding = $true }
        elseif (-not $in -and $holding) { Write-Hold $nothing 'a menu'; $holding = $false }
        if ($in -and $holding -and $Then -and $script:begun -and ((Get-Date) - $script:begun).TotalSeconds -ge $After) {
            $t = ((Get-Date) - $script:begun).TotalSeconds - $After; $now = ''
            foreach ($part in ($Then -split ';')) { $q = $part -split '@'; $now = $q[0].Trim(); if ($q.Count -lt 2 -or $t -lt [double]$q[1]) { break }; $t -= [double]$q[1] }
            $now = if ($script:full -and $script:hurt.Count -ge $script:full.Count) { $now -replace ',\w+\*', '' } else { $now -replace '\*', '' }
            if ($now -ne $fighting) { $fighting = $now; Write-Hold $now 'stands and fires' }
        }
    }
}
Write-Hold $nothing 'done'
