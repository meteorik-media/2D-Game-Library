@echo off
setlocal
rem ===========================================================================
rem The Library -- export helper.
rem
rem   export.bat            release  (default)
rem   export.bat release
rem   export.bat dev        your own build (devtools, tests included)
rem   export.bat web        browser build (itch.io HTML5), checked for leaks
rem   export.bat zip        source zip of the tracked files
rem   export.bat all        release + dev + web + zip
rem
rem Steps: export -> check that no tests/tools leaked into a Release build.
rem Output goes to build\windows-release and build\windows-dev.
rem
rem Godot location: set the GODOT environment variable to your Godot 4.7.2
rem executable (default: "godot" on PATH), or put `set "GODOT=..."` in a git-ignored
rem export.local.bat next to this file. The _console.exe build is used so the
rem export log shows up here.
rem ===========================================================================
cd /d "%~dp0"

rem Optional, git-ignored: export.local.bat can set GODOT for this machine.
if exist "%~dp0export.local.bat" call "%~dp0export.local.bat"
if not defined GODOT set "GODOT=godot"
if not exist "%GODOT%" (
    where "%GODOT%" >nul 2>&1
    if errorlevel 1 (
        echo Godot not found: %GODOT%
        echo Set the GODOT environment variable to your Godot 4.7.2 executable.
        exit /b 1
    )
)

set "TARGET=%~1"
if "%TARGET%"=="" set "TARGET=release"

set VALID=0
for %%T in (release dev web zip all) do if /i "%TARGET%"=="%%T" set VALID=1
if "%VALID%"=="0" (
    echo Unknown target "%TARGET%". Use: release, dev, web, zip, all ^(default: release^)
    exit /b 1
)

rem Make sure the class cache / imports are fresh so the export sees everything.
echo == Refreshing project import
"%GODOT%" --headless --editor --quit --path "%~dp0" >nul 2>&1

set FAILED=0
if /i "%TARGET%"=="release" call :export "Windows Release" "build\windows-release\TheLibrary.exe" check
if /i "%TARGET%"=="dev"     call :export "Windows Dev" "build\windows-dev\TheLibraryDev.exe" nocheck
if /i "%TARGET%"=="web"     call :export "Web" "build\web\index.html" webcheck
if /i "%TARGET%"=="zip"     call :zip
if /i "%TARGET%"=="all" (
    call :export "Windows Release" "build\windows-release\TheLibrary.exe" check
    call :export "Windows Dev" "build\windows-dev\TheLibraryDev.exe" nocheck
    call :export "Web" "build\web\index.html" webcheck
    call :zip
)

echo.
if "%FAILED%"=="1" (
    echo == FINISHED WITH ERRORS -- scroll up
    exit /b 1
)
echo == All done. Builds are in the build\ folder.
exit /b 0


:export
rem %1 = preset name, %2 = output path, %3 = check | nocheck
echo.
echo == Exporting %~1 -^> %~2
if not exist "%~dp2" mkdir "%~dp2"
"%GODOT%" --headless --export-release %1 "%~2"
if errorlevel 1 (
    echo FAILED: %~1
    set FAILED=1
    exit /b 0
)
if not exist "%~2" (
    echo FAILED: %~1 -- Godot reported success but %~2 was not created
    set FAILED=1
    exit /b 0
)
if "%~3"=="webcheck" (
    python tools\check_export.py "%~dp2index.pck"
    if errorlevel 1 set FAILED=1
) else if "%~3"=="check" (
    python tools\check_export.py "%~2"
    if errorlevel 1 set FAILED=1
) else (
    python tools\check_export.py "%~2" --expect-dev
    if errorlevel 1 set FAILED=1
)
exit /b 0


:zip
echo.
echo == Packing the source zip
python tools\make_source_zip.py
if errorlevel 1 set FAILED=1
exit /b 0
