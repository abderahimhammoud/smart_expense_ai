@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0wifi.ps1" %*
exit /b %errorlevel%
