# Times real regulation downloads: removes the installed file, launches the
# game, records how long the download took and whether it succeeded, closes
# the game, and repeats after a pause.
param([int]$Runs = 5, [int]$GapSeconds = 120, [int]$WaitSeconds = 12)

$root = Split-Path $PSScriptRoot -Parent
$b = "$root\ac4\out\build\win-amd64-relwithdebinfo"
$reg = Join-Path $env:USERPROFILE 'Saved Games\Armored Core 4\regulations\regulation.bin'
$fmt = 'yyyy-MM-dd HH:mm:ss.fff'

for ($i = 1; $i -le $Runs; $i++) {
    Get-Process ac4 -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep -Milliseconds 500
    Remove-Item $reg -Force -ErrorAction SilentlyContinue
    Remove-Item "$root\ac4\run.log" -ErrorAction SilentlyContinue
    $p = Start-Process "$b\ac4.exe" -WorkingDirectory $b -PassThru
    Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSScriptRoot\mute.ps1`"", '-Ids', $p.Id | Out-Null   # (no sound in tests)
    $deadline = (Get-Date).AddSeconds($WaitSeconds)
    $lines = @()
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Milliseconds 400
        $lines = @((Select-String -Path "$root\ac4\run.log" -Pattern 'regulations: (Only|No regulation|Downloaded|Could)' -ErrorAction SilentlyContinue).Line)
        if ($lines.Count -ge 2) { break }
    }
    Get-Process ac4 -ErrorAction SilentlyContinue | Stop-Process -Force
    $stamp = (Get-Date).ToString('HH:mm:ss')
    if ($lines.Count -ge 2) {
        $a = [datetime]::ParseExact($lines[0].Substring(1, 23), $fmt, $null)
        $z = [datetime]::ParseExact($lines[-1].Substring(1, 23), $fmt, $null)
        $ok = $lines[-1] -match 'Downloaded and installed'
        "run $i at ${stamp}: $([math]::Round(($z - $a).TotalSeconds, 2)) s -> $(if ($ok) { 'installed' } else { 'FAILED (timed out or error)' })"
    } else {
        "run $i at ${stamp}: no result within $WaitSeconds s"
    }
    if ($i -lt $Runs) { Start-Sleep -Seconds $GapSeconds }
}
"final: regulation file present: $(Test-Path $reg)"
