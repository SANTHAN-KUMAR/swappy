#requires -Version 5.1
# codex-as - launch Codex under a named account (isolated CODEX_HOME).
# Usage: codex-as <account> [codex args...] | codex-as login <account> | codex-as list

$ErrorActionPreference = 'Continue'
$raw = @($args)
$root = Join-Path $env:USERPROFILE '.codex-accounts'

function Show-Usage {
@'
codex-as - run Codex as a named account (separate CODEX_HOME per account)

  codex-as work                        run codex as "work"
  codex-as work resume                 run `codex resume` as "work"
  codex-as login work                  sign "work" in (one time)
  codex-as list                        saved accounts
  codex-as status work                 login status for "work"
  codex-as remove work                 delete that account's local home

Notes
  * Each account has its own CODEX_HOME: %USERPROFILE%\.codex-accounts\<name>
  * No global swap - two terminals can use different accounts at the same time.
  * config.toml is copied from ~/.codex on first use (auth is not copied).
'@ | Write-Host
}

function Resolve-Codex {
    $c = Get-Command codex -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c) { return $c.Source }
    throw "codex not found on PATH."
}

function Ensure-Home([string]$Name) {
    if ($Name -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$') { throw "Bad account name '$Name'. Use letters/numbers/.-_ (no spaces)." }
    $dir = Join-Path $root $Name
    if (-not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        $srcCfg = Join-Path $env:USERPROFILE '.codex\config.toml'
        if (Test-Path -LiteralPath $srcCfg) { Copy-Item -LiteralPath $srcCfg -Destination (Join-Path $dir 'config.toml') -Force }
        Write-Host "  created account home: $dir" -ForegroundColor DarkGray
        Write-Host "  (run: codex-as login $Name)" -ForegroundColor DarkGray
    }
    return $dir
}

if ($raw.Count -eq 0 -or $raw[0] -in @('-h','--help','help','/?','-?')) { Show-Usage; exit 0 }

$head = [string]$raw[0]

if ($head -ieq 'list') {
    if (-not (Test-Path -LiteralPath $root)) { Write-Host "(no accounts yet)  Use: codex-as login <name>"; exit 0 }
    $dirs = Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue | Sort-Object Name
    if (-not $dirs) { Write-Host "(no accounts yet)  Use: codex-as login <name>"; exit 0 }
    foreach ($d in $dirs) {
        $hasAuth = Test-Path -LiteralPath (Join-Path $d.FullName 'auth.json')
        $mark = if ($hasAuth) { 'ready' } else { 'NO AUTH' }
        Write-Host ("{0,-20} {1}   {2}" -f $d.Name, $mark, $d.FullName)
    }
    exit 0
}

if ($head -ieq 'remove' -or $head -ieq 'rm') {
    if ($raw.Count -lt 2) { Write-Host "Usage: codex-as remove <name>"; exit 2 }
    $name = [string]$raw[1]
    $dir = Join-Path $root $name
    if (-not (Test-Path -LiteralPath $dir)) { Write-Host "No such account: $name"; exit 1 }
    Remove-Item -LiteralPath $dir -Recurse -Force
    Write-Host "Removed $name ($dir)"
    exit 0
}

if ($head -ieq 'login') {
    if ($raw.Count -lt 2) { Write-Host "Usage: codex-as login <name>"; exit 2 }
    $name = [string]$raw[1]
    $dir = Ensure-Home $name
    $env:CODEX_HOME = $dir
    $codex = Resolve-Codex
    & $codex login
    exit $LASTEXITCODE
}

if ($head -ieq 'status') {
    if ($raw.Count -lt 2) { Write-Host "Usage: codex-as status <name>"; exit 2 }
    $name = [string]$raw[1]
    $dir = Ensure-Home $name
    $env:CODEX_HOME = $dir
    $codex = Resolve-Codex
    & $codex login status
    exit $LASTEXITCODE
}

# default: codex-as <account> [codex args...]
$account = $head
$rest = @()
if ($raw.Count -gt 1) { $rest = $raw[1..($raw.Count-1)] }
$dir = Ensure-Home $account
$env:CODEX_HOME = $dir
if (-not (Test-Path -LiteralPath (Join-Path $dir 'auth.json'))) {
    Write-Host "  No login for '$account' yet. Run: codex-as login $account" -ForegroundColor Yellow
}
$codex = Resolve-Codex
& $codex @rest
exit $LASTEXITCODE
