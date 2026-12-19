param([string]$Address, [switch]$Build, [switch]$DemoPayments, [switch]$ResetPassword)
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot)
if ($ResetPassword) {
    $email = Read-Host 'Existing account email'
    $password = Read-Host 'New password (12 to 256 characters)' -AsSecureString
    $env:CLOUD_PASSWORD = [System.Net.NetworkCredential]::new('', $password).Password
    try { node server/cloud.mjs reset-password $email }
    finally { Remove-Item Env:CLOUD_PASSWORD -ErrorAction SilentlyContinue }
    if (!$LASTEXITCODE) { Write-Host 'Password changed. Sign in again.' }
    exit $LASTEXITCODE
}
if (!$Address) {
    $Address = (Get-NetIPConfiguration -InterfaceAlias WiFi).IPv4Address.IPAddress
}
node server/lan.mjs $Address --prepare
if ($LASTEXITCODE) { exit $LASTEXITCODE }
if ($Build) {
    flutter build apk --debug --no-pub --dart-define-from-file=server/.lan/app.json
    exit $LASTEXITCODE
}
if (!(Test-Path 'server/finfloussi.sqlite') -or
    (Read-Host 'Create a new account? [y/N]') -eq 'y') {
    $email = Read-Host 'Account email'
    $action = if ((Read-Host 'Enable Premium? [y/N]') -eq 'y') { 'create' } else { 'create-free' }
    $password = Read-Host 'New password (12 to 256 characters)' -AsSecureString
    $env:CLOUD_PASSWORD = [System.Net.NetworkCredential]::new('', $password).Password
    try { node server/cloud.mjs $action $email }
    finally { Remove-Item Env:CLOUD_PASSWORD -ErrorAction SilentlyContinue }
    if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
if (!$env:OPENAI_API_KEY) {
    $secret = Read-Host 'OpenAI API key (Enter to skip online coach)' -AsSecureString
    $env:OPENAI_API_KEY = [System.Net.NetworkCredential]::new('', $secret).Password
}
if ($DemoPayments) { node server/lan.mjs $Address --demo-payments }
else { node server/lan.mjs $Address }
