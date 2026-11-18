# Discovery through a NAT, with Docker: the game runs as an ONLINE host on this PC; a stand-in joiner in a container behind a Linux
# router container (iptables MASQUERADE with randomised source ports) sends the game's session search to it. Checks that the host's
# answer finds its way back through the NAT (the host must answer the address and port it saw, not the port 5003 the joiner sent from).
#   nat_test.ps1            launches the game itself (closes any running copy), runs the test, leaves the game up
#   nat_test.ps1 -NoLaunch  the host is already up in the CREATE MATCH lobby
# Needs Docker Desktop running; makes the networks ac4wan (172.28.0.0/24) and ac4lan (10.99.0.0/24) and two containers.
param([switch]$NoLaunch, [switch]$Fixed)
$root = Split-Path $PSScriptRoot -Parent
if (-not $NoLaunch) {
    Get-Process ac4 -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep -Seconds 1
    $toMp = "title; go 642,585 300; until top dialog is now 5s; wait 700; go 546,382 300; until hiding the CHANGE STORAGE 15s; wait 500; go 640,230 400; wait 900; go 546,382 300; wait 3000; go 640,382 800"
    $gameArgs = "--ac4_log_net=true|--ac4_log_mouse_menu=true|--ac4_online_ask=false|--ac4_online_host=-"
    & powershell -NoProfile -ExecutionPolicy Bypass -File "$PSScriptRoot\seq.ps1" -GameArgs $gameArgs -Steps "$toMp; go 210,164 1500; go 210,250 2500; go 209,636 1500; wait 3000; shot nat_host"
}
docker network create --subnet 172.28.0.0/24 ac4wan 2>$null | Out-Null
docker network create --subnet 10.99.0.0/24 ac4lan 2>$null | Out-Null
docker rm -f ac4router ac4joiner 2>$null | Out-Null
$hostIp = (docker run --rm alpine:3.20 getent hosts host.docker.internal).Split(' ')[0]
"host as the containers see it: $hostIp"
$random = if ($Fixed) { "" } else { "--random" }
docker create --name ac4router --cap-add NET_ADMIN --sysctl net.ipv4.ip_forward=1 --network ac4wan --ip 172.28.0.2 alpine:3.20 sh -c "apk add -q iptables tcpdump >/dev/null; WAN=`$(ip -o -4 addr | awk '/172.28.0.2/{print `$2}'); ip route replace default via 172.28.0.1 dev `$WAN; iptables -t nat -A POSTROUTING -o `$WAN -p udp -j MASQUERADE $random; tcpdump -n -l -i `$WAN udp 2>&1" | Out-Null
docker network connect --ip 10.99.0.2 ac4lan ac4router
docker start ac4router | Out-Null
Start-Sleep -Seconds 12   # (apk add)
"--- joiner (10.99.0.10, behind the router) ---"
docker run --rm --name ac4joiner --cap-add NET_ADMIN --network ac4lan --ip 10.99.0.10 -v "${PSScriptRoot}\natnet:/t:ro" python:3.12-alpine sh -c "ip route replace default via 10.99.0.2 && python /t/joiner.py $hostIp 5003"
$code = $LASTEXITCODE
"--- what crossed the router's outside (tcpdump) ---"
docker logs ac4router 2>&1 | Select-String "IP " | Select-Object -First 12
"--- the host's log ---"
Select-String -Path "$root\ac4\run.log" -Pattern "recvfrom\(.*12 bytes|\[broadcast sent to a peer\]|sendto\(.*361" | Select-Object -Last 6 | ForEach-Object { $_.Line.Substring(0, [Math]::Min(230, $_.Line.Length)) }
"joiner exit code $code (0 = the announcement came back through the NAT)"
