param([switch]$Submission)
# Local test builds only. Keep the signing settings scoped to this script.
$keys = @('JAVA_HOME', 'FINFLOUSSI_APPLICATION_ID', 'FINFLOUSSI_KEY_ALIAS',
    'FINFLOUSSI_STORE_FILE', 'FINFLOUSSI_STORE_PASSWORD', 'FINFLOUSSI_KEY_PASSWORD')
$previous = @{}
foreach ($key in $keys) { $previous[$key] = [Environment]::GetEnvironmentVariable($key) }

Push-Location (Join-Path $PSScriptRoot '..')
try {
    $ErrorActionPreference = 'Stop'
    if (!$env:JAVA_HOME) {
        $env:JAVA_HOME = Join-Path $env:ProgramFiles 'Android\Android Studio\jbr'
    }
    $env:FINFLOUSSI_APPLICATION_ID = 'com.finfloussi.localtest'
    $env:FINFLOUSSI_KEY_ALIAS = 'finfloussi-local-test'
    $dir = Join-Path $env:LOCALAPPDATA 'FinFloussi\localtest'
    [void][IO.Directory]::CreateDirectory($dir)
    $env:FINFLOUSSI_STORE_FILE = Join-Path $dir 'localtest.p12'
    $secretFile = Join-Path $dir 'localtest.dpapi'
    if (!(Test-Path -LiteralPath $secretFile)) {
        if (Test-Path -LiteralPath $env:FINFLOUSSI_STORE_FILE) {throw 'Existing test key found without stored password'}
        $bytes = New-Object byte[] 32
        [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
        $secret = ConvertTo-SecureString ([Convert]::ToBase64String($bytes)) -AsPlainText -Force
        ConvertFrom-SecureString $secret | Out-File -FilePath $secretFile -NoClobber -Encoding ascii
    }
    $protected = Get-Content -LiteralPath $secretFile | ConvertTo-SecureString
    $env:FINFLOUSSI_STORE_PASSWORD = [Net.NetworkCredential]::new('', $protected).Password
    $env:FINFLOUSSI_KEY_PASSWORD = $env:FINFLOUSSI_STORE_PASSWORD
    if (!(Test-Path -LiteralPath $env:FINFLOUSSI_STORE_FILE)) {
        & "$env:JAVA_HOME\bin\keytool.exe" -genkeypair -keystore $env:FINFLOUSSI_STORE_FILE -storetype PKCS12 -alias $env:FINFLOUSSI_KEY_ALIAS -keyalg RSA -keysize 3072 -validity 3650 -dname 'CN=FinFloussi Local Test' -storepass:env FINFLOUSSI_STORE_PASSWORD
        if ($LASTEXITCODE -ne 0) {throw 'Key generation failed'}
    }

    $buildArgs = @('build', 'apk', '--release', '--no-pub')
    $name = 'FinFloussi-localtest.apk'
    if ($Submission) {
        $buildArgs += '--dart-define=WALLET_CAPTURE=false'
        $name = 'FinFloussi-Submission.apk'
    }
    flutter @buildArgs
    if ($LASTEXITCODE -ne 0) { throw 'Release build failed' }
    $out = 'build\app\outputs\flutter-apk'
    Copy-Item -LiteralPath "$out\app-release.apk" -Destination "$out\$name"
    Write-Host "Test only: $out\$name"
} finally {
    foreach ($key in $keys) { [Environment]::SetEnvironmentVariable($key, $previous[$key]) }
    Pop-Location
}
