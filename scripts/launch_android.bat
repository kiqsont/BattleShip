@echo off
setlocal EnableDelayedExpansion

REM ============================================================
REM  BattleShip Flutter - start the Android emulator and open the app.
REM
REM  Usage:
REM    scripts\launch_android.bat                 start; skip install if already installed
REM    scripts\launch_android.bat reinstall      force reinstall from the latest APK
REM    scripts\launch_android.bat nopause        do not pause at the end
REM    Flags can be combined: launch_android.bat reinstall nopause
REM
REM  Edit the CONFIG section if SDK / AVD / package differ on this PC.
REM ============================================================

REM ---- CONFIG ----
set "ANDROID_SDK=D:\Android\android-sdk"
set "AVD_NAME=Qt_for_Android_VM"
set "PACKAGE=com.example.battleship.battleship_app"
set "APK=%~dp0..\build\app\outputs\flutter-apk\app-debug.apk"
set "ADB=%ANDROID_SDK%\platform-tools\adb.exe"
set "EMU=%ANDROID_SDK%\emulator\emulator.exe"

set "REINSTALL="
set "NOPAUSE="
if /I "%~1"=="reinstall" set "REINSTALL=1"
if /I "%~1"=="nopause"   set "NOPAUSE=1"
if /I "%~2"=="reinstall" set "REINSTALL=1"
if /I "%~2"=="nopause"   set "NOPAUSE=1"

echo ============================================================
echo   BattleShip Flutter - launch emulator and open app
echo ============================================================
echo(

REM ---- 0. Tool check ----
if not exist "%ADB%" (
  echo [ERROR] adb.exe not found: %ADB%
  echo         Edit ANDROID_SDK in the CONFIG section.
  goto :fail
)
if not exist "%EMU%" (
  echo [ERROR] emulator.exe not found: %EMU%
  goto :fail
)

REM ---- 1. Device already online? ----
set "DEVICE="
for /f "tokens=1,2" %%a in ('"%ADB%" devices') do if "%%b"=="device" set "DEVICE=%%a"
if defined DEVICE (
  echo [1/5] Emulator already online: !DEVICE!
  echo [2/5] Device connected: !DEVICE!
  goto :wait_boot
)
tasklist /FI "IMAGENAME eq emulator.exe" 2>nul | findstr /I "emulator.exe" >nul
if not errorlevel 1 (
  echo [1/5] Emulator process is running, waiting for adb ...
) else (
  echo [1/5] Starting emulator %AVD_NAME% ...
  start "" "%EMU%" -avd "%AVD_NAME%"
)

REM ---- 2. Wait for adb (about 120s) ----
set "TRIES=0"
:wait_adb
set "DEVICE="
for /f "tokens=1,2" %%a in ('"%ADB%" devices') do if "%%b"=="device" set "DEVICE=%%a"
if defined DEVICE goto :adb_ready
set /a TRIES+=1
if %TRIES% GEQ 60 goto :no_device
ping -n 3 127.0.0.1 >nul
goto :wait_adb

:no_device
echo [ERROR] Timed out waiting for the emulator (120s). Check the AVD in Device Manager.
goto :fail

:adb_ready
echo [2/5] Device connected: !DEVICE!
goto :wait_boot

REM ---- 3. Wait for Android boot (about 180s) ----
:wait_boot
set "TRIES=0"
:boot_loop
"%ADB%" shell getprop sys.boot_completed 2>nul | findstr /B "1" >nul
if not errorlevel 1 goto :boot_ready
set /a TRIES+=1
if %TRIES% GEQ 90 goto :boot_timeout
ping -n 3 127.0.0.1 >nul
goto :boot_loop

:boot_timeout
echo [3/5] WARNING: boot wait timed out, still trying to launch the app ...
goto :install

:boot_ready
echo [3/5] Android boot completed.

REM ---- 4. Install if needed ----
:install
set "NEED_INSTALL="
"%ADB%" shell pm path %PACKAGE% 2>nul | findstr /C:"package:" >nul
if errorlevel 1 set "NEED_INSTALL=1"
if defined REINSTALL set "NEED_INSTALL=1"

if defined NEED_INSTALL (
  if not exist "%APK%" (
    echo [ERROR] App is not installed and APK was not found: %APK%
    echo         Run first: flutter build apk --debug
    goto :fail
  )
  echo [4/5] Installing APK ...
  "%ADB%" install -r "%APK%"
  if errorlevel 1 (
    echo [ERROR] APK install failed. Check free space and USB debugging authorization.
    goto :fail
  )
) else (
  echo [4/5] App already installed, skipping. Use the reinstall flag to force.
)

REM ---- 5. Cold start the app ----
"%ADB%" shell am force-stop %PACKAGE% >nul 2>&1
"%ADB%" shell monkey -p %PACKAGE% -c android.intent.category.LAUNCHER 1 >nul 2>&1
if errorlevel 1 (
  echo [ERROR] Failed to launch app. Check PACKAGE in the CONFIG section.
  goto :fail
)

REM Best effort: bring the emulator window to the foreground. Failure is harmless.
powershell -NoProfile -ExecutionPolicy Bypass -Command "$p = Get-Process | Where-Object { $_.MainWindowTitle -like '*Android Emulator*' -and $_.MainWindowHandle -ne 0 } | Select-Object -First 1; if ($p) { (New-Object -ComObject WScript.Shell).AppActivate($p.Id) | Out-Null }" >nul 2>&1

echo [5/5] BattleShip is open.
echo(
echo Tip: tap START PLACEMENT then RANDOM to fill all 9 ships; press and hold a ship on the board to drag it.
echo(
if not defined NOPAUSE pause
exit /b 0

:fail
echo(
echo Launch did not complete. See the messages above.
echo(
if not defined NOPAUSE pause
exit /b 1
