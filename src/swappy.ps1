#requires -Version 5.1
# swappy - one entry point for switching accounts across AI coding CLIs.

$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'common.ps1')

$raw = @($args)
$bin = $PSScriptRoot
$store = Join-Path $env:USERPROFILE '.swappy\env'

# Migrate legacy ~/.ai-as/env automatically if present and ~/.swappy/env does not exist yet.
$legacyStore = Join-Path $env:USERPROFILE '.ai-as\env'
if (-not (Test-Path -LiteralPath $store) -and (Test-Path -LiteralPath $legacyStore)) {
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $store) | Out-Null
    try {
        Copy-Item -LiteralPath $legacyStore -Destination $store -Recurse -Force
    }
    catch { }
}

function Show-Usage {
    $ver = Get-SwappyVersion
    @"
swappy v$ver - switch accounts across AI coding CLIs, then launch them.

  swappy setup                            guided: detect CLIs, log in accounts (once each)
  swappy doctor                           show installed CLIs, versions, and auth locations
  swappy list                             show accounts across every detected harness
  swappy update                           update Swappy to the latest GitHub release

  swappy agy <alias> [args...]            Antigravity CLI (new chat; add -c to resume)
  swappy codex <label> [args...]          Codex
  swappy claude <label> [args...]         Claude Code
  swappy opencode <target> <cred> [args]  OpenCode (target = integration id, cred = label/id)

  swappy auto <harness> [args...]         run once; auto-switch accounts on quota errors
                                          e.g. swappy auto agy -p "finish the migration"

  swappy env add <harness> <account>      store API keys/env vars (DPAPI-encrypted)
  swappy env list [harness]               list stored env profiles
  swappy env show <harness> <account>     list variable names in a profile (no values)
  swappy env use <harness> <account> -- <command> [args...]
  swappy env remove <harness> <account>

Shortcuts also installed: agy-as, codex-as, claude-as, oc-as, auto-as.
"@ | Write-Host
}

function Invoke-Script([string] $Script, [string[]] $Arguments) {
    & (Join-Path $bin $Script) @Arguments
    return $LASTEXITCODE
}

function Get-CliVersionLine([string] $Exe) {
    $r = Invoke-Captured -Exe $Exe -Arguments @('--version')
    $first = ($r.Text | Where-Object { $_ -and $_.Trim() } | Select-Object -First 1)
    if ($first) { return $first.Trim() }
    return ''
}

function Invoke-Setup {
    Write-Banner 'swappy setup' 'Guided one-time account sign-in'
    Write-Host ''
    $found = @()
    foreach ($h in @('agy', 'codex', 'claude', 'opencode')) {
        $exe = Get-Tool $h
        if ($exe) {
            $found += $h
            Write-Ok ("{0,-10} {1}" -f $h, $exe)
        }
        else {
            Write-Muted ("[-] {0,-10} (not installed)" -f $h)
        }
    }
    $auth = Get-AgyAuthExe -BinDir $bin
    if ($auth) { Write-Ok ("{0,-10} {1}" -f 'agy-auth', $auth) }
    if ($found.Count -eq 0 -and -not $auth) {
        Write-Host ''
        Write-Warn 'No supported CLI found. Install one, then re-run: swappy setup'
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
                    if ($auth) { & $auth login --alias $label }
                    else { Write-Err 'agy-auth not available' }
                }
                'codex'  { Invoke-Script 'codex-as.ps1' @('login', $label) | Out-Null }
                'claude' { Invoke-Script 'claude-as.ps1' @('login', $label) | Out-Null }
                'opencode' {
                    $target = Read-Host '  OpenCode integration id (e.g. opencode, anthropic, openai)'
                    if (-not [string]::IsNullOrWhiteSpace($target)) {
                        & (Get-Tool 'opencode') auth login $target
                        Write-Muted ("Saved. Use: swappy opencode {0} <label-or-id>" -f $target)
                    }
                }
            }
        } while ($true)
    }
    Write-Host ''
    Write-Ok 'Done. Check saved accounts with: swappy list'
}

