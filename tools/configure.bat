@echo off
rem Usage: tools\configure.bat [release]   (default: Armored Core 4, the RelWithDebInfo build)
rem Needs Visual Studio 2022 (C++ workload, Clang compiler and LLVM tools) and ReXGlue SDK 0.10.1 in sdk\, or set REXSDK.
setlocal
set "ROOT=%~dp0.."
set "PROJ=ac4"
set "PRESET=win-amd64-relwithdebinfo"
set "LOG=configure.log"
if /i "%~1"=="release" set "PRESET=win-amd64-release"
if /i "%~1"=="release" set "LOG=configure_release.log"
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if not exist "%VSWHERE%" echo Visual Studio 2022 was not found. & exit /b 1
for /f "usebackq delims=" %%i in (`"%VSWHERE%" -latest -products * -property installationPath`) do set "VS=%%i"
if not defined VS echo Visual Studio 2022 was not found. & exit /b 1
set "PATH=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer;%PATH%"
call "%VS%\VC\Auxiliary\Build\vcvars64.bat" >nul
set "PATH=%VS%\VC\Tools\Llvm\x64\bin;%PATH%"
cd /d "%ROOT%\%PROJ%" || exit /b 1
if not defined REXSDK set "REXSDK=%CD%\..\sdk\rexglue-0.10.1\win-amd64"
if not exist "%REXSDK%" echo ReXGlue SDK not found at "%REXSDK%". & exit /b 1
cmake --preset %PRESET% -DCMAKE_PREFIX_PATH="%REXSDK:\=/%"
exit /b %ERRORLEVEL%
