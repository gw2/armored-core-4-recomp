# The game is run once from each of the four fixed folders the tests run it from (tools\test_build.ps1), so that Windows' firewall has asked about
# every one of them, and it is checked that it does not ask any more. (This file is the same in both games.)
#
#   powershell -File tests\test_folders_test.ps1 [-Server acmp.duckdns.org]      (tools\run_tests.ps1 -TestFolders)
#
# For each folder: the game's build is put in it, if it is empty or holds another; two copies start from it (tools\mp2.ps1, tools\fa_mp2.ps1), and
# copy A hosts a room ONLINE through the real menus, which opens its network port: that is when Windows asks about a program it does not know. No
# match is played. If Windows asks, the question is the user's to answer: the copies stay up until it is answered, for up to 30 minutes (it would go
# with them), and the folder is played once more.
# Checks for each folder (4): the room was hosted; both copies ran from that folder; Windows did not ask (after its answer, if it had to ask);
# Windows' records have an Allow for the program, and no Block.
#   ... -Count   prints how many checks it makes, and runs nothing
param([string]$Server = 'acmp.duckdns.org', [switch]$Count)
$Declared = 16
if ($Count) { $Declared; exit 0 }
$root = Split-Path $PSScriptRoot -Parent
$env:TEST_PAIR = '1'   # (no other match runs beside this test, which uses all four folders: it is the first of the two a game can play at once, wherever its windows are)
$game = @('ac4', 'acfa' | Where-Object { Test-Path "$root\$_\src" })[0]
$nav = if ($game -eq 'ac4') { "$root\tools\ac4_pad.ps1" } else { "$root\tools\fa_nav.ps1" }
$fails = 0; $made = 0
function Check([string]$name, [bool]$ok, [string]$why = '') { $script:made++; if ($ok) { "ok    $name" } else { $script:fails++; "FAIL  $name : $why" } }
function Asked { [bool](Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -eq 'Windows Security' }) }
function Rules([string]$exe) { @(Get-NetFirewallApplicationFilter -PolicyStore PersistentStore | Where-Object { $_.Program -eq $exe } | ForEach-Object { "$(($_ | Get-NetFirewallRule).Action)" } | Sort-Object -Unique) }
# (only the two copies this test started, and their pads)
function Stop-Copies {
    foreach ($i in @(Get-Content "$root\work\mp2_pids.txt" -ErrorAction SilentlyContinue)) { Get-Process -Id ([int]$i) -ErrorAction SilentlyContinue | Where-Object ProcessName -eq $game | Stop-Process -Force -ErrorAction SilentlyContinue }
    . $nav; Nav-PadsStop
}
. "$root\tools\test_build.ps1"
$from = "$root\$game\out\build\win-amd64-relwithdebinfo"
$all = "$(Split-Path $root -Parent)\test_games\$game"
foreach ($n in 1..4) {
    $dir = "$all\$n"; $exe = "$dir\$game.exe"; $lock = $null; $ran = @()
    "folder $n ($exe)"
    try {
        # (the build is put there as Test-Build does it: only while no test uses the folder; and the folder is held while the copies run)
        New-Item -ItemType Directory -Force $dir | Out-Null
        if ((Build-Id $dir) -ne (Build-Id $from)) {
            $alone = [IO.File]::Open("$dir\in_use.lock", 'OpenOrCreate', 'ReadWrite', 'None')
            try { Build-Files $dir | Remove-Item -Force -ErrorAction Stop; Build-Files $from | Copy-Item -Destination $dir -ErrorAction Stop } finally { $alone.Dispose() }
            "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $n <- $from" | Add-Content -LiteralPath "$all\builds.log" -Encoding UTF8
        }
        $lock = [IO.File]::Open("$dir\in_use.lock", 'OpenOrCreate', 'Read', 'Read')
        "      Windows' records before: $(if ($r = Rules $exe) { $r -join ', ' } else { 'nothing' })"
        $mp2 = @{ Online = $true; Server = $Server; Exe = $exe }
        if ($game -eq 'ac4') { $mp2file = "$root\tools\mp2.ps1"; $mp2.NoEnter = $true } else { $mp2file = "$root\tools\fa_mp2.ps1"; $mp2.Create = $true; $mp2.Type = $true }
        for ($try = 1; $try -le 2; $try++) {
            $said = @(try { & $mp2file @mp2 2>&1 | ForEach-Object { "$_" } } catch { "$_" })
            $said | ForEach-Object { "      $_" }
            $pids = @([regex]::Matches(($said -join "`n"), '(?m)\b[AB] pid (\d+)') | ForEach-Object { [int]$_.Groups[1].Value })
            $ran = @(Get-Process -Id $pids -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Path)" })
            # (a question can come up a moment after the port is open)
            $asked = [bool]($said -match 'Windows Security question'); for ($i = 0; $i -lt 20 -and -not $asked; $i++) { $asked = Asked; Start-Sleep -Milliseconds 500 }
            if (-not $asked) { break }
            "      WINDOWS ASKS ($(Get-Date -Format 'HH:mm:ss')): waiting for the user's answer"
            $until = (Get-Date).AddMinutes(30); while ((Asked) -and (Get-Date) -lt $until) { Start-Sleep -Seconds 1 }
            "      the question is gone ($(Get-Date -Format 'HH:mm:ss'))$(if ($try -eq 1) { ': the folder is played once more' })"
            if ($try -eq 1) { Stop-Copies }
        }
        Check "folder ${n}: a room was hosted ONLINE" (($said -match '^A: in the lobby').Count -gt 0) (($said | Select-Object -Last 2) -join ' | ')
        Check "folder ${n}: both copies ran from it" ($ran.Count -eq 2 -and -not @($ran | Where-Object { $_ -ne $exe }).Count) "they ran from: $($ran -join ', ')"
        Check "folder ${n}: Windows did not ask" (-not $asked) 'it asked again after its answer'
        $r = Rules $exe
        Check "folder ${n}: Windows' records have an Allow for it" (($r -join ',') -eq 'Allow') "they have: $(if ($r) { $r -join ', ' } else { 'nothing' })"
    } catch { Check "folder ${n}: it ran" $false "$_" }
    finally { if ($lock) { $lock.Dispose() } }
    Stop-Copies
}
"$made checks, $fails failed"
if ($made -ne $Declared) { exit ($fails + 1000) }
exit $fails
