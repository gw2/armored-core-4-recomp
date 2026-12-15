# Launches the recompiled game, waits, screenshots its window at the given
# times (seconds after launch), then prints a summary of the log.
param([int[]]$ShotAt = @(40), [string]$Tag = 'boot', [switch]$KeepRunning, [string[]]$GameArgs = @())

$root = Split-Path $PSScriptRoot -Parent
$b = "$root\ac4\out\build\win-amd64-relwithdebinfo"
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System; using System.Runtime.InteropServices;
public class Win { [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
[DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware(); }
"@
[Win]::SetProcessDPIAware() | Out-Null
Get-Process ac4 -ErrorAction SilentlyContinue | Stop-Process -Force
Remove-Item "$root\ac4\run.log" -ErrorAction SilentlyContinue
$sp = @{ FilePath = "$b\ac4.exe"; WorkingDirectory = $b; PassThru = $true }
if ($GameArgs.Count) { $sp.ArgumentList = $GameArgs }
$p = Start-Process @sp
Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSScriptRoot\mute.ps1`"", '-Ids', $p.Id | Out-Null   # (no sound in tests)
$start = Get-Date
$n = 0
foreach ($t in $ShotAt) {
    $wait = $t - ((Get-Date) - $start).TotalSeconds
    if ($wait -gt 0) { $p | Wait-Process -Timeout ([int]$wait) -ErrorAction SilentlyContinue }
    if ($p.HasExited) { "EXITED code $($p.ExitCode) before shot at ${t}s"; break }
    $q = Get-Process -Id $p.Id
    [Win]::SetForegroundWindow($q.MainWindowHandle) | Out-Null
    Start-Sleep -Milliseconds 500
    $r = New-Object Win+RECT
    [Win]::GetWindowRect($q.MainWindowHandle, [ref]$r) | Out-Null
    $w = $r.R - $r.L; $h = $r.B - $r.T
    $bmp = New-Object Drawing.Bitmap $w, $h
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.CopyFromScreen($r.L, $r.T, 0, 0, $bmp.Size)
    $n++
    $out = "$root\work\$Tag$n.png"
    $bmp.Save($out); $g.Dispose(); $bmp.Dispose()
    "shot $n at ${t}s: window ${w}x${h} -> $out (cpu $([math]::Round($q.CPU,1))s, mem $([math]::Round($q.WorkingSet64/1MB)) MB)"
}
if (-not $KeepRunning) { Get-Process ac4 -ErrorAction SilentlyContinue | Stop-Process -Force }
$l = Get-Content "$root\ac4\run.log" -ErrorAction SilentlyContinue
"log lines: $($l.Count)"
$l | Where-Object { $_ -match '\[(warning|error|critical)\]' } |
    ForEach-Object { ($_ -replace '^\[[^\]]+\] ', '' -replace '\[t\d+\] ', '' -replace '0x[0-9a-fA-F]+', '0x..' -replace '\d+', 'N') } |
    ForEach-Object { $_.Substring(0, [math]::Min(140, $_.Length)) } |
    Group-Object | Sort-Object Count -Descending | Select-Object -First 20 Count, Name | Format-Table -AutoSize -Wrap
