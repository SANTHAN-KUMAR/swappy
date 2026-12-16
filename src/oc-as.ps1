#requires -Version 5.1
# oc-as - switch an OpenCode provider account, then launch OpenCode.

$ErrorActionPreference = 'Continue'
$raw = @($args)

function Show-Usage {
@'
oc-as - run OpenCode with a chosen provider account.

  oc-as list                              list integrations/credentials
  oc-as login <target>                    add an account (browser/API key)
  oc-as <target> <credential> [args...]   switch, then run `opencode [args...]`
  oc-as <target> <credential> -c          switch, then resume last session

Example: oc-as opencode Personal
'@ | Write-Host
}

$op = Get-Command opencode -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $op) { Write-Host 'opencode not found on PATH.' -ForegroundColor Red; exit 1 }
$exe = $op.Source

if ($raw.Count -eq 0 -or $raw[0] -in @('-h', '--help', 'help')) { Show-Usage; exit 0 }

$head = [string]$raw[0]
if ($head -ieq 'list') { & $exe auth list; exit $LASTEXITCODE }
if ($head -ieq 'login') {
    if ($raw.Count -lt 2) { & $exe auth login; exit $LASTEXITCODE }
    & $exe auth login $raw[1]
    exit $LASTEXITCODE
}

if ($raw.Count -lt 2) { Show-Usage; exit 2 }
$target = $raw[0]
$cred = $raw[1]
$rest = @()
if ($raw.Count -gt 2) { $rest = $raw[2..($raw.Count - 1)] }

& $exe auth switch $target $cred
if ($LASTEXITCODE -ne 0) { Write-Host "Could not switch to $target / $cred" -ForegroundColor Red; exit 1 }
& $exe @rest
exit $LASTEXITCODE
