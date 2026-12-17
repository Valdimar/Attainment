@echo off
rem Builds libs\_attainment.dll with MSYS2's 32-bit MinGW (pacman -S mingw-w64-i686-gcc in "MSYS2 MINGW32").
rem Unload the addon first (//lua unload attainment): the game locks a loaded DLL.
setlocal
if "%MSYS2_ROOT%"=="" set MSYS2_ROOT=C:\msys64
if not exist "%MSYS2_ROOT%\usr\bin\bash.exe" (
    echo MSYS2 not found at %MSYS2_ROOT%. Install it from https://www.msys2.org/ or set MSYS2_ROOT.
    pause
    exit /b 1
)
set MSYSTEM=MINGW32
set CHERE_INVOKING=1
pushd "%~dp0"
"%MSYS2_ROOT%\usr\bin\bash.exe" -lc "sh ./build.sh"
popd
pause
