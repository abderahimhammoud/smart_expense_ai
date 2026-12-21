$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$out = Join-Path $root 'FinFloussi-Render'
$null = New-Item -ItemType Directory -Path $out -Force
$files = @('api.mjs','cloud.mjs','coach.mjs','receipt.mjs','voice.mjs',
    'api.test.mjs','cloud.test.mjs','coach.test.mjs','receipt.test.mjs',
    'voice.test.mjs','render.yaml')
foreach ($file in $files) {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination $out
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'RENDER.md') -Destination (Join-Path $out 'README.md')
$package = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'package.json') | ConvertFrom-Json
$package.scripts = [ordered]@{start=$package.scripts.start; test=$package.scripts.test}
($package | ConvertTo-Json -Depth 4).Replace('\u003e','>').Replace('\u003c','<') |
    Set-Content -Encoding ASCII -LiteralPath (Join-Path $out 'package.json')
@('.env','.env.*','*.sqlite*','*.db*','*.key','*.pem','*.log','.lan/','node_modules/') |
    Set-Content -Encoding ASCII -LiteralPath (Join-Path $out '.gitignore')
# Only include the explicit file list, even after someone runs the API locally.
$zip = Join-Path $root 'FinFloussi-Render.zip'
$entries = $files + @('README.md','package.json','.gitignore')
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [IO.Compression.ZipArchive]::new(
    [IO.File]::Create($zip), [IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($entry in $entries) {
        $null = [IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
            $archive, (Join-Path $out $entry), $entry)
    }
} finally { $archive.Dispose() }
