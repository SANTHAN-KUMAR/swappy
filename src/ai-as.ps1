#requires -Version 5.1
# ai-as - one entry point for switching accounts across AI coding CLIs.

$ErrorActionPreference = 'Continue'
$raw = @($args)
$bin = $PSScriptRoot
$store = Join-Path $env:USERPROFILE '.ai-as\env'

function Show-Usage {
@'
ai-as - switch accounts across AI coding CLIs, then launch them.

  ai-as setup                            guided: detect CLIs, log in accounts (once each)
  ai-as doctor                           show which CLIs are installed and where auth lives
  ai-as list                             show accounts in every detected harness

  ai-as agy <alias> [args...]            Antigravity CLI (new chat; add -c to resume)
  ai-as codex <label> [args...]          Codex
  ai-as claude <label> [args...]         Claude Code
  ai-as opencode <target> <cred> [args]  OpenCode (target = integration id, cred = label/id)

  ai-as auto <harness> [args...]         run once; auto-switch accounts on quota errors
                                         e.g. ai-as auto agy -p "finish the migration"

  ai-as env add <harness> <account>      any other CLI: store API keys/env vars (DPAPI-encrypted)
  ai-as env list [harness]               list stored env profiles
  ai-as env use <harness> <account> -- <command> [args...]
  ai-as env remove <harness> <account>

Shortcuts also installed: agy-as, codex-as, claude-as, oc-as, auto-as.
'@ | Write-Host
}

function Get-Tool([string] $Name) {
    $c = Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c) { return $c.Source }
    return $null
}

function Get-AgyAuthExe {
    $local = Join-Path $bin 'agy-auth.exe'
    if (Test-Path -LiteralPath $local) { return $local }
    foreach ($n in @('agy-auth.exe', 'agy-auth.cmd', 'agy-auth')) {
        $c = Get-Command $n -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($c) { return $c.Source }
    }
    return $null
}

function Invoke-Script([string] $Script, [string[]] $Arguments) {
    & (Join-Path $bin $Script) @Arguments | Out-Host
    return $LASTEXITCODE
}

function Invoke-Setup {
    Write-Host ''
    Write-Host '  Detected CLIs:' -ForegroundColor Cyan
    $found = @()
    foreach ($h in @('agy', 'codex', 'claude', 'opencode')) {
        $exe = Get-Tool $h
        if ($exe) { $found += $h; Write-Host ("    {0,-10} {1}" -f $h, $exe) } else { Write-Host ("    {0,-10} (not installed)" -f $h) -ForegroundColor DarkGray }
    }
    $auth = Get-AgyAuthExe
    if ($auth) { Write-Host ("    {0,-10} {1}" -f 'agy-auth', $auth) }
    if ($found.Count -eq 0 -and -not $auth) {
        Write-Host '  No supported CLI found. Install one, then re-run: ai-as setup' -ForegroundColor Yellow
        return
    }

    foreach ($h in $found) {
        Write-Host ''
        $ans = Read-Host ("  Add an account for {0}? [y/N]" -f $h)
        if ($ans -notmatch '^[yY]') { continue }
        do {
            $label = Read-Host ("  {0} account label (blank = done)" -f $h)
            if ([string]::IsNullOrWhiteSpace($label)) { break }
            switch ($h) {
                'agy' {
                    if ($auth) { & $auth login --alias $label } else { Write-Host '  agy-auth not available' -ForegroundColor Red }
                }
                'codex' { Invoke-Script 'codex-as.ps1' @('login', $label) | Out-Null }
                'claude' { Invoke-Script 'claude-as.ps1' @('login', $label) | Out-Null }
                'opencode' {
                    $target = Read-Host '  OpenCode integration id (e.g. opencode, anthropic, openai)'
                    if (-not [string]::IsNullOrWhiteSpace($target)) {
                        & (Get-Tool 'opencode') auth login $target
                        Write-Host ("  Saved. Use: ai-as opencode {0} <label-or-id>" -f $target) -ForegroundColor DarkGray
                    }
                }
            }
        } while ($true)
    }
    Write-Host ''
    Write-Host '  Done. Check with: ai-as list' -ForegroundColor Green
}

