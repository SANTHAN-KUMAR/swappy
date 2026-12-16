#requires -Version 5.1
# auto-as - run a CLI; on quota/rate-limit failure, switch account and retry the same chat.
# Zero-touch for print/scripted sessions (which is where a failed turn can be retried).

$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'common.ps1')

$raw = @($args)
$quotaPattern = '(?i)(429|rate[ _-]?limit|quota|exhausted|resource_exhausted|too many requests|usage limit|limit reached|insufficient (credit|quota))'
$maxAttempts = 8

function Show-Usage {
    @'
auto-as - retry a CLI turn on the next account when quota is hit.

  auto-as agy [agy args...]          cycle agy accounts (best quota first)
  auto-as codex [codex args...]      cycle codex account homes
  auto-as claude [claude args...]    cycle claude account configs
  auto-as opencode [args...]         cycle OpenCode provider credentials
    (optional: --target <id> as first arg to restrict to one provider)

Runs ONE command you start; on a quota error it switches account and resumes the same
conversation automatically, without asking you anything.

Best used with print/scripted mode, e.g.:
  auto-as agy -p "finish the migration" --model gemini-3.8-flash-low
  auto-as claude -p "continue" -c
  auto-as codex exec "finish the migration"

Interactive TUI sessions cannot be intercepted mid-turn by any wrapper; there the switch
must happen between turns (swappy <harness> <label> -c).
'@ | Write-Host
}

function Test-QuotaFailure([string] $Text) {
    return $Text -match $quotaPattern
}

function Write-Attempt([int] $N, [string] $Label, [bool] $Retry) {
    $tag = if ($Retry) { 'RESUME' } else { 'START' }
    $note = if ($Retry) { 'same conversation' } else { 'as requested' }
    Write-Styled ("`n  [{0}] {1} as {2} ({3})" -f $N, $tag, $Label, $note) 'Cyan'
}

# ---- agy -------------------------------------------------------------------
function Invoke-AgyAuto([string[]] $UserArgs) {
    $auth = Get-AgyAuthExe -BinDir $PSScriptRoot
    $agy = Get-Tool 'agy'
    if (-not $auth -or -not $agy) { Write-Err 'agy / agy-auth not found.'; exit 1 }

    $json = Invoke-Captured -Exe $auth -Arguments @('list', '--json')
    $data = $null
    try { $data = $json.Joined | ConvertFrom-Json }
    catch { Write-Err 'Could not read agy-auth account list.'; exit 1 }

    $accounts = @($data.data.accounts | Where-Object { $_.stored } | Sort-Object -Property @{
        Expression = {
            $five = if ($_.usage -and $_.usage.five_hour -and $null -ne $_.usage.five_hour.remaining_percent) {
                [double]$_.usage.five_hour.remaining_percent
            } else { 0.0 }
            $week = if ($_.usage -and $_.usage.weekly -and $null -ne $_.usage.weekly.remaining_percent) {
                [double]$_.usage.weekly.remaining_percent
            } else { 0.0 }
            [Math]::Max($five, $week)
        }
    } -Descending)

    if ($accounts.Count -eq 0) { Write-Warn 'No stored agy accounts. Run: swappy setup'; exit 1 }

    $tried = @()
    $n = 0
    foreach ($acct in $accounts) {
        if ($n -ge $maxAttempts) { break }
        $key = if ($acct.alias) { [string]$acct.alias } else { [string]$acct.email }
        $acctId = [string]$acct.id
        if ($tried -contains $acctId) { continue }
        $tried += $acctId
        $null = Invoke-Captured -Exe $auth -Arguments @('switch', $acctId, '--target', 'cli')

        $argsNow = @()
        $resuming = $false
        $hasResumeFlag = @($UserArgs | Where-Object { $_ -match '^(-c|--continue|-r|--resume|--conversation|--conversation=.+)$' }).Count -gt 0
        if ($n -gt 0 -and -not $hasResumeFlag) {
            $argsNow += '-c'
            $resuming = $true
        }
        $argsNow += $UserArgs
        $n++
        Write-Attempt $n $key $resuming
        $r = Invoke-Streaming -Exe $agy -Arguments $argsNow
        if ($r.Code -eq 0 -and -not (Test-QuotaFailure $r.Joined)) {
            Write-Ok ("Done on {0}." -f $key)
            exit 0
        }
        if (-not (Test-QuotaFailure $r.Joined)) {
            Write-Warn 'Failed for a reason other than quota; stopping.'
            exit $r.Code
        }
        Write-Warn ("Quota hit on {0}; switching to next account..." -f $key)
    }
    Write-Err 'All accounts are out of quota. Nothing more to try.'
    exit 1
}

