# The guide for whoever runs a server (server\README.md), done as it says: an empty server of its own, on this PC, in Docker, by the guide's own
# commands, with the self-signed certificate, the one kind that needs no sign-up and no router. Never the server on the internet: this one has
# its own folder (work\server_guide), its own containers (ac4-guide-test) and an empty database, stays off the list of servers, and is taken away at the end.
#   -Part setup   the three steps, the fingerprint, a check through HTTPS, a backup, and an upgrade: the same certificate and pilots after it
#   -Part game    the same server again, and the game: a player types its address with the pad, is shown the fingerprint and says TRUST
# The way without Docker is server\test_guide.py. DuckDNS and the public address need a sign-up and a router: the project's own server runs so.
# Docker Desktop is started if it is not running (it opens no window), and stopped again then.
#
#   powershell -File tools\run_tests.ps1 -ServerGuide        (this file is run by it)
#   ... -Count   prints how many results it gives, and runs nothing
param([ValidateSet('setup', 'game')][string]$Part = 'setup', [switch]$Count)
$Declared = @{ setup = 10; game = 8 }[$Part]
if ($Count) { $Declared; exit 0 }
$root = Split-Path $PSScriptRoot -Parent
$script:n = 0; $script:fails = 0
function Result([string]$name, [bool]$ok, [string]$why = '') { $script:n++; if ($ok) { "PASS  $name" } else { $script:fails++; "FAIL  $name$(if ($why) { " : $why" })" } }
$guide = Get-Content "$root\server\README.md" -Raw
$dir = "$root\work\server_guide"; $here = "$dir\server"; $env:COMPOSE_PROJECT_NAME = 'ac4-guide-test'
# One of the guide's commands, in the server's folder: it has to stand in the guide as it is run here. -More: what the guide leaves to the host
# (<command>). -Answers: what the host types.
function Run-Guide([string]$Command, [string]$More = '', [string]$Answers = '') {
    if (-not $guide.Contains($Command)) { throw "the guide does not have the command '$Command'" }
    if (-not $Answers) { return (Run-Here "$Command$More") }
    [IO.File]::WriteAllText("$dir\answers.txt", $Answers)
    return (Run-Here ($Command -replace ' run --rm ', ' run --rm -T ') "$dir\answers.txt")
}
function Run-Here([string]$Command, [string]$From = '') {
    Write-Host "  > $Command"
    $in = if ($From) { ' <"' + $From + '"' } else { '' }
    [IO.File]::WriteAllText("$dir\step.bat", "@echo off`r`ncd /d `"$here`"`r`n$Command$in 2>&1`r`nexit /b %ERRORLEVEL%`r`n")
    $said = (@(& cmd /c "`"$dir\step.bat`"") -join "`n"); $script:code = $LASTEXITCODE
    if ($script:code) { Write-Host "    exit code $($script:code): $said" }
    return $said
}
function Engine { [bool](cmd /c 'docker info --format {{.ServerVersion}} 2>nul') }
function Print-Of([string]$Text) { [regex]::Match($Text, '(?:[0-9A-F]{4} ){15}[0-9A-F]{4}').Value }
function Pilots { Run-Guide 'docker compose exec ac4-server python -I ac4_admin.py' ' pilots' }
$started = $false
try {
    if (-not (Engine)) {
        '  Docker Desktop is started for this test'
        $started = $true; cmd /c 'docker desktop start 2>&1' | ForEach-Object { "  $_" }
        $end = (Get-Date).AddMinutes(3); while ((Get-Date) -lt $end -and -not (Engine)) { Start-Sleep -Seconds 2 }
    }
    if (-not (Engine)) { throw 'Docker does not run' }
    # (what a stopped run of this test left, and then the folder as a host has it: only the repository's files)
    if (Test-Path "$here\docker-compose.yml") { [void](Run-Here 'docker compose down -v') }
    Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue; New-Item -ItemType Directory -Force $here | Out-Null
    if (Get-NetTCPConnection -State Listen -LocalPort 443 -ErrorAction SilentlyContinue) { throw 'another program on this PC has port 443' }
    foreach ($f in @(& git -C $root ls-files server)) { Copy-Item -LiteralPath "$root\$f" -Destination $here }
    [IO.File]::WriteAllText("$here\.env", "AC4_DIRECTORY=none`n")   # (the guide's own setting to stay off the list)

    # --- the three steps ---
    $said = Run-Guide 'docker compose run --rm setup' -Answers "3`n`n"
    $wrote = Get-Content "$here\.env" -Raw
    $ok1 = -not $script:code -and $said -match 'Self-signed' -and $wrote -match '(?m)^AC4_HTTPS=selfsigned$' -and $wrote -match '(?m)^AC4_HTTPS_PORT=443$' -and $wrote -match '(?m)^AC4_DIRECTORY=none$'
    $said2 = Run-Guide 'docker compose up -d --build'; $ok2 = -not $script:code
    $up = @((Run-Here 'docker compose ps --services --status running') -split "`n" | Where-Object { $_ -in 'ac4-server', 'https', 'caddy' })
    $end = (Get-Date).AddSeconds(60); do { $print = Print-Of (Run-Guide 'docker compose logs https'); if ($print) { break }; Start-Sleep -Seconds 1 } while ((Get-Date) -lt $end)
    $again = Print-Of (Run-Guide 'docker compose exec https python -I https_keeper.py fingerprint')
    if ($Part -eq 'setup') {
        Result 'step 1: the setup asks for the kind of certificate and the port, and writes them to .env' $ok1 "$wrote $said"
        Result 'step 2: the three programs run' ($ok2 -and $up.Count -eq 3) "running: $($up -join ', '); $said2"
        Result 'step 3: the log says what players type, with the fingerprint' ([bool]$print)
        Result 'the fingerprint command shows the same one' ($print -and $again -ceq $print) "log: $print; command: $again"
    }
    if (-not ($ok1 -and $ok2 -and $print)) { throw 'the server is not up' }

    if ($Part -eq 'setup') {
        $end = (Get-Date).AddSeconds(30)
        do { $said = Run-Here "python -I check_server.py https://127.0.0.1 --fingerprint `"$print`""; if (-not $script:code) { break }; Start-Sleep -Seconds 2 } while ((Get-Date) -lt $end)
        Result 'players reach it over HTTPS: sign-up, a match of each game, its result, the pilots'' pages (check_server.py)' (-not $script:code -and $said -match '(?m)^OK') $said
        $before = Pilots
        Result 'it was empty: the two pilots of that check are its only ones (ac4_admin.py)' (@($before -split "`n" | Where-Object { $_ -match '\S' }).Count -eq 2 -and $before -match 'CheckHost' -and $before -match 'CheckJoin') $before
        # (a backup while it runs, by the guide's two commands)
        [void](Run-Guide 'docker compose exec ac4-server python -c "import sqlite3; sqlite3.connect(''/data/leaderboard.db'').backup(sqlite3.connect(''/data/backup.db''))"'); $ok = -not $script:code
        [void](Run-Guide 'docker compose cp ac4-server:/data/backup.db .'); $ok = $ok -and -not $script:code
        $said = Run-Here 'python -I ac4_admin.py --db backup.db pilots'
        Result 'the backup has them' ($ok -and $said -match 'CheckHost' -and $said -match 'CheckJoin') $said
        # (an upgrade: new files over the old ones, and the same command. One file is changed, so that there is something to build and to start anew)
        [IO.File]::AppendAllText("$here\ac4_server.py", "`n# (newer)`n")
        $was = Run-Here 'docker compose ps -q ac4-server'
        $said = Run-Guide 'docker compose up -d --build'; $ok = -not $script:code; $now = Run-Here 'docker compose ps -q ac4-server'
        Result 'an upgrade: the same command starts the new files' ($ok -and $now -and $now -ne $was) $said
        $end = (Get-Date).AddSeconds(30); do { $after = Print-Of (Run-Guide 'docker compose exec https python -I https_keeper.py fingerprint'); if ($after) { break }; Start-Sleep -Seconds 1 } while ((Get-Date) -lt $end)
        Result 'the certificate is still the same one' ($after -ceq $print) "$print, then $after"
        $said = Pilots; Result 'and the pilots are still there' ($said -ceq $before) $said
    } else {
        # --- the game, as a player who has been told the address and the fingerprint ---
        if (-not $env:NAV_COPY) { $env:NAV_COPY = 'serverguide' }
        $env:NAV_LOG = "$env:USERPROFILE\ac4_server_guide_test.log"
        . "$root\tools\ac4_pad.ps1"
        $script:mark = 0
        function New-Lines { @(Get-Content $env:NAV_LOG | Select-Object -Skip $script:mark) }
        function Mark { $script:mark = @(Get-Content $env:NAV_LOG).Count }
        function Wait-New([string]$Rx, [int]$Seconds = 10) { $end = (Get-Date).AddSeconds($Seconds); do { if (@(New-Lines) -match $Rx) { return $true }; Start-Sleep -Milliseconds 150 } while ((Get-Date) -lt $end); return $false }
        function Said { "the game says: $(@(New-Lines) -match '\[ac4\] (overlay|online): ' | Select-Object -Last 3)" }
        function Go([string]$Id, [string[]]$Then = @(), [int]$Seconds = 20) {
            if ($Id -and -not (Ac4-FocusTo $Id)) { throw "could not reach $Id (highlight on $(Ac4-Focus))" }
            Nav-Keys 'space'
            if ($Id -and $Then -and -not (Ac4-WaitFocus $Then 6) -and (Ac4-Focus) -eq $Id) { Ac4-Note RETRY "A on $Id did nothing in 6 s: pressed again"; Nav-Keys 'space' }
            if ($Then -and -not (Ac4-WaitFocus $Then $Seconds)) { throw "after $Id the highlight is on $(Ac4-Focus), not on $Then" }
            Start-Sleep -Milliseconds 700
        }
        try {
            Remove-Item $env:NAV_LOG -ErrorAction SilentlyContinue
            Nav-Launch @("--log_file=$($env:NAV_LOG -replace '\\', '/')", '--ac4_log_state=true', '--ac4_log_mouse_menu=true', '--ac4_online_name=GuidePlayer')
            $why = Ac4-PassTitle; if ($why) { throw $why }
            if (-not (Ac4-TitleTo '1F6')) { throw "MULTIPLAYER could not be highlighted on the title menu ($(Ac4-Title))" }
            Nav-Keys 'space'
            for ($i = 0; $i -lt 40; $i++) { $last = Select-String -Path $env:NAV_LOG -Pattern 'state: top=' | Select-Object -Last 1; if ($last -and $last.Line -match 'top_vtable=82047908') { break }; Start-Sleep -Milliseconds 250 }
            Start-Sleep -Milliseconds 500
            Go '' @('23F0') 15                                                                                  # "Load game progress data?" YES
            for ($i = 0; $i -lt 8 -and (Ac4-Focus) -ne '1B58'; $i++) { Nav-Keys 'space'; Start-Sleep -Milliseconds 2500 }   # the save, OK, OK
            if ((Ac4-Focus) -ne '1B58') { throw "MULTIPLAYER did not come up (highlight on $(Ac4-Focus))" }
            Start-Sleep -Seconds 1
            Go '1B58' @('1B6C', '1B6D', '1B6E', '1B6F'); Go '1B6D' @('1B76', '1B77', '1B7A')
            Go '1B76'; Mark
            Ac4-Form 'connect' '127.0.0.1'
            $asked = Wait-New 'has a certificate of its own: asking about [0-9A-Fa-f]+' 20
            Result 'the game meets the server for the first time, and asks about it' $asked (Said)
            $shown = [regex]::Match("$(@(New-Lines) -match 'asking about' | Select-Object -Last 1)", 'asking about ([0-9A-Fa-f]+)').Groups[1].Value
            Result 'the fingerprint it shows is the one the guide''s command gave' ($shown -and $shown -eq ($again -replace ' ', '')) "game $shown, guide $again"
            if (-not (Wait-New 'overlay: trust question, row \d+, button 1' 10)) { throw "the question is not up ($(Ac4-Overlay))" }
            $said = Pilots; Result 'until the player says yes the server knows nobody' ($said -notmatch 'GuidePlayer') $said
            $why = Ac4-OverlayTo 'left' 'trust question, row \d+, button 0'; if ($why) { throw $why }
            Mark; Nav-Keys 'space'
            Result 'TRUST: the game signs up there and gets the server''s list of matches' (Wait-New 'matchmaking: (\d+|No) matches listed' 30) (Said)
            $said = Pilots; Result 'the server has the player now' ($said -match 'GuidePlayer') $said
            # (the next time: nothing is asked)
            Start-Sleep -Seconds 1
            for ($i = 0; $i -lt 3 -and (Ac4-Overlay) -notmatch '^closed'; $i++) { Start-Sleep -Milliseconds 800; [void](Ac4-OverlayPress 'backspace') }
            Start-Sleep -Milliseconds 1200
            if (-not (Ac4-FocusTo '1B76')) { throw "CUSTOM MATCH could not be reached (highlight on $(Ac4-Focus))" }
            Mark; Nav-Keys 'space'
            Result 'the form has the address from now on' (Wait-New "overlay: connect form, row \d col \d, server '127\.0\.0\.1'") (Said)
            Start-Sleep -Milliseconds 800; Mark; Nav-Keys 'enter'
            $answered = Wait-New 'matchmaking: (\d+|No) matches listed' 30
            Result 'the next search goes there without a question' ($answered -and -not (@(New-Lines) -match 'asking about')) (Said)
            Result 'nothing crashed' ([bool](Nav-Game) -and -not (Select-String -LiteralPath $env:NAV_LOG -Pattern '\[ac4\] crash:' -Quiet))
        } finally { Nav-Stop; Nav-PadsStop }
    }
} catch { "stopped: $_" } finally {
    if ((Test-Path "$here\docker-compose.yml") -and (Engine)) { [void](Run-Here 'docker compose down -v --rmi local'); if ($script:code) { $script:fails++; 'the server could not be taken away' } }
    Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue
    if ($started) { '  Docker Desktop is stopped again'; cmd /c 'docker desktop stop 2>&1' | Out-Null }
}
if ($script:n -ne $Declared) { "this run gave $($script:n) results, but the script declares $Declared"; exit 1000 }
exit $script:fails