function Invoke-Doctor {
    Write-Host ''
    Write-Host '  ai-as doctor' -ForegroundColor Cyan
    foreach ($h in @('agy', 'codex', 'claude', 'opencode')) {
        $exe = Get-Tool $h
        if ($exe) {
            Write-Host ("  {0,-10} {1}" -f $h, $exe)
            switch ($h) {
                'agy' {
                    $a = Get-AgyAuthExe
                    if ($a) { Write-Host ("             switcher: {0}" -f $a) -ForegroundColor DarkGray }
                    Write-Host ("             keyring: gemini / antigravity") -ForegroundColor DarkGray
                }
                'codex' { Write-Host ("             homes: {0}" -f (Join-Path $env:USERPROFILE '.codex-accounts')) -ForegroundColor DarkGray }
                'claude' { Write-Host ("             homes: {0}" -f (Join-Path $env:USERPROFILE '.claude-accounts')) -ForegroundColor DarkGray }
                'opencode' { Write-Host ("             db: {0}" -f (Join-Path $env:USERPROFILE '.local\share\opencode\opencode.db')) -ForegroundColor DarkGray }
            }
        } else { Write-Host ("  {0,-10} not installed" -f $h) -ForegroundColor DarkGray }
    }
    Write-Host ("  env profiles: {0}" -f $store) -ForegroundColor DarkGray
    Write-Host ''
}

function Invoke-ListAll {
    $auth = Get-AgyAuthExe
    if ($auth) {
        Write-Host ''
        Write-Host '  === agy ===' -ForegroundColor Cyan
        & $auth list | Out-Host
    }
    foreach ($h in @('codex', 'claude')) {
        if (Get-Tool $h) {
            Write-Host ''
            Write-Host ("  === {0} ===" -f $h) -ForegroundColor Cyan
            Invoke-Script "$h-as.ps1" @('list') | Out-Null
        }
    }
    if (Get-Tool 'opencode') {
        Write-Host ''
        Write-Host '  === opencode ===' -ForegroundColor Cyan
        & (Get-Tool 'opencode') auth list | Out-Host
    }
    if (Test-Path -LiteralPath $store) {
        Write-Host ''
        Write-Host '  === env profiles (generic) ===' -ForegroundColor Cyan
        Invoke-EnvList @()
    }
}

function Assert-Name([string] $Name) {
    if ($Name -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$') { throw "Bad name '$Name'. Use letters/numbers/.-_ (no spaces)." }
}

function Invoke-EnvList([string[]] $A) {
    if (-not (Test-Path -LiteralPath $store)) { Write-Host '  (no env profiles)'; return }
    $harnesses = @()
    if ($A.Count -gt 0) { $harnesses = @($A[0]) } else { $harnesses = (Get-ChildItem -LiteralPath $store -Directory -ErrorAction SilentlyContinue | ForEach-Object Name) }
    foreach ($h in $harnesses) {
        $dir = Join-Path $store $h
        if (-not (Test-Path -LiteralPath $dir)) { continue }
        foreach ($f in Get-ChildItem -LiteralPath $dir -Filter *.dat -ErrorAction SilentlyContinue) {
            Write-Host ("  {0,-16} {1}" -f $h, $f.BaseName)
        }
    }
}

function Read-EnvProfile([string] $Harness, [string] $Account) {
    $p = Join-Path $store "$Harness\$Account.dat"
    if (-not (Test-Path -LiteralPath $p)) { throw "No env profile: $Harness / $Account" }
    $enc = (Get-Content -LiteralPath $p -Raw).Trim()
    $sec = ConvertTo-SecureString -String $enc
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)
    try { $json = [Runtime.InteropServices.Marshal]::PtrToStringUni($bstr) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
    return $json | ConvertFrom-Json
}

function Invoke-Env([string[]] $A) {
    if ($A.Count -eq 0) { Write-Host 'Usage: ai-as env add|list|use|remove ...'; return }
    $op = $A[0].ToLowerInvariant()
    if ($op -eq 'list') {
        if ($A.Count -gt 1) { Invoke-EnvList $A[1..($A.Count - 1)] } else { Invoke-EnvList @() }
        return
    }
    if ($op -eq 'add') {
        if ($A.Count -lt 3) { Write-Host 'Usage: ai-as env add <harness> <account>'; exit 2 }
        $h = $A[1]; $acct = $A[2]; Assert-Name $h; Assert-Name $acct
        $obj = @{}
        Write-Host '  Enter VAR=VALUE lines (blank when done). Values are hidden after entry.' -ForegroundColor DarkGray
        do {
            $line = Read-Host '  VAR=VALUE'
            if ([string]::IsNullOrWhiteSpace($line)) { break }
            $i = $line.IndexOf('=')
            if ($i -lt 1) { Write-Host '  Skip: expected NAME=VALUE' -ForegroundColor Yellow; continue }
            $name = $line.Substring(0, $i).Trim()
            $value = $line.Substring($i + 1).Trim()
            Assert-Name $name
            $obj[$name] = $value
        } while ($true)
        if ($obj.Count -eq 0) { Write-Host '  Nothing stored.' -ForegroundColor Yellow; return }
        $dir = Join-Path $store $h
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        $json = $obj | ConvertTo-Json -Compress
        $enc = ConvertTo-SecureString -String $json -AsPlainText -Force | ConvertFrom-SecureString
        $dest = Join-Path $dir "$acct.dat"
        if (Test-Path -LiteralPath $dest) { Copy-Item -LiteralPath $dest -Destination "$dest.bak" -Force }
        Set-Content -LiteralPath $dest -Value $enc -Encoding UTF8
        Write-Host ("  Stored {0}/{1} ({2} variables)" -f $h, $acct, $obj.Count) -ForegroundColor Green
        return
    }
    if ($op -eq 'remove') {
        if ($A.Count -lt 3) { Write-Host 'Usage: ai-as env remove <harness> <account>'; exit 2 }
        $p = Join-Path $store "$($A[1])\$($A[2]).dat"
        if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force; Write-Host "  Removed $p" }
        return
    }
    if ($op -eq 'use') {
        # PowerShell consumes a literal '--' before $args, so accept both forms.
        $idx = 3
        if ($A.Count -gt 3 -and $A[3] -eq '--') { $idx = 4 }
        if ($A.Count -le $idx) { Write-Host 'Usage: ai-as env use <harness> <account> [--] <command> [args...]'; exit 2 }
        $prof = Read-EnvProfile $A[1] $A[2]
        $cmdName = $A[$idx]
        $rest = @()
        if ($A.Count -gt ($idx + 1)) { $rest = $A[($idx + 1)..($A.Count - 1)] }
        $exe = Get-Tool $cmdName
        if (-not $exe) { throw "Command not found: $cmdName" }
        $old = @{}
        foreach ($p in $prof.PSObject.Properties) {
            $old[$p.Name] = [Environment]::GetEnvironmentVariable($p.Name)
            [Environment]::SetEnvironmentVariable($p.Name, [string]$p.Value)
        }
        try { & $exe @rest; $code = $LASTEXITCODE }
        finally { foreach ($k in $old.Keys) { [Environment]::SetEnvironmentVariable($k, $old[$k]) } }
        exit $code
    }
    Write-Host "Unknown env command: $op"
}

