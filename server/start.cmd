@echo off
setlocal
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File ".\background.ps1" start -USB %*
if errorlevel 1 pause
