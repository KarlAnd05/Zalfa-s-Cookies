@echo off
rem One-time setup so your phone (on the same Wi-Fi) can open the shop.
rem Windows asks for administrator permission. To undo: phone-setup.bat remove
net session >nul 2>&1
if errorlevel 1 (
  powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -ArgumentList '%USERDOMAIN%\%USERNAME% %~1' -Verb RunAs"
  exit /b
)
if /i "%~2"=="remove" (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0phone-setup.ps1" -port 8765 -user "%~1" -remove
) else (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0phone-setup.ps1" -port 8765 -user "%~1"
)
pause
