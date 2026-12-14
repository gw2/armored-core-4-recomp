# Two copies of the game on one PC for SYSTEM LINK tests: copy A (127.0.0.1, the real profile) creates a match and sits in the lobby,
# copy B (127.0.0.2, a copy of the profile in %USERPROFILE%\ac4_prof_b) goes to SYSTEM LINK and presses ENTER MATCH.
#   mp2.ps1            launch both and drive A to the lobby and B to ENTER MATCH
#   mp2.ps1 -Online    the same through the ONLINE button: no peer list; A presses ONLINE with no address (host), B presses ONLINE with
#                      A's address (127.0.0.1) and ENTER MATCH.
# Logs: A ac4\run.log, B %USERPROFILE%\ac4_prof_b\b.log. The windows are 1280x720 and share the mouse, so do not touch it meanwhile.
param([switch]$NoEnter, [switch]$Online, [switch]$NoForm, [switch]$Quick, [int]$Port = 0, [int]$JoinPort = 0, [string]$BHost = '127.0.0.1', [string]$Server = '', [switch]$DefaultA, [string[]]$GameArgs = @())
$root = Split-Path $PSScriptRoot -Parent
$exe = "$root\ac4\out\build\win-amd64-relwithdebinfo\ac4.exe"
$dir = Split-Path $exe
$user = $env:USERPROFILE -replace '\\', '/'
# Only the copies this script started last time are stopped, never a game the player has open.
Get-Content "$root\work\mp2_pids.txt" -ErrorAction SilentlyContinue | ForEach-Object {
    Get-Process -Id $_ -ErrorAction SilentlyContinue | Where-Object ProcessName -eq 'ac4' | Stop-Process -Force
}
Start-Sleep -Seconds 1
Remove-Item "$root\ac4\run.log", "$env:USERPROFILE\ac4_prof_b\b.log", "$env:USERPROFILE\ac4_prof_a\a.log" -ErrorAction SilentlyContinue
$common = '--fullscreen=false', '--window_width=1280', '--window_height=720', '--ac4_log_net=true', '--ac4_log_mouse_menu=true'
$common += $GameArgs
if ($Online) { $common += '--ac4_online_bind=127.0.0.1' } else { $common += '--ac4_net_peers=127.0.0.1,127.0.0.2' }
$extraA = @(); $extraB = @()
# (the connect form is used: B's form starts with the last address, 127.0.0.1 in online.txt; add -NoForm to skip it with the test settings)
if ($Online -and $Port) { $extraA += "--ac4_online_port=$Port"; $extraB += "--ac4_online_port=$Port" }   # (the form's PORT starts with it)
if ($Online -and $JoinPort) { $extraB = @($extraB | Where-Object { $_ -notlike '--ac4_online_port=*' }) + "--ac4_online_port=$JoinPort" }   # (B searches at another port: tests\tunnel\fuzz_proxy.py in between)
if ($Online) { $extraB += "--ac4_online_host=$BHost", "--ac4_online_dir=$user/ac4_prof_b" }   # (the form's address starts with it)
if ($Online -and $NoForm) { $extraA += '--ac4_online_ask=false'; $extraB += '--ac4_online_ask=false' }
# -Server http://host:port: MATCHMAKING. A lists its match on the server (CREATE MATCH), B's QUICK / CUSTOM MATCH takes the server's first match
# (B reaches A at 127.0.0.1 instead of the listed LAN address). With -NoForm the server setting is used at once, otherwise the form is used.
if ($Online -and $Server) { $extraA += "--ac4_online_server=$Server", '--ac4_online_name=PilotA'; $extraB += "--ac4_online_server=$Server", '--ac4_online_name=PilotB', '--ac4_online_mm_host=127.0.0.1' }
# -DefaultA: copy A also runs on a default profile (%USERPROFILE%\ac4_prof_a, a copy of B's), so both start with the same preset AC (a draw test needs equal AP)
if ($DefaultA) { $extraA += "--user_data_root=$user/ac4_prof_a", "--log_file=$user/ac4_prof_a/a.log", '--log_level=debug', '--gpu_plugin=xenos', '--input_backend=xinput', '--video_mode_width=1280', '--video_mode_height=720', "--ac4_online_dir=$user/ac4_prof_a" }
$a = Start-Process -FilePath $exe -WorkingDirectory $dir -PassThru -ArgumentList ($common + '--ac4_net_ip=127.0.0.1' + $extraA)
Start-Sleep -Seconds 12
$b = Start-Process -FilePath $exe -WorkingDirectory $dir -PassThru -ArgumentList ($common + "--user_data_root=$user/ac4_prof_b", "--log_file=$user/ac4_prof_b/b.log", '--log_level=debug', '--gpu_plugin=xenos', '--input_backend=xinput', '--video_mode_width=1280', '--video_mode_height=720', '--ac4_net_ip=127.0.0.2', '--ac4_xuid_offset=1' + $extraB)
"A pid $($a.Id), B pid $($b.Id)"
Set-Content "$root\work\mp2_pids.txt" $a.Id, $b.Id
. "$PSScriptRoot\nav.ps1"
Nav-SideBySide $a.Id, $b.Id   # (A on the left, B on the right)
$env:NAV_NOLAUNCH = "1"
$toMp = "title; go 642,585 300; until top dialog is now 5s; wait 700; go 546,382 300; until hiding the CHANGE STORAGE 15s; wait 500; go 640,230 400; wait 900; go 546,382 300; wait 3000; go 640,382 800"
$env:NAV_PID = "$($a.Id)"; $env:NAV_LOG = $(if ($DefaultA) { "$env:USERPROFILE\ac4_prof_a\a.log" } else { "$root\ac4\run.log" })
$press = if ($Online) { "go 210,164 1500" } else { "go 210,226 1500" }   # ONLINE or SYSTEM LINK
# ONLINE: Xbox Live menu > PLAYER MATCH > CREATE MATCH (the port then presses SYSTEM LINK and CREATE MATCH itself); SYSTEM LINK: CREATE MATCH
$aSteps = if ($Online) { "$press; go 210,222 1500; go 210,336 2000; " + $(if ($NoForm) { "wait 5000" } else { "go 344,397 6000" }) + "; go 209,636 1500; wait 4000; shot mp2_a" } else { "$press; go 210,250 2500; go 209,636 1500; wait 4000; shot mp2_a" }
& powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\seq.ps1" -Steps "$toMp; $aSteps"
$env:NAV_PID = "$($b.Id)"; $env:NAV_LOG = "$env:USERPROFILE\ac4_prof_b\b.log"
$enter = if ($NoEnter) { "" } elseif ($Online) { "; $press; go 210,222 1500; go 210,$(if ($Quick) { 182 } else { 259 }) 2000; " + $(if ($NoForm) { "wait 7000" } else { "go 344,461 9000" }) + "; shot mp2_b" } else { "; $press; go 210,171 6000; shot mp2_b" }   # (ONLINE: PLAYER MATCH > CUSTOM MATCH: the port asks / uses the address, presses SYSTEM LINK and ENTER MATCH)
& powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\seq.ps1" -Steps "$toMp$enter"
