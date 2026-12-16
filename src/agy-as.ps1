#requires -Version 5.1
# agy-as - launch agy under a chosen account, with optional conversation resume.
# Usage: agy-as <account> [agy args...]   |   agy-as list / current / usage / rotate

$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'common.ps1')

$raw = @($args)

function Show-Usage {
    @'
agy-as - run agy as a chosen account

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
  agy-as login [--alias <name>]        sign in a new account
  agy-as remove <account>              remove a stored account

Notes
  * Default is a fresh chat. Add -c (or --conversation <id>) to continue one.
  * Account switches are machine-wide: agy keeps one credential. Two sessions
    on different accounts will fight over it - use one account at a time.
'@ | Write-Host
}

function Resolve-Agy {
    $cmd = Get-Tool 'agy'
    if ($cmd) { return $cmd }
    $fallback = Join-Path $env:LOCALAPPDATA 'agy\bin\agy.exe'
    if (Test-Path -LiteralPath $fallback) { return $fallback }
    throw "agy not found on PATH."
}

if ($raw.Count -eq 0 -or $raw[0] -in @('-h', '--help', 'help', '/?', '-?')) {
    Show-Usage
    exit 0
}

if ($raw[0] -in @('-v', '--version')) {
    Write-Host ("agy-as v{0}" -f (Get-SwappyVersion))
    exit 0
}

# ---- passthrough: commands owned by agy-auth -------------------------------
$head = ([string]$raw[0]).ToLowerInvariant()
$authCommands = @(
    'list', 'ls', 'current', 'status', 'usage', 'rotate', 'clean',
    'version', 'path', 'paths', 'export', 'import', 'add', 'login',
    'alias', 'remove', 'rm'
)
if ($head -in $authCommands) {
    $rest = @()
    if ($raw.Count -gt 1) { $rest = $raw[1..($raw.Count - 1)] }
    $auth = Get-AgyAuthExe -BinDir $PSScriptRoot
    if (-not $auth) { throw "agy-auth not found. Re-run installer or check vendor\agy-auth.exe." }
    $r = Invoke-Captured -Exe $auth -Arguments @(@($head) + $rest)
    $r.Text | ForEach-Object { Write-Host $_ }
    exit $r.Code
}

# ---- account = first non-flag token; everything else is forwarded ----------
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
$pass = New-Object System.Collections.Generic.List[string]
foreach ($a in $tail) {
    if ($a -match '^(--dry-run|--whatif|-WhatIf)$') { $dryRun = $true; continue }
    if ($a -match '^(--new|-new|--fresh|-fresh)$') { continue }
    if ($a -eq '--') { continue }
    $pass.Add($a)
}

$resuming = $false
foreach ($a in $pass) {
    if ($a -match '^(-c|--continue|-r|--resume|--conversation|--conversation=.+)$') {
        $resuming = $true
        break
    }
}

$final = $pass.ToArray()
$agy = Resolve-Agy

if ($dryRun) {
    $why = if ($resuming) { 'yes (resume flag provided)' } else { 'no (new conversation - default)' }
    Write-Host ("account : {0}" -f $account)
    Write-Host ("folder  : {0}" -f (Get-Location).Path)
    Write-Host ("resume  : {0}" -f $why)
    Write-Host ("command : agy {0}" -f ($final -join ' '))
    exit 0
}

# ---- switch, then launch ---------------------------------------------------
$auth = Get-AgyAuthExe -BinDir $PSScriptRoot
if (-not $auth) { throw "agy-auth not found. Re-run installer or check vendor\agy-auth.exe." }
$sw = Invoke-Captured -Exe $auth -Arguments @('switch', $account, '--target', 'cli')
if ($sw.Code -ne 0) {
    $sw.Text | Where-Object { $_ } | ForEach-Object { Write-Host $_ }
    Write-Err ("agy-as: could not switch to '{0}' (run 'agy-as list' to see saved accounts)." -f $account)
    exit 1
}
$who = $sw.Text | Where-Object { $_ -match 'Switched to' } | Select-Object -First 1
if ($who) { Write-Muted $who.Trim() }
if ($resuming) { Write-Muted "resuming conversation." }
else { Write-Muted "starting a new conversation (add -c to resume this folder's last chat)." }

& $agy @final
exit $LASTEXITCODE
