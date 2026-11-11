@echo off
set PATH=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer;%PATH%
call "C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Auxiliary\Build\vcvars64.bat" >nul
set PATH=C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Tools\Llvm\x64\bin;%PATH%
cd /d "C:\Users\GW2\Downloads\X360 decomp\ac4"
cmake --preset win-amd64-relwithdebinfo -DCMAKE_PREFIX_PATH="C:/Users/GW2/Downloads/X360 decomp/sdk/rexglue-0.10.1/win-amd64" || exit /b 1
