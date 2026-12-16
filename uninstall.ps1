[CmdletBinding()]
param(
    [string] $InstallDir = (Join-Path $env:USERPROFILE '.local\bin'),
    [switch] $RemoveAccounts
)

$ErrorActionPreference = 'Stop'
Write-Host ''
Write-Host '  Swappy - uninstaller' -ForegroundColor Cyan

$files = @(
    'common.ps1',
    'swappy.cmd', 'swappy.ps1',
    'ai-as.cmd', 'ai-as.ps1',
    'auto-as.cmd', 'auto-as.ps1',
    'agy-as.cmd', 'agy-as.ps1', 'agy-auth.exe',
    'codex-as.cmd', 'codex-as.ps1',
    'claude-as.cmd', 'claude-as.ps1',
    'oc-as.cmd', 'oc-as.ps1'
)
foreach ($f in $files) {
    foreach ($name in @($f, "$f.bak")) {
        $p = Join-Path $InstallDir $name
        if (Test-Path -LiteralPath $p) {
            Remove-Item -LiteralPath $p -Force
            Write-Host ("  removed {0}" -f $name) -ForegroundColor DarkGray
        }
    }
}

$userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
if ($userPath) {
    $parts = @($userPath -split ';' | Where-Object { $_ -and $_.Trim() })
    $keep = @($parts | Where-Object { $_.Trim().TrimEnd('\') -ine $InstallDir.TrimEnd('\') })
    if ($keep.Count -ne $parts.Count) {
        [Environment]::SetEnvironmentVariable('Path', ($keep -join ';'), 'User')
        Write-Host '  removed install folder from PATH' -ForegroundColor DarkGray
    }
}

if ($RemoveAccounts) {
    foreach ($p in @(
        (Join-Path $env:APPDATA 'agy-auth'),
        (Join-Path $env:USERPROFILE '.codex-accounts'),
        (Join-Path $env:USERPROFILE '.claude-accounts'),
        (Join-Path $env:USERPROFILE '.swappy'),
        (Join-Path $env:USERPROFILE '.ai-as')
    )) {
        if (Test-Path -LiteralPath $p) {
            Remove-Item -LiteralPath $p -Recurse -Force
            Write-Host ("  deleted {0}" -f $p) -ForegroundColor DarkGray
        }
    }
}
else {
    Write-Host ''
    Write-Host '  Saved accounts were KEPT. Add -RemoveAccounts to delete them.' -ForegroundColor Yellow
}

Write-Host ''
Write-Host '  Done.' -ForegroundColor Green
