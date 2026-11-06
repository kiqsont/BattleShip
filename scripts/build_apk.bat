@echo off
setlocal EnableDelayedExpansion

REM ============================================================
REM  BattleShip Flutter - build ONE installable APK.
REM
REM  Usage (double-click, or run from a terminal):
REM    scripts\build_apk.bat                 release APK (default)
REM    scripts\build_apk.bat debug          debug APK
REM    scripts\build_apk.bat release        release APK
REM    scripts\build_apk.bat nopause        do not pause at the end
REM    Flags can be combined: build_apk.bat debug nopause
REM
REM  Output: dist\BattleShip-v<version>-<mode>.apk
REM          (a copy; Flutter's original stays in build\app\outputs\flutter-apk\)
REM  Log:    build\build_apk_log.txt
REM
REM  NOTE: android\app\build.gradle.kts currently signs release builds with
REM  the debug keystore. The APK installs fine on a phone / emulator, but for
REM  store publishing create your own keystore + android\key.properties.
REM
REM  Edit the CONFIG section if the SDK paths differ on this PC.
REM ============================================================

REM ---- CONFIG ----
set "FLUTTER_SDK=D:\env\flutter"
set "ANDROID_SDK=D:\Android\android-sdk"
set "PUB_HOSTED_URL=https://pub.flutter-io.cn"
set "FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn"
REM %%~fi resolves scripts\.. into a clean absolute project path.
for %%i in ("%~dp0..") do set "ROOT=%%~fi"
set "LOGFILE=%ROOT%\build\build_apk_log.txt"
set "DIST=%ROOT%\dist"
set "PACKAGE=com.example.battleship.battleship_app"

REM ---- flags ----
set "MODE=release"
set "NOPAUSE="
if "%~1"=="" goto :flags_done
for %%a in (%*) do (
  if /I "%%~a"=="debug"   set "MODE=debug"
  if /I "%%~a"=="release" set "MODE=release"
  if /I "%%~a"=="nopause" set "NOPAUSE=1"
)
:flags_done

if not exist "%ROOT%\build" mkdir "%ROOT%\build"
echo. > "%LOGFILE%"

echo ============================================================
echo   BattleShip Flutter - APK build
echo ============================================================
echo.

REM ---- 0. Locate Flutter ----
set "FLUTTER_CMD="
if exist "%FLUTTER_SDK%\bin\flutter.bat" (
  set FLUTTER_CMD="%FLUTTER_SDK%\bin\flutter.bat"
) else (
  where flutter >nul 2>&1
  if not errorlevel 1 set "FLUTTER_CMD=flutter"
)
if not defined FLUTTER_CMD goto :no_flutter

REM ---- 1. Environment ----
if not defined ANDROID_HOME set "ANDROID_HOME=%ANDROID_SDK%"
if not defined ANDROID_SDK_ROOT set "ANDROID_SDK_ROOT=%ANDROID_SDK%"
call :tee "[1/4] Mode: %MODE%    Pub mirror: %PUB_HOSTED_URL%"

REM ---- 2. Version & paths ----
set "RAWVER="
for /f "tokens=2" %%i in ('findstr /B /C:"version:" "%ROOT%\pubspec.yaml"') do set "RAWVER=%%i"
if not defined RAWVER set "RAWVER=1.0.0+1"
set "VER=%RAWVER:+=-%"
set "SRCAPK=%ROOT%\build\app\outputs\flutter-apk\app-%MODE%.apk"
set "OUTAPK=%DIST%\BattleShip-v%VER%-%MODE%.apk"
call :tee "[2/4] Version: %RAWVER%    Package: %PACKAGE%"

REM ---- 3. Build ----
if exist "%SRCAPK%" del /q "%SRCAPK%" >nul 2>&1
call :tee "[3/4] Building: flutter build apk --%MODE%"
call :tee "        First run can take a few minutes; Gradle output is below."
call :tee ""
echo [build] %DATE% %TIME% >> "%LOGFILE%"
call %FLUTTER_CMD% build apk --%MODE%
if errorlevel 1 goto :build_failed
goto :build_ok

:build_failed
call :tee ""
call :tee "[ERROR] flutter build failed. Read the Gradle output above."
goto :fail

:build_ok
if not exist "%SRCAPK%" goto :no_apk
goto :has_apk

:no_apk
call :tee "[ERROR] Build reported success but APK is missing: %SRCAPK%"
goto :fail

REM ---- 4. Copy & report ----
:has_apk
if not exist "%DIST%" mkdir "%DIST%"
copy /y "%SRCAPK%" "%OUTAPK%" >nul
if errorlevel 1 goto :copy_failed
goto :copied

:copy_failed
call :tee "[ERROR] Failed to copy APK to %OUTAPK%"
goto :fail

:copied
set "SIZE=0"
for %%F in ("%OUTAPK%") do set "SIZE=%%~zF"
call :tee "[4/4] APK ready."
call :tee ""
call :tee "      File    : %OUTAPK%"
call :tee "      Size    : !SIZE! bytes"
call :tee "      Version : %RAWVER%"
call :tee "      Package : %PACKAGE%"
call :tee "      Mode    : %MODE%"
call :tee ""
call :tee "      Install : adb install -r dist\BattleShip-v%VER%-%MODE%.apk"
call :tee "      Log     : %LOGFILE%"
call :tee ""
call :tee "      For store publishing, replace the debug signing config in"
call :tee "      android\app\build.gradle.kts with your own keystore."
call :tee ""
if not defined NOPAUSE pause
exit /b 0

:no_flutter
call :tee "[ERROR] Flutter SDK not found: %FLUTTER_SDK%\bin\flutter.bat"
call :tee "        Edit FLUTTER_SDK in the CONFIG section of this script."
goto :fail

:fail
call :tee ""
call :tee "Build did not complete. See the messages above and the log:"
call :tee "  %LOGFILE%"
call :tee ""
if not defined NOPAUSE pause
exit /b 1

REM ---- helpers ----
:tee
if "%~1"=="" (
  echo.
  echo. >> "%LOGFILE%"
) else (
  echo %~1
  echo %~1 >> "%LOGFILE%"
)
goto :eof
