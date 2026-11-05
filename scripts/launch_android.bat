@echo off
setlocal EnableDelayedExpansion

REM ============================================================
REM  BattleShip Flutter - start the Android emulator and open the app.
REM
REM  Usage:
REM    scripts\launch_android.bat            start; skip install if already installed
REM    scripts\launch_android.bat reinstall  force reinstall from the latest APK
REM    scripts\launch_android.bat nopause    do not pause at the end (for calling from other scripts)
REM    Flags can be combined: launch_android.bat reinstall nopause
REM
REM  A full run log is written to build\launch_log.txt so you can inspect it
REM  even if the console window flashes by.
REM
REM  Edit the CONFIG section if SDK / AVD / package differ on this PC.
REM ============================================================

REM ---- CONFIG ----
set "ANDROID_SDK=D:\Android\android-sdk"
REM AVD 镜像临时存放在项目内的 avd/ 目录（不入库，程序完工可直接删）
set "ANDROID_AVD_HOME=%~dp0..\avd"
set "AVD_NAME=Qt_for_Android_VM"
set "PACKAGE=com.example.battleship.battleship_app"
set "APK=%~dp0..\build\app\outputs\flutter-apk\app-debug.apk"
set "ADB=%ANDROID_SDK%\platform-tools\adb.exe"
set "EMU=%ANDROID_SDK%\emulator\emulator.exe"
set "LOGFILE=%~dp0..\build\launch_log.txt"

REM ---- flags ----
set "REINSTALL="
set "NOPAUSE="
if /I "%~1"=="reinstall" set "REINSTALL=1"
if /I "%~1"=="nopause"   set "NOPAUSE=1"
if /I "%~2"=="reinstall" set "REINSTALL=1"
if /I "%~2"=="nopause"   set "NOPAUSE=1"

REM ---- prepare log ----
if not exist "%~dp0..\build" mkdir "%~dp0..\build"
echo. > "%LOGFILE%"

echo ============================================================
echo   BattleShip Flutter - launch emulator and open app
echo ============================================================
echo.

REM ---- 0. Tool check ----
if not exist "%ADB%" (
  call :tee "[ERROR] adb.exe not found: %ADB%"
  call :tee "        Edit ANDROID_SDK in the CONFIG section of this script."
  goto :fail
)
if not exist "%EMU%" (
  call :tee "[ERROR] emulator.exe not found: %EMU%"
  call :tee "        Install the Android SDK emulator from Android Studio SDK Manager."
  goto :fail
)

REM ---- 1. Is a device already connected? ----
call :find_device
if defined DEVICE (
  call :tee "[1/5] Emulator already online: !DEVICE!"
  goto :boot_loop
)

REM ---- 1b. Stale emulator process? Kill it so we get a clean cold start ----
tasklist /FI "IMAGENAME eq emulator.exe" 2>nul | findstr /I "emulator.exe" >nul
if not errorlevel 1 (
  call :tee "[1/5] Found a stale emulator process, restarting it for a clean launch ..."
  taskkill /F /IM emulator.exe >nul 2>&1
  ping -n 3 127.0.0.1 >nul
)

call :tee "[1/5] Starting emulator %AVD_NAME% ..."
call :tee "        (cold start can take 30-90s; the window will appear on the taskbar)"
call :start_emulator

REM ---- 2. Wait for adb (about 150s) ----
set "TRIES=0"
:wait_adb
call :find_device
if defined DEVICE goto :adb_ready
set /a TRIES+=1
if %TRIES% GEQ 50 goto :no_device
ping -n 3 127.0.0.1 >nul
goto :wait_adb

:no_device
call :tee "[ERROR] Timed out waiting for the emulator (150s)."
call :tee "        Open Android Studio > Device Manager and check the AVD '%AVD_NAME%'."
call :tee "        You can also start it manually, then run this script again."
goto :fail

