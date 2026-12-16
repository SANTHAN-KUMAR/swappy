#requires -Version 5.1
# auto-as - run a CLI; on quota/rate-limit failure, switch account and retry the same chat.
# Zero-touch for print/scripted sessions (which is where a failed turn can be retried).

$ErrorActionPreference = 'Continue'
$raw = @($args)
$bin = $PSScriptRoot
$quotaPattern = '(?i)(429|rate[ _-]?limit|quota|exhausted|resource_exhausted|too many requests|usage limit|limit reached|insufficient (credit|quota))'
$maxAttempts = 8

function Show-Usage {
@'
auto-as - retry a CLI turn on the next account when quota is hit.

  auto-as agy [agy args...]          cycle agy accounts (best quota first)
  auto-as codex [codex args...]      cycle codex account homes
  auto-as claude [claude args...]    cycle claude account configs
  auto-as opencode [args...]         cycle OpenCode provider credentials

Runs ONE command you start; on a quota error it switches account and resumes the same
conversation automatically, without asking you anything.

Best used with print/scripted mode, e.g.:
  auto-as agy -p "finish the migration" --model gemini-3.8-flash-low
  auto-as claude -p "continue" -c

Interactive TUI sessions cannot be intercepted mid-turn by any wrapper; there the switch
must happen between turns (ai-as <harness> <label> -c).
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

function Invoke-Captured([string] $Exe, [string[]] $Arguments) {
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $lines = & $Exe @Arguments 2>&1
    $code = $LASTEXITCODE
    $ErrorActionPreference = $prev
    $text = @($lines | ForEach-Object {
        if ($_ -is [System.Management.Automation.ErrorRecord]) { $_.Exception.Message } else { [string]$_ }
    })
    return [pscustomobject]@{ Code = $code; Text = $text; Joined = ($text -join "`n") }
}

function Test-QuotaFailure([string] $Text) { return $Text -match $quotaPattern }

function Write-Attempt([int] $N, [string] $Label, [bool] $Retry) {
    $tag = if ($Retry) { 'RESUME' } else { 'START' }
    Write-Host ("`n  [{0}] {1} as {2} ({3})" -f $N, $tag, $Label, $(if ($Retry) { 'same conversation' } else { 'as requested' })) -ForegroundColor Cyan
}

# ---- agy -------------------------------------------------------------------
function Invoke-AgyAuto([string[]] $UserArgs) {
    $auth = Get-AgyAuthExe
    $agy = Get-Tool 'agy'
    if (-not $auth -or -not $agy) { Write-Host 'agy / agy-auth not found.' -ForegroundColor Red; exit 1 }

    $json = Invoke-Captured $auth @('list', '--json')
    $data = $null
    try { $data = $json.Joined | ConvertFrom-Json } catch { Write-Host 'Could not read agy-auth account list.' -ForegroundColor Red; exit 1 }
    $accounts = @($data.data.accounts | Where-Object { $_.stored } | Sort-Object -Property @{
        Expression = {
            $five = [double]($_.usage.five_hour.remaining_percent)
            $week = [double]($_.usage.weekly.remaining_percent)
            [Math]::Max($five, $week)
        }
    } -Descending)
    if ($accounts.Count -eq 0) { Write-Host 'No stored agy accounts. Run: ai-as setup' -ForegroundColor Yellow; exit 1 }

    $tried = @()
    $n = 0
    foreach ($acct in $accounts) {
        if ($n -ge $maxAttempts) { break }
        $key = if ($acct.alias) { $acct.alias } else { $acct.email }
        if ($tried -contains [string]$acct.id) { continue }
        $tried += [string]$acct.id
        $null = Invoke-Captured $auth @('switch', [string]$acct.id, '--target', 'cli')

        $argsNow = @()
        $resuming = $false
        if ($n -gt 0 -and -not ($UserArgs -match '^(-c|--continue|--conversation|--conversation=.+)$')) {
            $argsNow += '-c'
            $resuming = $true
        }
        $argsNow += $UserArgs
        $n++
        Write-Attempt $n $key $resuming
        $r = Invoke-Captured $agy $argsNow
        $r.Text | ForEach-Object { Write-Host $_ }
        if ($r.Code -eq 0 -and -not (Test-QuotaFailure $r.Joined)) {
            Write-Host ("`n  Done on {0}." -f $key) -ForegroundColor Green
            exit 0
        }
        if (-not (Test-QuotaFailure $r.Joined)) {
            Write-Host "`n  Failed for a reason other than quota; stopping." -ForegroundColor Yellow
            exit $r.Code
        }
        Write-Host ("  Quota hit on {0}; switching to next account..." -f $key) -ForegroundColor Yellow
    }
    Write-Host "`n  All accounts are out of quota. Nothing more to try." -ForegroundColor Red
    exit 1
}

# ---- codex / claude (isolated homes) ---------------------------------------
function Invoke-HomeAuto([string] $Kind, [string[]] $UserArgs) {
    $exe = Get-Tool $Kind
    if (-not $exe) { Write-Host "$Kind not found." -ForegroundColor Red; exit 1 }
    $root = if ($Kind -eq 'codex') { Join-Path $env:USERPROFILE '.codex-accounts' } else { Join-Path $env:USERPROFILE '.claude-accounts' }
    $marker = if ($Kind -eq 'codex') { 'auth.json' } else { '.credentials.json' }
    if (-not (Test-Path -LiteralPath $root)) { Write-Host "No $Kind accounts saved. Run: ai-as setup" -ForegroundColor Yellow; exit 1 }
    $homes = @(Get-ChildItem -LiteralPath $root -Directory | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName $marker) } | Sort-Object LastWriteTime -Descending)
    if ($homes.Count -eq 0) { Write-Host "No logged-in $Kind accounts found." -ForegroundColor Yellow; exit 1 }

    $n = 0
    foreach ($home in $homes) {
        if ($n -ge $maxAttempts) { break }
        if ($Kind -eq 'codex') { $env:CODEX_HOME = $home.FullName; Remove-Item Env:CLAUDE_CONFIG_DIR -ErrorAction SilentlyContinue }
        else { $env:CLAUDE_CONFIG_DIR = $home.FullName; Remove-Item Env:CODEX_HOME -ErrorAction SilentlyContinue }
        $argsNow = @()
        $resuming = $false
        if ($n -gt 0) {
            if ($Kind -eq 'codex') { $argsNow += 'resume' } else { $argsNow += '-c' }
            $resuming = $true
        }
        $argsNow += $UserArgs
        $n++
        Write-Attempt $n $home.Name $resuming
        $r = Invoke-Captured $exe $argsNow
        $r.Text | ForEach-Object { Write-Host $_ }
        if ($r.Code -eq 0 -and -not (Test-QuotaFailure $r.Joined)) {
            Write-Host ("`n  Done on {0}." -f $home.Name) -ForegroundColor Green
            exit 0
        }
        if (-not (Test-QuotaFailure $r.Joined)) { Write-Host "`n  Failed for a reason other than quota; stopping." -ForegroundColor Yellow; exit $r.Code }
        Write-Host ("  Quota hit on {0}; switching to next account..." -f $home.Name) -ForegroundColor Yellow
    }
    Write-Host "`n  All $Kind accounts are out of quota." -ForegroundColor Red
    exit 1
}

