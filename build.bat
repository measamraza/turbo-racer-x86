@echo off
setlocal
cd /d "%~dp0"

if "%IRVINE_DIR%"=="" set "IRVINE_DIR=D:\Irvine"
if "%VS_VCVARS%"=="" set "VS_VCVARS=D:\VS2022\VC\Auxiliary\Build\vcvars32.bat"

if not exist "%VS_VCVARS%" (
    echo Visual Studio vcvars32.bat not found at "%VS_VCVARS%".
    echo Set VS_VCVARS to your Visual Studio 32-bit build environment script and retry.
    exit /b 1
)

if not exist "%IRVINE_DIR%\Irvine32.inc" (
    echo Irvine32 library not found at "%IRVINE_DIR%".
    echo Set IRVINE_DIR to your Irvine32 folder and retry.
    exit /b 1
)

call "%VS_VCVARS%" >nul 2>&1
if errorlevel 1 (
    echo Failed to initialize Visual Studio x86 build environment.
    exit /b 1
)

ml /c /coff /nologo /I"%IRVINE_DIR%" /Fo"turbo_racer.obj" "src\turbo_racer.asm"
if errorlevel 1 (
    echo Assembly failed.
    exit /b 1
)

link /NOLOGO /SUBSYSTEM:CONSOLE /LIBPATH:"%IRVINE_DIR%" turbo_racer.obj irvine32.lib kernel32.lib user32.lib /OUT:turbo_racer.exe
if errorlevel 1 (
    echo Linking failed.
    exit /b 1
)

echo Build succeeded: %~dp0turbo_racer.exe
exit /b 0