# ---- codex / claude (isolated homes) ---------------------------------------
function Invoke-HomeAuto([string] $Kind, [string[]] $UserArgs) {
    $exe = Get-Tool $Kind
    if (-not $exe) { Write-Err "$Kind not found."; exit 1 }
    $root = if ($Kind -eq 'codex') { Join-Path $env:USERPROFILE '.codex-accounts' } else { Join-Path $env:USERPROFILE '.claude-accounts' }
    $marker = if ($Kind -eq 'codex') { 'auth.json' } else { '.credentials.json' }
    if (-not (Test-Path -LiteralPath $root)) { Write-Warn "No $Kind accounts saved. Run: swappy setup"; exit 1 }

    $homes = @(Get-ChildItem -LiteralPath $root -Directory |
        Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName $marker) } |
        Sort-Object LastWriteTime -Descending)
    if ($homes.Count -eq 0) { Write-Warn "No logged-in $Kind accounts found."; exit 1 }

    $prevCodex = [Environment]::GetEnvironmentVariable('CODEX_HOME')
    $prevClaude = [Environment]::GetEnvironmentVariable('CLAUDE_CONFIG_DIR')
    $n = 0
    try {
        foreach ($homeDir in $homes) {
            if ($n -ge $maxAttempts) { break }
            if ($Kind -eq 'codex') {
                [Environment]::SetEnvironmentVariable('CODEX_HOME', $homeDir.FullName)
                Remove-Item Env:CLAUDE_CONFIG_DIR -ErrorAction SilentlyContinue
            }
            else {
                [Environment]::SetEnvironmentVariable('CLAUDE_CONFIG_DIR', $homeDir.FullName)
                Remove-Item Env:CODEX_HOME -ErrorAction SilentlyContinue
            }

            $argsNow = @()
            $resuming = $false
            if ($n -gt 0) {
                if ($Kind -eq 'codex') {
                    if ($UserArgs -contains 'resume') {
                        $argsNow = @($UserArgs)
                    }
                    elseif ($UserArgs.Count -gt 0 -and $UserArgs[0] -ieq 'exec') {
                        $tailArgs = @()
                        if ($UserArgs.Count -gt 1) { $tailArgs = $UserArgs[1..($UserArgs.Count - 1)] }
                        $argsNow = @('exec', 'resume', '--last') + $tailArgs
                        $resuming = $true
                    }
                    else {
                        $argsNow = @('resume', '--last') + $UserArgs
                        $resuming = $true
                    }
                }
                else {
                    $hasResume = @($UserArgs | Where-Object { $_ -match '^(-c|--continue|-r|--resume)$' }).Count -gt 0
                    if (-not $hasResume) {
                        $argsNow += '-c'
                        $resuming = $true
                    }
                    $isPrint = @($UserArgs | Where-Object { $_ -match '^(-p|--print)$' }).Count -gt 0
                    $hasAllowSwitch = $UserArgs -contains '--allow-account-switch'
                    if ($isPrint -and -not $hasAllowSwitch) {
                        $argsNow += '--allow-account-switch'
                    }
                    $argsNow += $UserArgs
                }
            }
            else {
                $argsNow = @($UserArgs)
            }

            $n++
            Write-Attempt $n $homeDir.Name $resuming
            $r = Invoke-Streaming -Exe $exe -Arguments $argsNow
            if ($r.Code -eq 0 -and -not (Test-QuotaFailure $r.Joined)) {
                Write-Ok ("Done on {0}." -f $homeDir.Name)
                exit 0
            }
            if (-not (Test-QuotaFailure $r.Joined)) {
                Write-Warn 'Failed for a reason other than quota; stopping.'
                exit $r.Code
            }
            Write-Warn ("Quota hit on {0}; switching to next account..." -f $homeDir.Name)
        }
    }
    finally {
        Restore-EnvVar -Name 'CODEX_HOME' -PreviousValue $prevCodex
        Restore-EnvVar -Name 'CLAUDE_CONFIG_DIR' -PreviousValue $prevClaude
    }
    Write-Err "All $Kind accounts are out of quota."
    exit 1
}

