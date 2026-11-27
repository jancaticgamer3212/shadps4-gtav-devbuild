@echo off
setlocal

rem Build script for the patched shadPS4 (v.0.21.0 + gtav-devbuild-fixes.patch).
rem Requirements:
rem   - Visual Studio 2022 Build Tools with the LLVM (clang-cl) component
rem   - CMake 3.25+ and Ninja in PATH (or set CMAKE / NINJA_DIR below)
rem Usage: build.bat [path-to-source]   (defaults to .\shadPS4)

set SRC=%~1
if "%SRC%"=="" set SRC=%~dp0shadPS4

if defined NINJA_DIR set PATH=%NINJA_DIR%;%PATH%
if not defined CMAKE set CMAKE=cmake

set VSDIR=C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools
set CLANG_CL=%VSDIR%\VC\Tools\Llvm\x64\bin\clang-cl.exe

call "%VSDIR%\VC\Auxiliary\Build\vcvars64.bat" || exit /b 1
if not exist "%CLANG_CL%" (
    echo clang-cl not found: %CLANG_CL%
    echo Install "C++ Clang tools for Windows" in the VS Build Tools installer.
    exit /b 2
)

"%CMAKE%" -G Ninja -B "%SRC%\build" -S "%SRC%" -DCMAKE_BUILD_TYPE=Release ^
    -DCMAKE_C_COMPILER="%CLANG_CL%" -DCMAKE_CXX_COMPILER="%CLANG_CL%" || exit /b 3
"%CMAKE%" --build "%SRC%\build" || exit /b 4

echo BUILD_OK: %SRC%\build\shadps4.exe