@echo off
cd /d "%~dp0"
title Interview Room - local server

echo.
echo   Starting Interview Room...
echo.
echo   A browser window will open in a few seconds.
echo   Keep this window open while using it.
echo   Close this window to stop the server.
echo.

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0serve.ps1" -Port 8080

echo.
echo   Server stopped.
pause
