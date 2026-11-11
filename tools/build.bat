@echo off
set PATH=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer;%PATH%
call "C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Auxiliary\Build\vcvars64.bat" >nul
set PATH=C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Tools\Llvm\x64\bin;%PATH%
cd /d "C:\Users\GW2\Downloads\X360 decomp\ac4"
cmake --build out\build\win-amd64-relwithdebinfo > build.log 2>&1
exit /b %ERRORLEVEL%
