# The port built and played from a clean folder, by the README's steps ("Building from scratch"), as a release: the repository's own files (those
# Git tracks, as they are now) are copied to work\clean build, beside them only the player's game folder and the SDK (as links); the code is
# generated, configured and built there, and that ac4.exe is played past the title menu: a save loaded, a menu, a mission, and F10.
# Nothing of the build the other tests use is read or changed.
#
#   powershell -File tools\run_tests.ps1 -CleanBuild        (this file is run by it; only when asked for: it builds everything, on all processors)
#   ... -Count   prints how many results it gives, and runs nothing
param([switch]$Count)
$Declared = 11
if ($Count) { $Declared; exit 0 }
$root = Split-Path $PSScriptRoot -Parent
$script:n = 0; $script:fails = 0
function Result([string]$name, [bool]$ok, [string]$why = '') { $script:n++; if ($ok) { "PASS  $name" } else { $script:fails++; "FAIL  $name$(if ($why) { " : $why" })" } }
$clean = "$root\work\clean build"; $links = "$clean\game", "$clean\sdk"
function Clear-Clean { foreach ($l in $links) { if (Test-Path $l) { [IO.Directory]::Delete($l) } }; if (Test-Path $clean) { Remove-Item $clean -Recurse -Force } }   # (the links first, alone: what they point to stays)
if (-not $env:NAV_COPY) { $env:NAV_COPY = 'clean' }
$env:NAV_LOG = "$env:USERPROFILE\ac4_clean_test.log"
$env:NAV_BUILD = "$clean\ac4\out\build\win-amd64-release"
. "$root\tools\ac4_pad.ps1"
try {
    Clear-Clean
    New-Item -ItemType Directory -Force $clean | Out-Null
    $files = @(& git -C $root -c core.quotepath=false ls-files)
    foreach ($f in $files) { $to = Join-Path $clean $f; $d = Split-Path $to -Parent; if (-not (Test-Path $d)) { New-Item -ItemType Directory -Force $d | Out-Null }; if (Test-Path "$root\$f") { Copy-Item -LiteralPath "$root\$f" $to } }
    $sdk = if ($env:REXSDK) { Split-Path (Split-Path $env:REXSDK -Parent) -Parent } else { (Get-Item "$root\..\..\sdk").FullName }
    New-Item -ItemType Junction -Path $links[0] -Target (Get-Item "$root\game").FullName | Out-Null
    New-Item -ItemType Junction -Path $links[1] -Target $sdk | Out-Null
    Remove-Item Env:REXSDK -ErrorAction SilentlyContinue   # (found in sdk\, as the README has it)
    Result 'the clean folder has the repository''s files, the game and the SDK, and nothing built' ($files.Count -gt 100 -and -not (Test-Path "$clean\ac4\out") -and -not (Test-Path "$clean\ac4\generated\default")) "$($files.Count) files"
    # The programs a step starts, with the time it took.
    function Build-Step([string]$name, [string]$cmd, [string]$dir, [string]$made) {
        $t = [Diagnostics.Stopwatch]::StartNew()
        $p = Start-Process cmd -PassThru -WindowStyle Hidden -WorkingDirectory $dir -RedirectStandardOutput "$clean\step.txt" -RedirectStandardError "$clean\step.err" -ArgumentList "/c $cmd"
        $null = $p.Handle; $p.WaitForExit()
        "  $name took $([math]::Round($t.Elapsed.TotalMinutes, 1)) min"
        $say = (@(Get-Content "$clean\step.txt", "$clean\step.err" -ErrorAction SilentlyContinue) + @(Get-Content "$clean\ac4\build_release.log" -ErrorAction SilentlyContinue | Select-String 'error')) | Select-Object -Last 3
        Result $name ($p.ExitCode -eq 0 -and (Test-Path "$clean\$made")) "exit code $($p.ExitCode): $($say -join ' | ')"
    }
    Build-Step 'the code is generated from the player''s default.xex' '..\sdk\rexglue-0.10.1\win-amd64\bin\rexglue.exe codegen ac4_manifest.toml' "$clean\ac4" 'ac4\generated\default'
    Build-Step 'tools\configure.bat release' 'tools\configure.bat release' $clean 'ac4\out\build\win-amd64-release\build.ninja'
    Build-Step 'tools\build.bat release' 'tools\build.bat release' $clean 'ac4\out\build\win-amd64-release\ac4.exe'
    if (Test-Path "$env:NAV_BUILD\ac4.exe") {
        $slot = @(Nav-PadsStart 1)[0]; $env:NAV_PAD = '1'
        & powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\menu_test.ps1" -Tag clean -KeepRunning -GameArgs "--log_file=$($env:NAV_LOG -replace '\\', '/'),--ac4_log_state=true,--ac4_log_mouse_menu=true,--ac4_test_pad=$slot" | Out-Null
        $p = Nav-Game; if ($p) { $null = $p.Handle }
        Result 'it is this build that runs' ($p -and $p.Path -eq "$(Test-Build $env:NAV_BUILD)\ac4.exe") "$(if ($p) { $p.Path })"
        Result 'START reaches the title menu' (Ac4-WaitLog 'title: scene state 8\b' 5)
        Result 'LOAD GAME reaches the mission menu' (Ac4-WaitLog 'buttons: .*(^|\s)BC2@' 20)
        Start-Sleep -Seconds 5   # (the mission menu takes no input for a few seconds after it appears)
        & powershell -NoProfile -ExecutionPolicy Bypass -File "$root\tools\seq.ps1" -Steps 'go 1118,605 3500' | Out-Null
        Result 'SYSTEM opens, with the port''s own rows' (Ac4-WaitLog 'buttons: .*(^|\s)2400@' 5)
        Nav-Keys 'backspace'; Start-Sleep -Milliseconds 2500
        for ($i = 0; $i -lt 8 -and (Get-Content $env:NAV_LOG | Select-String 'state: top=.* pane=(\S+)' | Select-Object -Last 1).Matches.Groups[1].Value -ne 'list'; $i++) { Nav-Keys 'left'; Start-Sleep -Milliseconds 700 }
        Start-Sleep -Seconds 1; Nav-Keys 'space'; $null = Ac4-WaitFocus @('2') 6; Start-Sleep -Milliseconds 500
        Nav-Keys 'left'; Start-Sleep -Seconds 1; Nav-Keys 'space'
        Result 'a mission starts' (Ac4-WaitLog 'picture: gameplay' 90) "highlight on $(Ac4-Focus)"
        Start-Sleep -Seconds 5
        $d = Nav-InputDir; Set-Content "$d\input.cmd.new" 'focus', 'key F10'; Move-Item "$d\input.cmd.new" "$d\input.cmd" -Force
        $code = if ($p -and $p.WaitForExit(15000)) { $p.ExitCode } else { 'still running after 15 s' }
        Result 'F10 quits it (exit code 0)' ("$code" -eq '0') "exit code: $code"
        Result 'nothing crashed' (-not (Select-String -LiteralPath $env:NAV_LOG -Pattern '\[ac4\] crash:|\[critical\]' -Quiet))
        Copy-Item $env:NAV_LOG "$root\work\clean_build.log"
    }
} finally { Nav-Stop; Nav-PadsStop; Start-Sleep -Milliseconds 500; if (-not $script:fails) { Clear-Clean } else { "(kept: $clean)" } }
if ($script:n -ne $Declared) { "this run gave $($script:n) results, but the script declares $Declared"; exit 1000 }
exit $script:fails
