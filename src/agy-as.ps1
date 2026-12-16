#requires -Version 5.1
# agy-as - launch agy under a chosen account, resuming this folder's conversation.
# Usage: agy-as <account> [agy args...]   |   agy-as list / current / usage / rotate

# Native tools (agy-auth) write notices to stderr. Windows PowerShell 5.1 turns
# native stderr into ErrorRecords; with 'Stop' that aborts the launcher. Keep it
# permissive and check $LASTEXITCODE explicitly instead.
$ErrorActionPreference = 'Continue'

$raw = @($args)

function Show-Usage {
    @'
agy-as - run agy as a chosen account, resuming this folder's last conversation

  agy-as work                          switch CLI to "work", start a NEW conversation
  agy-as work -c                       switch, resume this folder's last conversation
  agy-as work --conversation <id>      switch, resume one exact conversation
  agy-as work -p "summarise repo"      switch, one-off prompt
  agy-as work --model gemini-3.8-flash-high --dangerously-skip-permissions
  agy-as --dry-run work                show what would run, change nothing

  agy-as list                          all accounts + quota
  agy-as current                       which account agy is using now
  agy-as usage [account]               quota groups
  agy-as rotate                        switch to an account with quota left

Notes
  * Default is a fresh chat. Add -c (or --conversation <id>) to continue one.
  * Account switches are machine-wide: agy keeps one credential. Two sessions
    on different accounts will fight over it - use one account at a time.
'@ | Write-Host
}

function Resolve-Agy {
    $cmd = Get-Command agy -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { return $cmd.Source }
    $fallback = Join-Path $env:LOCALAPPDATA 'agy\bin\agy.exe'
    if (Test-Path -LiteralPath $fallback) { return $fallback }
    throw "agy not found on PATH."
}

function Get-AgyAuth {
    # Prefer the copy shipped next to this script (no Node/npm needed).
    $bundled = Join-Path $PSScriptRoot 'agy-auth.exe'
    if (Test-Path -LiteralPath $bundled) { return $bundled }
    foreach ($name in @('agy-auth.exe', 'agy-auth.cmd', 'agy-auth')) {
        $c = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($c) { return $c.Source }
    }
    throw "agy-auth not found. Run install.ps1 first (or: npm i -g @fikrilal/agy-auth)."
}

function Invoke-NativeCapture {
    param([string] $Exe, [string[]] $Arguments)
    $lines = & $Exe @Arguments 2>&1
    $code = $LASTEXITCODE
    $text = @($lines | ForEach-Object {
        if ($_ -is [System.Management.Automation.ErrorRecord]) { $_.Exception.Message } else { [string]$_ }
    })
    return [pscustomobject]@{ Code = $code; Text = $text }
}

if ($raw.Count -eq 0 -or $raw[0] -in @('-h', '--help', 'help', '/?', '-?')) {
    Show-Usage
    exit 0
}

# ---- passthrough: anything agy-auth itself owns ----------------------------
$head = ([string]$raw[0]).ToLowerInvariant()
if ($head -in @('list', 'ls', 'current', 'status', 'usage', 'rotate', 'clean', 'version', 'path', 'paths', 'export', 'import', 'add', 'login', 'alias')) {
    $rest = @()
    if ($raw.Count -gt 1) { $rest = $raw[1..($raw.Count - 1)] }
    $auth = Get-AgyAuth
    $r = Invoke-NativeCapture -Exe $auth -Arguments @(@($head) + $rest)
    $r.Text | ForEach-Object { Write-Host $_ }
    exit $r.Code
}

# ---- account = first non-flag token; everything else is a flag/arg ---------
$account = $null
$tail = New-Object System.Collections.Generic.List[string]
foreach ($a in $raw) {
    $s = [string]$a
    if (-not $account -and $s.Length -gt 0 -and -not $s.StartsWith('-')) { $account = $s; continue }
    $tail.Add($s)
}
if (-not $account) {
    Show-Usage
    exit 2
}

$dryRun = $false
$newChat = $false
$pass = New-Object System.Collections.Generic.List[string]
foreach ($a in $tail) {
    if ($a -match '^(--dry-run|--whatif|-WhatIf)$') { $dryRun = $true; continue }
    if ($a -match '^(--new|-new|--fresh|-fresh)$') { $newChat = $true; continue }
    if ($a -eq '--') { continue }
    $pass.Add($a)
}

# Default is a NEW conversation. Resume only when you ask for it with -c/--continue
# or an explicit --conversation <id>. Those flags are forwarded to agy untouched.
$resuming = $false
foreach ($a in $pass) {
    if ($a -match '^(-c|--continue|--conversation|--conversation=.+)$') { $resuming = $true; break }
}

$final = New-Object System.Collections.Generic.List[string]
foreach ($a in $pass) { $final.Add($a) }

$agy = Resolve-Agy

if ($dryRun) {
    $why = if ($resuming) { 'yes (you passed -c / --continue / --conversation)' } else { 'no (new conversation - default)' }
    Write-Host ("account : {0}" -f $account)
    Write-Host ("folder  : {0}" -f (Get-Location).Path)
    Write-Host ("resume  : {0}" -f $why)
    Write-Host ("command : agy {0}" -f ($final -join ' '))
    exit 0
}

# ---- switch, then launch ---------------------------------------------------
$auth = Get-AgyAuth
$sw = Invoke-NativeCapture -Exe $auth -Arguments @('switch', $account, '--target', 'cli')
if ($sw.Code -ne 0) {
    $sw.Text | Where-Object { $_ } | ForEach-Object { Write-Host $_ }
    Write-Host ("agy-as: could not switch to '{0}' (see agy-auth list)." -f $account) -ForegroundColor Red
    exit 1
}
$who = $sw.Text | Where-Object { $_ -match 'Switched to' } | Select-Object -First 1
if ($who) { Write-Host $who -ForegroundColor DarkGray }
if ($resuming) { Write-Host "  resuming this folder's last conversation (-c)." -ForegroundColor DarkGray }
else { Write-Host "  starting a new conversation (add -c to resume this folder's last chat)." -ForegroundColor DarkGray }

& $agy @final
exit $LASTEXITCODE