function Invoke-Doctor {
    Write-Banner ("swappy doctor (v{0})" -f (Get-SwappyVersion)) ("Install dir: {0}" -f $bin)
    Write-Host ''
    foreach ($h in @('agy', 'codex', 'claude', 'opencode')) {
        $exe = Get-Tool $h
        if ($exe) {
            $ver = Get-CliVersionLine $exe
            $verTag = if ($ver) { " ($ver)" } else { '' }
            Write-Ok ("{0,-10} {1}{2}" -f $h, $exe, $verTag)
            switch ($h) {
                'agy' {
                    $a = Get-AgyAuthExe -BinDir $bin
                    if ($a) { Write-Muted ("    switcher : {0}" -f $a) }
                    Write-Muted ("    keyring  : gemini / antigravity")
                }
                'codex' {
                    $root = Join-Path $env:USERPROFILE '.codex-accounts'
                    $cnt = @(Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue).Count
                    Write-Muted ("    homes    : {0} ({1} saved)" -f $root, $cnt)
                }
                'claude' {
                    $root = Join-Path $env:USERPROFILE '.claude-accounts'
                    $cnt = @(Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue).Count
                    Write-Muted ("    homes    : {0} ({1} saved)" -f $root, $cnt)
                }
                'opencode' {
                    Write-Muted ("    db       : {0}" -f (Join-Path $env:USERPROFILE '.local\share\opencode\opencode.db'))
                }
            }
        }
        else {
            Write-Muted ("[-] {0,-10} not installed" -f $h)
        }
    }
    $envCount = @(Get-ChildItem -LiteralPath $store -Recurse -Filter *.dat -ErrorAction SilentlyContinue).Count
    Write-Host ''
    Write-Muted ("env profiles : {0} ({1} saved)" -f $store, $envCount)
    Write-Host ''
}

function Invoke-ListAll {
    $auth = Get-AgyAuthExe -BinDir $bin
    if ($auth) {
        Write-Banner '=== agy ==='
        & $auth list
    }
    foreach ($h in @('codex', 'claude')) {
        if (Get-Tool $h) {
            Write-Banner ("=== {0} ===" -f $h)
            Invoke-Script "$h-as.ps1" @('list') | Out-Null
        }
    }
    if (Get-Tool 'opencode') {
        Write-Banner '=== opencode ==='
        & (Get-Tool 'opencode') auth list
    }
    if (Test-Path -LiteralPath $store) {
        Write-Banner '=== env profiles (generic) ==='
        Invoke-EnvList @()
    }
}

function Invoke-EnvList([string[]] $A) {
    if (-not (Test-Path -LiteralPath $store)) { Write-Muted '(no env profiles)'; return }
    $harnesses = if ($A.Count -gt 0) { Assert-AccountName $A[0]; @($A[0]) }
                 else { @(Get-ChildItem -LiteralPath $store -Directory -ErrorAction SilentlyContinue | ForEach-Object Name) }
    $foundAny = $false
    foreach ($h in $harnesses) {
        $dir = Join-Path $store $h
        if (-not (Test-Path -LiteralPath $dir)) { continue }
        foreach ($f in (Get-ChildItem -LiteralPath $dir -Filter *.dat -ErrorAction SilentlyContinue | Sort-Object Name)) {
            $foundAny = $true
            Write-Host ("  {0,-16} {1}" -f $h, $f.BaseName)
        }
    }
    if (-not $foundAny) { Write-Muted '(no env profiles)' }
}