# ---- opencode (native credential switch) -----------------------------------
function Invoke-OpenCodeAuto([string[]] $UserArgs) {
    $oc = Get-Tool 'opencode'
    if (-not $oc) { Write-Host 'opencode not found.' -ForegroundColor Red; exit 1 }
    $r = Invoke-Captured $oc @('auth', 'list', '--format', 'json')
    $data = $null
    try { $data = $r.Joined | ConvertFrom-Json } catch { Write-Host 'Could not read opencode auth list.' -ForegroundColor Red; exit 1 }
    $creds = @()
    foreach ($i in $data) {
        foreach ($c in @($i.connections)) {
            if ($c.type -eq 'credential') { $creds += [pscustomobject]@{ Target = [string]$i.id; Cred = if ($c.id) { [string]$c.id } else { [string]$c.label }; Label = if ($c.label) { [string]$c.label } else { [string]$c.id } } }
        }
    }
    if ($creds.Count -eq 0) { Write-Host 'No saved OpenCode credentials. Run: opencode auth login' -ForegroundColor Yellow; exit 1 }

    $n = 0
    foreach ($c in $creds) {
        if ($n -ge $maxAttempts) { break }
        $null = Invoke-Captured $oc @('auth', 'switch', $c.Target, $c.Cred)
        $argsNow = @()
        $resuming = $false
        if ($n -gt 0) { $argsNow += '-c'; $resuming = $true }
        $argsNow += $UserArgs
        $n++
        Write-Attempt $n $c.Label $resuming
        $run = Invoke-Captured $oc $argsNow
        $run.Text | ForEach-Object { Write-Host $_ }
        if ($run.Code -eq 0 -and -not (Test-QuotaFailure $run.Joined)) { Write-Host ("`n  Done on {0}." -f $c.Label) -ForegroundColor Green; exit 0 }
        if (-not (Test-QuotaFailure $run.Joined)) { Write-Host "`n  Failed for a reason other than quota; stopping." -ForegroundColor Yellow; exit $run.Code }
        Write-Host ("  Quota hit on {0}; switching to next credential..." -f $c.Label) -ForegroundColor Yellow
    }
    Write-Host "`n  All OpenCode credentials are out of quota." -ForegroundColor Red
    exit 1
}

if ($raw.Count -eq 0 -or $raw[0] -in @('-h', '--help', 'help')) { Show-Usage; exit 0 }
$kind = ([string]$raw[0]).ToLowerInvariant()
$rest = @()
if ($raw.Count -gt 1) { $rest = $raw[1..($raw.Count - 1)] }

switch ($kind) {
    'agy' { Invoke-AgyAuto $rest }
    'codex' { Invoke-HomeAuto 'codex' $rest }
    'claude' { Invoke-HomeAuto 'claude' $rest }
    'opencode' { Invoke-OpenCodeAuto $rest }
    default { Show-Usage; exit 2 }
}
