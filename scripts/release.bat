@echo off
rem Double-click entry: publish the single-file exe to GitHub Release.
rem Requires GITHUB_TOKEN in the environment (Personal Access Token with repo scope).
setlocal
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0release.ps1" %*
if errorlevel 1 (
  echo.
  echo Release failed. See the messages above.
  pause
  exit /b 1
)
echo.
pause