function Read-EnvProfile([string] $Harness, [string] $Account) {
    Assert-AccountName $Harness
    Assert-AccountName $Account
    $p = Join-Path $store "$Harness\$Account.dat"
    if (-not (Test-Path -LiteralPath $p)) { throw "No env profile: $Harness / $Account" }
    $enc = (Get-Content -LiteralPath $p -Raw).Trim()
    $sec = ConvertTo-SecureString -String $enc
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)
    try { $json = [Runtime.InteropServices.Marshal]::PtrToStringUni($bstr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
    return $json | ConvertFrom-Json
}

function Invoke-Env([string[]] $A) {
    if ($A.Count -eq 0) {
        Write-Host 'Usage: swappy env add|list|show|use|remove ...'
        return
    }
    $op = $A[0].ToLowerInvariant()
    if ($op -in @('list', 'ls')) {
        if ($A.Count -gt 1) { Invoke-EnvList $A[1..($A.Count - 1)] } else { Invoke-EnvList @() }
        return
    }
    if ($op -eq 'show') {
        if ($A.Count -lt 3) { Write-Err 'Usage: swappy env show <harness> <account>'; exit 2 }
        $prof = Read-EnvProfile $A[1] $A[2]
        Write-Info ("{0}/{1} variables (values hidden):" -f $A[1], $A[2])
        foreach ($p in $prof.PSObject.Properties) {
            Write-Host ("    {0}" -f $p.Name)
        }
        return
    }
    if ($op -eq 'add') {
        if ($A.Count -lt 3) { Write-Err 'Usage: swappy env add <harness> <account>'; exit 2 }
        $h = $A[1]; $acct = $A[2]
        Assert-AccountName $h
        Assert-AccountName $acct
        $obj = @{}
        Write-Muted 'Enter NAME=VALUE lines (blank line to finish). Saved DPAPI-encrypted for your Windows user.'
        do {
            $line = Read-Host '  VAR=VALUE'
            if ([string]::IsNullOrWhiteSpace($line)) { break }
            $i = $line.IndexOf('=')
            if ($i -lt 1) { Write-Warn 'Skip: expected NAME=VALUE'; continue }
            $name = $line.Substring(0, $i).Trim()
            $value = $line.Substring($i + 1).Trim()
            Assert-AccountName $name
            $obj[$name] = $value
        } while ($true)
        if ($obj.Count -eq 0) { Write-Warn 'Nothing stored.'; return }
        $dir = Join-Path $store $h
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        $json = $obj | ConvertTo-Json -Compress
        $enc = ConvertTo-SecureString -String $json -AsPlainText -Force | ConvertFrom-SecureString
        $dest = Join-Path $dir "$acct.dat"
        if (Test-Path -LiteralPath $dest) { Copy-Item -LiteralPath $dest -Destination "$dest.bak" -Force }
        Set-Content -LiteralPath $dest -Value $enc -Encoding UTF8
        Write-Ok ("Stored {0}/{1} ({2} variable(s))" -f $h, $acct, $obj.Count)
        return
    }
    if ($op -in @('remove', 'rm')) {
        if ($A.Count -lt 3) { Write-Err 'Usage: swappy env remove <harness> <account>'; exit 2 }
        Assert-AccountName $A[1]
        Assert-AccountName $A[2]
        $p = Join-Path $store "$($A[1])\$($A[2]).dat"
        if (Test-Path -LiteralPath $p) {
            Remove-Item -LiteralPath $p -Force
            Write-Ok ("Removed {0}/{1}" -f $A[1], $A[2])
        }
        else {
            Write-Warn ("No env profile: {0}/{1}" -f $A[1], $A[2])
        }
        return
    }
    if ($op -eq 'use') {
        # PowerShell consumes a literal '--' before $args, so accept both forms.
        $idx = 3
        if ($A.Count -gt 3 -and $A[3] -eq '--') { $idx = 4 }
        if ($A.Count -le $idx) { Write-Err 'Usage: swappy env use <harness> <account> [--] <command> [args...]'; exit 2 }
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
        try {
            & $exe @rest
            $code = $LASTEXITCODE
        }
        finally {
            foreach ($k in $old.Keys) {
                Restore-EnvVar -Name $k -PreviousValue $old[$k]
            }
        }
        exit $code
    }
    Write-Err "Unknown env command: $op"
    exit 2
}

function Invoke-SelfUpdate {
    $normBin = $bin.ToLowerInvariant()
    if ($normBin -like '*\node_modules\*') {
        Write-Info 'Installed via npm. Run: npm install -g swappy-ai@latest'
        return
    }
    if ($normBin -like '*\site-packages\*' -or $normBin -like '*\uv\tools\*') {
        Write-Info 'Installed via Python/pip/uv. Run: pip install -U swappy-ai (or uv tool upgrade swappy-ai)'
        return
    }
    $url = 'https://raw.githubusercontent.com/SANTHAN-KUMAR/swappy/main/get.ps1'
    Write-Info 'Downloading latest release installer...'
    $env:SWAPPY_NO_SETUP = '1'
    try {
        $script = Invoke-RestMethod -Uri $url -UseBasicParsing
        Invoke-Expression $script
    }
    finally {
        Remove-Item Env:SWAPPY_NO_SETUP -ErrorAction SilentlyContinue
    }
}

if ($raw.Count -eq 0 -or $raw[0] -in @('-h', '--help', 'help', '/?', '-?')) { Show-Usage; exit 0 }
if ($raw[0] -in @('-v', '--version', 'version')) { Write-Host ("swappy v{0}" -f (Get-SwappyVersion)); exit 0 }

$cmd = ([string]$raw[0]).ToLowerInvariant()
$rest = @()
if ($raw.Count -gt 1) { $rest = $raw[1..($raw.Count - 1)] }

switch ($cmd) {
    'setup'  { Invoke-Setup; exit 0 }
    'doctor' { Invoke-Doctor; exit 0 }
    'list'   { Invoke-ListAll; exit 0 }
    'ls'     { Invoke-ListAll; exit 0 }
    'env'    { Invoke-Env $rest; exit 0 }
    'update' { Invoke-SelfUpdate; exit 0 }
    'auto' {
        & (Join-Path $bin 'auto-as.ps1') @rest
        exit $LASTEXITCODE
    }
    'agy' {
        & (Join-Path $bin 'agy-as.ps1') @rest
        exit $LASTEXITCODE
    }
    'codex' {
        & (Join-Path $bin 'codex-as.ps1') @rest
        exit $LASTEXITCODE
    }
    'claude' {
        & (Join-Path $bin 'claude-as.ps1') @rest
        exit $LASTEXITCODE
    }
    'opencode' {
        & (Join-Path $bin 'oc-as.ps1') @rest
        exit $LASTEXITCODE
    }
    default { Show-Usage; exit 2 }
}
