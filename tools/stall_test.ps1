# Times how long the launch waits when the regulation download stalls.
# Moves the installed regulation file aside, points the download at a local
# server that never answers, launches, and reports when the game gives up.
param([string]$Mode = 'silent', [int]$MaxWait = 240, [int]$Port = 8765)

$root = Split-Path $PSScriptRoot -Parent
$b = "$root\ac4\out\build\win-amd64-relwithdebinfo"
$sg = Join-Path $env:USERPROFILE 'Saved Games\Armored Core 4'
$reg = "$sg\regulations\regulation.bin"
$toml = "$sg\ac4.toml"

Get-Process ac4 -ErrorAction SilentlyContinue | Stop-Process -Force
$server = Start-Process python -ArgumentList "-I", "`"$root\tools\stall_server.py`"", $Port, $Mode -PassThru -WindowStyle Hidden
Start-Sleep -Milliseconds 800

if (Test-Path $reg) { Move-Item $reg "$reg.aside" -Force }
$original = Get-Content $toml
Set-Content $toml -Encoding ascii -Value (@($original | Where-Object { $_ -notmatch '^ac4_regulations_url' }) + "ac4_regulations_url = `"http://127.0.0.1:$Port/regulation.bin`"")
Remove-Item "$root\ac4\run.log" -ErrorAction SilentlyContinue

try {
    $start = Get-Date
    $p = Start-Process "$b\ac4.exe" -WorkingDirectory $b -PassThru
    Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSScriptRoot\mute.ps1`"", '-Ids', $p.Id | Out-Null   # (no sound in tests)
    $outcome = $null
    while (((Get-Date) - $start).TotalSeconds -lt $MaxWait) {
        Start-Sleep -Milliseconds 500
        if ($p.HasExited) { $outcome = "game exited with code $($p.ExitCode)"; break }
        $lines = Select-String -Path "$root\ac4\run.log" -Pattern 'regulations: (Only|No regulation|Could not|Downloaded and|The downloaded)' -ErrorAction SilentlyContinue
        $done = $lines | Where-Object { $_.Line -notmatch 'Downloading the complete archive' }
        if ($done) { $outcome = $done[0].Line; break }
    }
    $elapsed = [math]::Round(((Get-Date) - $start).TotalSeconds, 1)
    if ($outcome -and -not $p.HasExited) {
        # Did the window stay responsive, and does the game carry on afterwards?
        $responding = (Get-Process -Id $p.Id).Responding
        $p | Wait-Process -Timeout 20 -ErrorAction SilentlyContinue
        $after = if ($p.HasExited) { "exited with code $($p.ExitCode)" } else { "still running 20s later" }
        $movie = [bool](Select-String -Path "$root\ac4\run.log" -Pattern 'movie open' -Quiet)
        "window responding: $responding; game $after; reached the intro: $movie"
    }
    if ($outcome) { "gave up after ${elapsed}s: $outcome" }
    else { "STILL WAITING after ${elapsed}s (no result logged); window responding: $((Get-Process -Id $p.Id).Responding)" }
}
finally {
    Get-Process ac4 -ErrorAction SilentlyContinue | Stop-Process -Force
    Stop-Process -Id $server.Id -Force -ErrorAction SilentlyContinue
    Set-Content $toml -Encoding ascii -Value $original
    Remove-Item "$reg.download" -ErrorAction SilentlyContinue
    if (Test-Path "$reg.aside") { Move-Item "$reg.aside" $reg -Force }
    "restored: regulation.bin $((Get-Item $reg).Length) bytes; url override removed: $(-not (Select-String -Path $toml -Pattern 'ac4_regulations_url' -Quiet))"
}
