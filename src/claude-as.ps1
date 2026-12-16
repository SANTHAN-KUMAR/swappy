#requires -Version 5.1
# claude-as - launch Claude Code under a named account (isolated CLAUDE_CONFIG_DIR).
# Usage: claude-as <account> [claude args...] | claude-as login <account> | claude-as list

$ErrorActionPreference = 'Continue'
$raw = @($args)
$root = Join-Path $env:USERPROFILE '.claude-accounts'

function Show-Usage {
@'
claude-as - run Claude Code as a named account (separate config dir per account)

  claude-as work                       run claude as "work"
  claude-as work -c                    resume last chat as "work"
  claude-as login work                 sign "work" in (one time)
  claude-as list                       saved accounts
  claude-as status work                auth status for "work"
  claude-as remove work                delete that account's local config

Notes
  * Each account has its own CLAUDE_CONFIG_DIR: %USERPROFILE%\.claude-accounts\<name>
  * No global swap - two terminals can use different accounts at the same time.
  * settings.json is copied from ~/.claude on first use (credentials are not copied).
'@ | Write-Host
}

function Resolve-Claude {
    $c = Get-Command claude -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c) { return $c.Source }
    throw "claude not found on PATH."
}

function Ensure-Home([string]$Name) {
    if ($Name -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$') { throw "Bad account name '$Name'. Use letters/numbers/.-_ (no spaces)." }
    $dir = Join-Path $root $Name
    if (-not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        foreach ($f in @('settings.json', 'settings.local.json')) {
            $src = Join-Path $env:USERPROFILE ".claude\$f"
            if (Test-Path -LiteralPath $src) { Copy-Item -LiteralPath $src -Destination (Join-Path $dir $f) -Force }
        }
        Write-Host "  created account config: $dir" -ForegroundColor DarkGray
        Write-Host "  (run: claude-as login $Name)" -ForegroundColor DarkGray
    }
    return $dir
}

if ($raw.Count -eq 0 -or $raw[0] -in @('-h','--help','help','/?','-?')) { Show-Usage; exit 0 }

$head = [string]$raw[0]

if ($head -ieq 'list') {
    if (-not (Test-Path -LiteralPath $root)) { Write-Host "(no accounts yet)  Use: claude-as login <name>"; exit 0 }
    $dirs = Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue | Sort-Object Name
    if (-not $dirs) { Write-Host "(no accounts yet)  Use: claude-as login <name>"; exit 0 }
    foreach ($d in $dirs) {
        $hasAuth = Test-Path -LiteralPath (Join-Path $d.FullName '.credentials.json')
        $mark = if ($hasAuth) { 'ready' } else { 'NO AUTH' }
        Write-Host ("{0,-20} {1}   {2}" -f $d.Name, $mark, $d.FullName)
    }
    exit 0
}

if ($head -ieq 'remove' -or $head -ieq 'rm') {
    if ($raw.Count -lt 2) { Write-Host "Usage: claude-as remove <name>"; exit 2 }
    $name = [string]$raw[1]
    $dir = Join-Path $root $name
    if (-not (Test-Path -LiteralPath $dir)) { Write-Host "No such account: $name"; exit 1 }
    Remove-Item -LiteralPath $dir -Recurse -Force
    Write-Host "Removed $name ($dir)"
    exit 0
}

if ($head -ieq 'login') {
    if ($raw.Count -lt 2) { Write-Host "Usage: claude-as login <name>"; exit 2 }
    $name = [string]$raw[1]
    $dir = Ensure-Home $name
    $env:CLAUDE_CONFIG_DIR = $dir
    $claude = Resolve-Claude
    & $claude auth login
    exit $LASTEXITCODE
}

if ($head -ieq 'status') {
    if ($raw.Count -lt 2) { Write-Host "Usage: claude-as status <name>"; exit 2 }
    $name = [string]$raw[1]
    $dir = Ensure-Home $name
    $env:CLAUDE_CONFIG_DIR = $dir
    $claude = Resolve-Claude
    & $claude auth status
    exit $LASTEXITCODE
}

# default: claude-as <account> [claude args...]
$account = $head
$rest = @()
if ($raw.Count -gt 1) { $rest = $raw[1..($raw.Count-1)] }
$dir = Ensure-Home $account
$env:CLAUDE_CONFIG_DIR = $dir
if (-not (Test-Path -LiteralPath (Join-Path $dir '.credentials.json'))) {
    Write-Host "  No login for '$account' yet. Run: claude-as login $account" -ForegroundColor Yellow
}
$claude = Resolve-Claude
& $claude @rest
exit $LASTEXITCODE
