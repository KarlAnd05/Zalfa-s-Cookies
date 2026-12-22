@echo off
rem Double-click to run Zalfa's Cookies on http://localhost:8765 and open it in your browser.
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0serve.ps1" -port 8765 -open
pause
