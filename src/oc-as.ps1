#requires -Version 5.1
# oc-as - switch an OpenCode provider account, then launch OpenCode.

$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'common.ps1')

$raw = @($args)

function Show-Usage {
    @'
oc-as - run OpenCode with a chosen provider account.

  oc-as list                              list integrations/credentials
  oc-as login [target]                    add an account (browser/API key)
  oc-as logout <target> [credential]      log out of a saved account
  oc-as <target> <credential> [args...]   switch, then run `opencode [args...]`
  oc-as <target> <credential> -c          switch, then resume last session

Example: oc-as opencode Personal
'@ | Write-Host
}

if ($raw.Count -eq 0 -or $raw[0] -in @('-h', '--help', 'help', '/?', '-?')) { Show-Usage; exit 0 }
if ($raw[0] -in @('-v', '--version', 'version')) { Write-Host ("oc-as v{0}" -f (Get-SwappyVersion)); exit 0 }

$exe = Get-Tool 'opencode'
if (-not $exe) { Write-Err 'opencode not found on PATH.'; exit 1 }

$head = ([string]$raw[0]).ToLowerInvariant()
if ($head -in @('list', 'ls')) { & $exe auth list; exit $LASTEXITCODE }
if ($head -eq 'login') {
    if ($raw.Count -lt 2) { & $exe auth login; exit $LASTEXITCODE }
    & $exe auth login $raw[1]
    exit $LASTEXITCODE
}
if ($head -eq 'logout') {
    $rest = @()
    if ($raw.Count -gt 1) { $rest = $raw[1..($raw.Count - 1)] }
    & $exe auth logout @rest
    exit $LASTEXITCODE
}

if ($raw.Count -lt 2) { Show-Usage; exit 2 }
$target = [string]$raw[0]
$cred = [string]$raw[1]
$rest = @()
if ($raw.Count -gt 2) { $rest = $raw[2..($raw.Count - 1)] }

& $exe auth switch $target $cred
if ($LASTEXITCODE -ne 0) { Write-Err ("Could not switch OpenCode to {0} / {1}" -f $target, $cred); exit 1 }
& $exe @rest
exit $LASTEXITCODE
