#requires -Version 5.1
# Unit and integration tests for isolated CLIs, DPAPI env profiles, agy-as dry-run, and install/uninstall.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$t = Join-Path $env:TEMP ("swappy-unit-" + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $t | Out-Null

$fail = 0
function Assert-True([bool] $Cond, [string] $Msg) {
    if ($Cond) { Write-Host ("  OK   {0}" -f $Msg) -ForegroundColor DarkGray }
    else { Write-Host ("  FAIL {0}" -f $Msg) -ForegroundColor Red; $script:fail++ }
}

$oldProfile = $env:USERPROFILE
$oldAppData = $env:APPDATA
$oldPath = $env:PATH
$fakeHome = Join-Path $t 'home'
$fakeAppData = Join-Path $t 'appdata'
$fakeBin = Join-Path $t 'fakebin'
$installDir = Join-Path $t 'install'
New-Item -ItemType Directory -Force -Path $fakeHome, $fakeAppData, $fakeBin, $installDir | Out-Null

# Fake claude / codex / agy shims for isolated testing
Set-Content -LiteralPath (Join-Path $fakeBin 'claude.cmd') -Value @'
@echo off
echo CLAUDE_CONFIG_DIR=%CLAUDE_CONFIG_DIR% ARGS=%*
exit /b 0
'@ -Encoding ASCII
Set-Content -LiteralPath (Join-Path $fakeBin 'codex.cmd') -Value @'
@echo off
echo CODEX_HOME=%CODEX_HOME% ARGS=%*
exit /b 0
'@ -Encoding ASCII
Set-Content -LiteralPath (Join-Path $fakeBin 'agy.cmd') -Value @'
@echo off
echo AGY_ARGS=%*
exit /b 0
'@ -Encoding ASCII
Set-Content -LiteralPath (Join-Path $fakeBin 'printenv.cmd') -Value @'
@echo off
echo TEST_SECRET_VAR=%TEST_SECRET_VAR%
exit /b 0
'@ -Encoding ASCII

try {
    $env:USERPROFILE = $fakeHome
    $env:APPDATA = $fakeAppData
    $env:PATH = "$fakeBin;$oldPath"

    # 1. Install & uninstall roundtrip
    & (Join-Path $root 'install.ps1') -InstallDir $installDir -NoPathUpdate -NoSetup | Out-Null
    Assert-True (Test-Path (Join-Path $installDir 'common.ps1')) 'install.ps1 copies common.ps1'
    Assert-True (Test-Path (Join-Path $installDir 'swappy.ps1')) 'install.ps1 copies swappy.ps1'
    Assert-True (Test-Path (Join-Path $installDir 'agy-auth.exe')) 'install.ps1 copies agy-auth.exe'

    # 2. agy-as --dry-run (new vs resume flags)
    $dryNew = (& (Join-Path $installDir 'agy-as.ps1') --dry-run work -p "hi" *>&1 | Out-String)
    Assert-True ($dryNew -match 'account : work' -and $dryNew -match 'new conversation') 'agy-as --dry-run defaults to new chat'
    $dryRes = (& (Join-Path $installDir 'agy-as.ps1') --dry-run work -r abc *>&1 | Out-String)
    Assert-True ($dryRes -match 'resume  : yes') 'agy-as --dry-run detects -r resume flag'

    # 3. claude-as isolated home & status guard
    $statusMissing = (& (Join-Path $installDir 'claude-as.ps1') status ghost *>&1 | Out-String)
    Assert-True ($LASTEXITCODE -ne 0 -and -not (Test-Path (Join-Path $fakeHome '.claude-accounts\ghost'))) 'claude-as status does not create missing account dir'

    $claudeRun = (& (Join-Path $installDir 'claude-as.ps1') work -p "hello" *>&1 | Out-String)
    Assert-True ($claudeRun -match 'CLAUDE_CONFIG_DIR=.*\.claude-accounts\\work') 'claude-as injects isolated CLAUDE_CONFIG_DIR'
    Assert-True ($null -eq $env:CLAUDE_CONFIG_DIR) 'claude-as restores parent CLAUDE_CONFIG_DIR'

    $claudeList = (& (Join-Path $installDir 'claude-as.ps1') list *>&1 | Out-String)
    Assert-True ($claudeList -match 'work' -and $claudeList -match 'not logged in') 'claude-as list shows unauthenticated account'

    & (Join-Path $installDir 'claude-as.ps1') remove work | Out-Null
    Assert-True (-not (Test-Path (Join-Path $fakeHome '.claude-accounts\work'))) 'claude-as remove deletes account dir'

    # 4. Path traversal guard
    $badErr = $false
    try { & (Join-Path $installDir 'codex-as.ps1') remove '..' 2>&1 | Out-Null } catch { $badErr = $true }
    Assert-True $badErr 'codex-as remove rejects path traversal name'

    # 5. DPAPI env profile store / show / use / remove
    $envDir = Join-Path $fakeHome '.swappy\env\demo'
    New-Item -ItemType Directory -Force -Path $envDir | Out-Null
    $enc = ConvertTo-SecureString -String '{"TEST_SECRET_VAR":"s3cr3t"}' -AsPlainText -Force | ConvertFrom-SecureString
    Set-Content -LiteralPath (Join-Path $envDir 'acct1.dat') -Value $enc -Encoding UTF8

    $showOut = (& (Join-Path $installDir 'swappy.ps1') env show demo acct1 *>&1 | Out-String)
    Assert-True ($showOut -match 'TEST_SECRET_VAR' -and $showOut -notmatch 's3cr3t') 'swappy env show lists key names without exposing values'

    $useOut = (& (Join-Path $installDir 'swappy.ps1') env use demo acct1 -- printenv *>&1 | Out-String)
    Assert-True ($useOut -match 'TEST_SECRET_VAR=s3cr3t') 'swappy env use injects decrypted env var into child'
    Assert-True ($null -eq $env:TEST_SECRET_VAR) 'swappy env use cleans up env var after child exits'

    & (Join-Path $installDir 'swappy.ps1') env remove demo acct1 | Out-Null
    Assert-True (-not (Test-Path (Join-Path $envDir 'acct1.dat'))) 'swappy env remove deletes profile'

    # 6. Uninstall
    & (Join-Path $root 'uninstall.ps1') -InstallDir $installDir -RemoveAccounts | Out-Null
    Assert-True (-not (Test-Path (Join-Path $installDir 'swappy.ps1'))) 'uninstall.ps1 removes swappy.ps1'
    Assert-True (-not (Test-Path (Join-Path $fakeHome '.swappy'))) 'uninstall.ps1 -RemoveAccounts cleans .swappy'
}
finally {
    $env:USERPROFILE = $oldProfile
    $env:APPDATA = $oldAppData
    $env:PATH = $oldPath
    Remove-Item -LiteralPath $t -Recurse -Force -ErrorAction SilentlyContinue
}

if ($fail -gt 0) { throw "$fail unit test(s) failed" }
Write-Host 'All unit tests passed.' -ForegroundColor Green
