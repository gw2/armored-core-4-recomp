# Crash trace for the test scripts: every line is written straight through to disk (write-through, flushed), so after a hard crash or
# reboot the last lines say what the scripts were doing. Log: work\crash_trace.log. Use:  . tools\trace.ps1;  Trace "text"
$script:TraceFile = "$(Split-Path $PSScriptRoot -Parent)\work\crash_trace.log"
function Trace([string]$msg) {
    try {
        $fs = New-Object IO.FileStream($script:TraceFile, [IO.FileMode]::Append, [IO.FileAccess]::Write, [IO.FileShare]::ReadWrite, 4096, [IO.FileOptions]::WriteThrough)
        $b = [Text.Encoding]::UTF8.GetBytes(("{0} [{1}] {2}`r`n" -f (Get-Date).ToString('yyyy-MM-dd HH:mm:ss.fff'), $PID, $msg))
        $fs.Write($b, 0, $b.Length); $fs.Flush($true); $fs.Dispose()
    } catch {}
}
# Which virtual-controller related devices and drivers are present right now (status of the things that can crash the machine).
function Trace-Devices([string]$why) {
    try {
        $d = Get-PnpDevice -ErrorAction SilentlyContinue | Where-Object { $_.FriendlyName -match 'vjoy|vigem|xbox|x360|game controller|virtual' -and $_.Present }
        $s = ($d | ForEach-Object { "{0}:{1}:{2}" -f $_.Status, $_.Class, $_.FriendlyName }) -join ' | '
        Trace "DEVICES ($why) [$($d.Count)] $s"
    } catch { Trace "DEVICES ($why) failed: $_" }
}
