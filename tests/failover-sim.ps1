#requires -Version 5.1
# Simulates a CLI that hits quota twice, then succeeds, to verify auto-as failover.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$t = Join-Path $env:TEMP 'swappy-failover-sim'
Remove-Item -LiteralPath $t -Recurse -Force -ErrorAction SilentlyContinue
$bin = Join-Path $t 'bin'
New-Item -ItemType Directory -Force -Path $bin | Out-Null
Copy-Item (Join-Path $root 'src\common.ps1') (Join-Path $bin 'common.ps1') -Force
Copy-Item (Join-Path $root 'src\auto-as.ps1') (Join-Path $bin 'auto-as.ps1') -Force

$accounts = @(
    [pscustomobject]@{ id = 'acct_beta';  stored = $true; alias = 'beta';  email = 'b@x.com'; usage = @{ five_hour = @{ remaining_percent = 80 }; weekly = @{ remaining_percent = 70 } } },
    [pscustomobject]@{ id = 'acct_alpha'; stored = $true; alias = 'alpha'; email = 'a@x.com'; usage = @{ five_hour = @{ remaining_percent = 10 }; weekly = @{ remaining_percent = 20 } } },
    [pscustomobject]@{ id = 'acct_gamma'; stored = $true; alias = 'gamma'; email = 'g@x.com'; usage = @{ five_hour = @{ remaining_percent = 5 };  weekly = @{ remaining_percent = 5 } } }
)
$payload = [pscustomobject]@{ schema_version = 1; command = 'list'; data = @{ accounts = $accounts } } | ConvertTo-Json -Depth 10 -Compress
Set-Content -LiteralPath (Join-Path $t 'list.json') -Value $payload -Encoding UTF8

Set-Content -LiteralPath (Join-Path $bin 'agy-auth.cmd') -Value @'
@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%SWAPPY_TEST%\fake-agauth.ps1" %*
exit /b %ERRORLEVEL%
'@ -Encoding ASCII
Set-Content -LiteralPath (Join-Path $bin 'agy.cmd') -Value @'
@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%SWAPPY_TEST%\fake-agy.ps1" %*
exit /b %ERRORLEVEL%
'@ -Encoding ASCII
Set-Content -LiteralPath (Join-Path $t 'fake-agauth.ps1') -Value @'
param([Parameter(ValueFromRemainingArguments = $true)] [string[]] $Rest)
$t = $env:SWAPPY_TEST
if ($Rest[0] -ieq 'list') { Get-Content -Raw (Join-Path $t 'list.json'); exit 0 }
if ($Rest[0] -ieq 'switch') { Add-Content -LiteralPath (Join-Path $t 'switches.log') $Rest[1]; exit 0 }
exit 0
'@ -Encoding UTF8
Set-Content -LiteralPath (Join-Path $t 'fake-agy.ps1') -Value @'
param([Parameter(ValueFromRemainingArguments = $true)] [string[]] $Rest)
$t = $env:SWAPPY_TEST
Add-Content -LiteralPath (Join-Path $t 'calls.log') ($Rest -join ' ')
$n = @(Get-Content -LiteralPath (Join-Path $t 'calls.log')).Count
if ($n -lt 3) { Write-Output 'Error: 429 rate limit exceeded'; exit 1 }
Write-Output 'OK: turn completed'
exit 0
'@ -Encoding UTF8

$env:SWAPPY_TEST = $t
$oldPath = $env:PATH
$env:PATH = "$bin;$oldPath"
try {
    $out = (& (Join-Path $bin 'auto-as.ps1') agy -p 'do the work' *>&1 | Out-String)
    $code = $LASTEXITCODE
}
finally {
    $env:PATH = $oldPath
    Remove-Item Env:SWAPPY_TEST -ErrorAction SilentlyContinue
}

$switches = @(Get-Content -LiteralPath (Join-Path $t 'switches.log'))
$calls = @(Get-Content -LiteralPath (Join-Path $t 'calls.log'))
$fail = 0
function Check([bool] $Ok, [string] $Message) {
    if ($Ok) { Write-Host ("  OK   {0}" -f $Message) -ForegroundColor DarkGray }
    else { Write-Host ("  FAIL {0}" -f $Message) -ForegroundColor Red; $script:fail++ }
}
Check ($code -eq 0) 'exit code is 0 after successful failover'
Check ($switches.Count -eq 3) 'three accounts were tried'
Check ($switches[0] -eq 'acct_beta' -and $switches[1] -eq 'acct_alpha' -and $switches[2] -eq 'acct_gamma') 'accounts tried in quota order'
Check ($calls[0] -notmatch '-c') 'first attempt did not resume'
Check ($calls[1] -match '-c' -and $calls[2] -match '-c') 'retries resumed the same conversation'
Check ($out -match 'Done on gamma') 'success reported on the last account'
if ($fail -gt 0) { throw "$fail failover assertion(s) failed" }
Write-Host 'Failover simulation passed.' -ForegroundColor Green
Remove-Item -LiteralPath $t -Recurse -Force -ErrorAction SilentlyContinue
