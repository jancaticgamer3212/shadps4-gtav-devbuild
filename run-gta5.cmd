@echo off
rem Launch the GTA V dev build. Pass the .elf path, or let it read it from
rem %APPDATA%\shadPS4\mounts.txt (written by setup-mounts.cmd).
setlocal EnableExtensions EnableDelayedExpansion
cd /d "%~dp0"

set "EXE=%~dp0shadPS4.exe"
set "MOUNTS=%APPDATA%\shadPS4\mounts.txt"
set "ELF=%~1"
if not "%ELF%"=="" goto check

if not exist "%MOUNTS%" goto nomount

set "SRC="
for /f "usebackq delims=" %%L in (`findstr /v /b "#" "%MOUNTS%" 2^>nul`) do (
    set "LINE=%%L"
    if not "!LINE!"=="" (
        set "LINE=!LINE: -> =|!"
        for /f "tokens=1 delims=|" %%S in ("!LINE!") do set "SRC=%%S"
        if not "!SRC!"=="" goto mounted
    )
)
goto nomount

:mounted
set "SRC=!SRC:/=\!"
if "!SRC:~-1!"=="\" set "SRC=!SRC:~0,-1!"
set "ELF=!SRC!\gta5\build\dev_ng\game_orbis_release.elf"

:check
if not exist "%EXE%" goto noexe
if not exist "%ELF%" goto badelf
"%EXE%" --game "%ELF%"
exit /b %ERRORLEVEL%

:nomount
echo No mount found in %MOUNTS% and no ELF given.
echo Run setup-mounts.cmd ^<folder that contains gta5^> first, or:
echo   run-gta5.cmd "D:\gta5\build\dev_ng\game_orbis_release.elf"
exit /b 1

:badelf
echo ELF not found: %ELF%
echo The mount in %MOUNTS% points at the wrong folder, or the game moved.
echo Re-run setup-mounts.cmd ^<folder that contains gta5^>.
exit /b 1

:noexe
echo shadPS4.exe not found next to this script: %EXE%
exit /b 1