if ($raw.Count -eq 0 -or $raw[0] -in @('-h', '--help', 'help', '/?', '-?')) { Show-Usage; exit 0 }

$cmd = ([string]$raw[0]).ToLowerInvariant()
$rest = @()
if ($raw.Count -gt 1) { $rest = $raw[1..($raw.Count - 1)] }

switch ($cmd) {
    'setup'  { Invoke-Setup; exit 0 }
    'doctor' { Invoke-Doctor; exit 0 }
    'list'   { Invoke-ListAll; exit 0 }
    'ls'     { Invoke-ListAll; exit 0 }
    'env'    { Invoke-Env $rest; exit 0 }
    'auto'   {
        $s = Join-Path $bin 'auto-as.ps1'
        & $s @rest
        exit $LASTEXITCODE
    }
    'agy'    {
        $s = Join-Path $bin 'agy-as.ps1'
        if ($rest.Count -eq 0) { & $s @rest; exit $LASTEXITCODE }
        # ensure the bundled agy-auth.exe is next to agy-as.ps1 (it is, after install)
        & $s @rest
        exit $LASTEXITCODE
    }
    'codex'  { exit (Invoke-Script 'codex-as.ps1' $rest) }
    'claude' { exit (Invoke-Script 'claude-as.ps1' $rest) }
    'opencode' {
        $op = Get-Tool 'opencode'
        if (-not $op) { Write-Host 'opencode not found on PATH.' -ForegroundColor Red; exit 1 }
        if ($rest.Count -lt 2) { Write-Host 'Usage: ai-as opencode <target> <credential> [opencode args...]'; exit 2 }
        $target = $rest[0]; $cred = $rest[1]
        $argsRest = @()
        if ($rest.Count -gt 2) { $argsRest = $rest[2..($rest.Count - 1)] }
        & $op auth switch $target $cred
        if ($LASTEXITCODE -ne 0) { Write-Host "Could not switch opencode to $target/$cred" -ForegroundColor Red; exit 1 }
        & $op @argsRest
        exit $LASTEXITCODE
    }
    default { Show-Usage; exit 2 }
}
