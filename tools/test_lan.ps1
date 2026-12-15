# Test LAN: a virtual network adapter (Windows' own "Microsoft KM-TEST Loopback Adapter", driver netloop.inf) named "AC Test LAN"
# with two addresses, 10.250.0.1 and 10.250.0.2 (/24), so two copies of a game on one PC each have their own LAN address and find
# each other by a real SYSTEM LINK broadcast, the way two PCs on one LAN do. No gateway: nothing else on the PC uses it.
#
#   powershell -ExecutionPolicy Bypass -File tools\test_lan.ps1          add it (asks for administrator rights once: one UAC prompt)
#   powershell -ExecutionPolicy Bypass -File tools\test_lan.ps1 -Check   say whether it is there (no rights needed)
#
# Adding it twice does nothing the second time. To take it away: Device Manager > Network adapters > Microsoft KM-TEST Loopback
# Adapter > Uninstall device.
param([switch]$Check, [string]$Log = "")

$Name = "AC Test LAN"
$Ips = @("10.250.0.1", "10.250.0.2")

function Find-Lan { Get-NetAdapter -IncludeHidden -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceDescription -like "*KM-TEST Loopback*" } | Select-Object -First 1 }

function Show-State {
  $a = Find-Lan
  if (-not $a) { "test LAN: not there"; return $false }
  $have = @(Get-NetIPAddress -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | ForEach-Object IPAddress)
  "test LAN: adapter '$($a.Name)' ($($a.InterfaceDescription)), status $($a.Status), addresses $($have -join ', ')"
  return (@($Ips | Where-Object { $have -notcontains $_ }).Count -eq 0 -and $a.Status -eq "Up")
}

if ($Check) { $ok = Show-State; exit ([int](-not $ok)) }

$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) {
  # Run this same script again with administrator rights (the one UAC prompt) and show what it wrote.
  $log = Join-Path $env:TEMP "test_lan.log"
  Remove-Item $log -ErrorAction SilentlyContinue
  $p = Start-Process powershell -Verb RunAs -Wait -PassThru -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Log `"$log`""
  if (Test-Path $log) { Get-Content $log }
  $ok = Show-State
  exit ([int](-not $ok))
}

function Say($t) { $t; if ($Log) { Add-Content -Path $Log -Value $t } }

try {
  if (-not (Find-Lan)) {
    Say "adding the Microsoft KM-TEST Loopback Adapter"
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class TestLan {
  [StructLayout(LayoutKind.Sequential)] public struct SP_DEVINFO_DATA { public int cbSize; public Guid ClassGuid; public int DevInst; public IntPtr Reserved; }
  [DllImport("setupapi.dll", SetLastError = true)] static extern IntPtr SetupDiCreateDeviceInfoList(ref Guid g, IntPtr hwnd);
  [DllImport("setupapi.dll", SetLastError = true, CharSet = CharSet.Unicode)] static extern bool SetupDiCreateDeviceInfoW(IntPtr set, string name, ref Guid g, string desc, IntPtr hwnd, int flags, ref SP_DEVINFO_DATA d);
  [DllImport("setupapi.dll", SetLastError = true)] static extern bool SetupDiSetDeviceRegistryPropertyW(IntPtr set, ref SP_DEVINFO_DATA d, int prop, byte[] buf, int size);
  [DllImport("setupapi.dll", SetLastError = true)] static extern bool SetupDiCallClassInstaller(int fn, IntPtr set, ref SP_DEVINFO_DATA d);
  [DllImport("setupapi.dll", SetLastError = true)] static extern bool SetupDiDestroyDeviceInfoList(IntPtr set);
  [DllImport("newdev.dll", SetLastError = true, CharSet = CharSet.Unicode)] static extern bool UpdateDriverForPlugAndPlayDevicesW(IntPtr hwnd, string id, string inf, int flags, out bool reboot);
  public static string Add(string inf) {
    Guid net = new Guid("4d36e972-e325-11ce-bfc1-08002be10318");
    IntPtr set = SetupDiCreateDeviceInfoList(ref net, IntPtr.Zero);
    if (set == new IntPtr(-1)) return "SetupDiCreateDeviceInfoList failed " + Marshal.GetLastWin32Error();
    try {
      SP_DEVINFO_DATA d = new SP_DEVINFO_DATA(); d.cbSize = Marshal.SizeOf(typeof(SP_DEVINFO_DATA));
      if (!SetupDiCreateDeviceInfoW(set, "Net", ref net, null, IntPtr.Zero, 1, ref d)) return "SetupDiCreateDeviceInfo failed " + Marshal.GetLastWin32Error();
      byte[] id = System.Text.Encoding.Unicode.GetBytes("*MSLOOP\0\0");
      if (!SetupDiSetDeviceRegistryPropertyW(set, ref d, 1, id, id.Length)) return "SetupDiSetDeviceRegistryProperty failed " + Marshal.GetLastWin32Error();
      if (!SetupDiCallClassInstaller(0x19, set, ref d)) return "DIF_REGISTERDEVICE failed " + Marshal.GetLastWin32Error();
    } finally { SetupDiDestroyDeviceInfoList(set); }
    bool reboot;
    if (!UpdateDriverForPlugAndPlayDevicesW(IntPtr.Zero, "*MSLOOP", inf, 1, out reboot)) return "UpdateDriverForPlugAndPlayDevices failed " + Marshal.GetLastWin32Error();
    return reboot ? "added (Windows asks for a restart)" : "added";
  }
}
"@
    Say ([TestLan]::Add("$env:windir\INF\netloop.inf"))
    for ($i = 0; $i -lt 30 -and -not (Find-Lan); $i++) { Start-Sleep -Milliseconds 500 }
  }
  $a = Find-Lan
  if (-not $a) { Say "the adapter did not appear"; exit 1 }
  if ($a.Name -ne $Name) { Rename-NetAdapter -Name $a.Name -NewName $Name; $a = Find-Lan }
  Set-NetIPInterface -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -Dhcp Disabled -InterfaceMetric 9999 -ErrorAction SilentlyContinue
  $have = @(Get-NetIPAddress -InterfaceIndex $a.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue)
  $have | Where-Object { $Ips -notcontains $_.IPAddress } | Remove-NetIPAddress -Confirm:$false -ErrorAction SilentlyContinue
  $first = $true
  foreach ($ip in $Ips) {
    if (-not ($have | Where-Object IPAddress -eq $ip)) {
      New-NetIPAddress -InterfaceIndex $a.ifIndex -IPAddress $ip -PrefixLength 24 -SkipAsSource (-not $first) | Out-Null
      Say "address $ip added"
    }
    $first = $false
  }
  Say (Show-State | Select-Object -First 1)
} catch { Say "failed: $_"; exit 1 }
