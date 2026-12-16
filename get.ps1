#requires -Version 5.1
# One-line web installer for Swappy:
#   irm https://raw.githubusercontent.com/SANTHAN-KUMAR/swappy/main/get.ps1 | iex

$ErrorActionPreference = 'Stop'

if (-not [Environment]::Is64BitOperatingSystem) {
    throw 'Swappy requires 64-bit Windows.'
}

$repo = 'SANTHAN-KUMAR/swappy'
$releaseUrl = "https://github.com/$repo/releases/latest/download/swappy-windows-x64.zip"
$branchUrl = "https://github.com/$repo/archive/refs/heads/main.zip"

$tmp = Join-Path $env:TEMP ("swappy-install-" + [Guid]::NewGuid().ToString('N'))
$zip = Join-Path $tmp 'pkg.zip'
$ext = Join-Path $tmp 'extract'
New-Item -ItemType Directory -Force -Path $ext | Out-Null

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Write-Host ''
    Write-Host '  Downloading Swappy...' -ForegroundColor Cyan

    $downloaded = $false
    try {
        Invoke-WebRequest -Uri $releaseUrl -OutFile $zip -UseBasicParsing
        $downloaded = $true
    }
    catch {
        Write-Host '  Latest release zip unavailable; falling back to main branch archive...' -ForegroundColor DarkGray
        Invoke-WebRequest -Uri $branchUrl -OutFile $zip -UseBasicParsing
        $downloaded = $true
    }

    if (-not $downloaded -or -not (Test-Path -LiteralPath $zip)) {
        throw 'Download failed.'
    }

    Expand-Archive -Path $zip -DestinationPath $ext -Force
    $installer = Get-ChildItem -LiteralPath $ext -Recurse -Filter 'install.ps1' | Select-Object -First 1
    if (-not $installer) {
        throw 'Downloaded archive does not contain install.ps1.'
    }

    $installArgs = @{}
    if ($env:SWAPPY_NO_SETUP -eq '1') { $installArgs['NoSetup'] = $true }
    & $installer.FullName @installArgs
}
finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