# ---- opencode (native credential switch) -----------------------------------
function Invoke-OpenCodeAuto([string[]] $UserArgs) {
    $oc = Get-Tool 'opencode'
    if (-not $oc) { Write-Err 'opencode not found.'; exit 1 }

    $targetFilter = $null
    $passArgs = @()
    $i = 0
    while ($i -lt $UserArgs.Count) {
        if ($UserArgs[$i] -eq '--target' -and ($i + 1) -lt $UserArgs.Count) {
            $targetFilter = [string]$UserArgs[$i + 1]
            $i += 2
            continue
        }
        $passArgs += $UserArgs[$i]
        $i++
    }

    $r = Invoke-Captured -Exe $oc -Arguments @('auth', 'list', '--format', 'json')
    $data = $null
    try { $data = $r.Joined | ConvertFrom-Json }
    catch { Write-Err 'Could not read opencode auth list.'; exit 1 }

    $creds = @()
    foreach ($item in $data) {
        $tid = [string]$item.id
        if ($targetFilter) {
            if ($tid -ine $targetFilter) { continue }
        }
        elseif ($tid.StartsWith('mcp_')) {
            # Skip MCP OAuth tokens when cycling LLM provider accounts.
            continue
        }
        foreach ($c in @($item.connections)) {
            if ($c.type -eq 'credential') {
                $credId = if ($c.id) { [string]$c.id } else { [string]$c.label }
                $label = if ($c.label) { [string]$c.label } else { $credId }
                $creds += [pscustomobject]@{
                    Target  = $tid
                    Cred    = $credId
                    Display = ("{0}/{1} ({2})" -f $tid, $label, $credId)
                }
            }
        }
    }
    if ($creds.Count -eq 0) { Write-Warn 'No saved OpenCode provider credentials. Run: opencode auth login'; exit 1 }

    $n = 0
    foreach ($c in $creds) {
        if ($n -ge $maxAttempts) { break }
        $null = Invoke-Captured -Exe $oc -Arguments @('auth', 'switch', $c.Target, $c.Cred)
        $argsNow = @()
        $resuming = $false
        $hasResume = @($passArgs | Where-Object { $_ -match '^(-c|--continue|-s|--session)$' }).Count -gt 0
        if ($n -gt 0 -and -not $hasResume) {
            $argsNow += '-c'
            $resuming = $true
        }
        $argsNow += $passArgs
        $n++
        Write-Attempt $n $c.Display $resuming
        $run = Invoke-Streaming -Exe $oc -Arguments $argsNow
        if ($run.Code -eq 0 -and -not (Test-QuotaFailure $run.Joined)) {
            Write-Ok ("Done on {0}." -f $c.Display)
            exit 0
        }
        if (-not (Test-QuotaFailure $run.Joined)) {
            Write-Warn 'Failed for a reason other than quota; stopping.'
            exit $run.Code
        }
        Write-Warn ("Quota hit on {0}; switching to next credential..." -f $c.Display)
    }
    Write-Err 'All OpenCode credentials are out of quota.'
    exit 1
}

if ($raw.Count -eq 0 -or $raw[0] -in @('-h', '--help', 'help', '/?', '-?')) { Show-Usage; exit 0 }
if ($raw[0] -in @('-v', '--version', 'version')) { Write-Host ("auto-as v{0}" -f (Get-SwappyVersion)); exit 0 }

$kind = ([string]$raw[0]).ToLowerInvariant()
$rest = @()
if ($raw.Count -gt 1) { $rest = $raw[1..($raw.Count - 1)] }

switch ($kind) {
    'agy'      { Invoke-AgyAuto $rest }
    'codex'    { Invoke-HomeAuto 'codex' $rest }
    'claude'   { Invoke-HomeAuto 'claude' $rest }
    'opencode' { Invoke-OpenCodeAuto $rest }
    default    { Show-Usage; exit 2 }
}
