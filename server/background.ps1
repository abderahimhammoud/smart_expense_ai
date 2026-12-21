param(
    [ValidateSet('start','status','stop')] [string]$Action = 'start',
    [switch]$USB,
    [switch]$AI
)
$ErrorActionPreference = 'Stop'
$node = (Get-Command node.exe).Source
$api = Join-Path $PSScriptRoot 'api.mjs'
$bridge = Join-Path $PSScriptRoot 'local.mjs'
$port = if ($env:PORT) { [int]$env:PORT } else { 8080 }
$url = "http://127.0.0.1:$port/health"

function Get-FinFloussiProcess([string]$ScriptPath) {
    $command = '"' + $ScriptPath + '"'
    Get-CimInstance Win32_Process -Filter "Name='node.exe'" |
        Where-Object { $_.CommandLine -and $_.CommandLine.Contains($command) }
}

function Test-FinFloussiApi {
    try { return (Invoke-RestMethod -Uri $url -TimeoutSec 2).ok -eq $true }
    catch { return $false }
}

function Start-FinFloussiNode([string]$ScriptPath, [string]$Arguments, [string]$Name) {
    $log = Join-Path $PSScriptRoot "$Name.log"
    $errors = Join-Path $PSScriptRoot "$Name.error.log"
    Start-Process -FilePath $node -ArgumentList ('"' + $ScriptPath + '" ' + $Arguments) -WorkingDirectory $PSScriptRoot -WindowStyle Hidden -RedirectStandardOutput $log -RedirectStandardError $errors -PassThru
}

$apiProcess = Get-FinFloussiProcess $api
$usbProcess = Get-FinFloussiProcess $bridge
if ($Action -eq 'stop') {
    foreach ($item in @($usbProcess, $apiProcess)) {
        if ($item) { Stop-Process -Id $item.ProcessId -ErrorAction Stop }
    }
    Write-Host 'FinFloussi background processes stopped.'
    exit 0
}
if ($Action -eq 'status') {
    if ($usbProcess) { Write-Host 'USB helper running.' }
    if (Test-FinFloussiApi) { Write-Host "API online at $url"; exit 0 }
    Write-Host "API offline at $url"
    exit 1
}
if (!$apiProcess) {
    if (Test-FinFloussiApi) { throw "Another server is already using $url" }
    $originalKey = $env:OPENAI_API_KEY
    try {
        if ($AI) {
            $secret = Read-Host 'OpenAI API key' -AsSecureString
            $env:OPENAI_API_KEY = [System.Net.NetworkCredential]::new('', $secret).Password
        }
        $env:API_HOST = '127.0.0.1'
        $process = Start-FinFloussiNode $api '' 'api'
    } finally { $env:OPENAI_API_KEY = $originalKey }
    for ($i = 0; $i -lt 20; $i++) {
        Start-Sleep -Milliseconds 250
        if ($process.HasExited) { throw 'API startup failed. Check api.error.log.' }
        if (Test-FinFloussiApi) { break }
    }
} elseif ($AI) {
    throw 'Stop the running API before changing its AI key.'
}
if (!(Test-FinFloussiApi)) { throw "API unavailable at $url. Check api.error.log." }
Write-Host "FinFloussi API online at $url"
if ($USB -and !$usbProcess) {
    $env:OPENAI_API_KEY = $null
    $env:CLOUD_PASSWORD = $null
    $null = Start-FinFloussiNode $bridge "$port" 'usb'
    Write-Host 'Separate USB helper started.'
}