:adb_ready
call :tee "[2/5] Device connected: !DEVICE!"

REM ---- 3. Wait for Android boot (about 180s) ----
set "TRIES=0"
:boot_loop
"%ADB%" shell getprop sys.boot_completed 2>nul | findstr /B "1" >nul
if not errorlevel 1 goto :boot_ready
set /a TRIES+=1
if %TRIES% GEQ 90 goto :boot_timeout
ping -n 3 127.0.0.1 >nul
goto :boot_loop

:boot_timeout
call :tee "[3/5] WARNING: boot wait timed out, still trying to launch the app ..."

:boot_ready
call :tee "[3/5] Android boot completed."

REM ---- 4. Install if needed ----
set "NEED_INSTALL="
"%ADB%" shell pm path %PACKAGE% 2>nul | findstr /C:"package:" >nul
if errorlevel 1 set "NEED_INSTALL=1"
if defined REINSTALL set "NEED_INSTALL=1"

if defined NEED_INSTALL (
  if not exist "%APK%" (
    call :tee "[ERROR] App is not installed and APK was not found: %APK%"
    call :tee "        Run first: flutter build apk --debug"
    goto :fail
  )
  call :do_install
  if errorlevel 1 goto :fail
) else (
  call :tee "[4/5] App already installed, skipping. Use the reinstall flag to force."
)
goto :launch_app

REM ---- 5. Cold start the app ----
:launch_app
"%ADB%" shell am force-stop %PACKAGE% >nul 2>&1
"%ADB%" shell am start -n %PACKAGE%/.MainActivity >nul 2>&1
if errorlevel 1 (
  call :tee "[5/5] am start failed, falling back to monkey launcher ..."
  "%ADB%" shell monkey -p %PACKAGE% -c android.intent.category.LAUNCHER 1 >nul 2>&1
)
if errorlevel 1 (
  call :tee "[ERROR] Failed to launch app. Check PACKAGE / MainActivity in the CONFIG section."
  goto :fail
)

call :tee "[5/5] BattleShip is open."
call :tee ""
call :tee "      The emulator window should be on the taskbar (Android Emulator)."
call :tee "      If you do not see it, click the taskbar icon or press Win+Tab."
call :tee ""
call :tee "      Tip: tap START PLACEMENT then RANDOM to fill all 9 ships;"
call :tee "      press and hold a ship on the board to drag it."
call :tee ""
call :tee "      Run log: %LOGFILE%"
call :tee ""
if not defined NOPAUSE pause
exit /b 0

:fail
call :tee ""
call :tee "Launch did not complete. See the messages above and the log file:"
call :tee "  %LOGFILE%"
call :tee ""
if not defined NOPAUSE pause
exit /b 1

REM ---- helpers ----
:start_emulator
REM `start` opens the emulator in its own window, detached from this script's
REM console, so it keeps running after a double-click (cmd /c) finishes.
start "" "%EMU%" -avd "%AVD_NAME%" -no-audio -gpu swiftshader_indirect -no-snapshot
goto :eof

:find_device
set "DEVICE="
for /f "tokens=1,2" %%a in ('"%ADB%" devices 2^>nul') do if "%%b"=="device" set "DEVICE=%%a"
goto :eof

:do_install
call :tee "[4/5] Installing APK ..."
set "TRY=0"
:install_retry
"%ADB%" install -r "%APK%"
if not errorlevel 1 exit /b 0
set /a TRY+=1
if %TRY% LSS 3 (
  call :tee "        install failed, retrying (%TRY%/3) ..."
  ping -n 3 127.0.0.1 >nul
  goto :install_retry
)
call :tee "[ERROR] APK install failed. Check free space and ADB authorization on the device."
exit /b 1

:tee
if "%~1"=="" (
  echo.
  echo. >> "%LOGFILE%"
) else (
  echo %~1
  echo %~1 >> "%LOGFILE%"
)
goto :eof
