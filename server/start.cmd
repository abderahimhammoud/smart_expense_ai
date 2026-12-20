@echo off
setlocal
cd /d "%~dp0"
set "ADB=%LOCALAPPDATA%\Android\sdk\platform-tools\adb.exe"
"%ADB%" reverse tcp:8787 tcp:8787
if errorlevel 1 (
  echo Connect one Android phone with USB debugging enabled.
  exit /b 1
)
powershell.exe -NoProfile -Command "$secret = Read-Host 'New OpenAI API key (hidden)' -AsSecureString; $env:OPENAI_API_KEY = [System.Net.NetworkCredential]::new('', $secret).Password; node .\coach.mjs; exit $LASTEXITCODE"
"%ADB%" reverse --remove tcp:8787
