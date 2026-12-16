#requires -Version 5.1
# claude-as - launch Claude Code under a named account (isolated CLAUDE_CONFIG_DIR).
# Usage: claude-as <account> [claude args...] | claude-as login <account> | claude-as list

$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'common.ps1')

$usage = @'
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
'@

$code = 0
Invoke-IsolatedCli `
    -CliName 'claude' `
    -DisplayName 'Claude Code' `
    -ScriptName 'claude-as' `
    -EnvVar 'CLAUDE_CONFIG_DIR' `
    -RootDir (Join-Path $env:USERPROFILE '.claude-accounts') `
    -MarkerFile '.credentials.json' `
    -SeedSubdir '.claude' `
    -SeedFiles @('settings.json', 'settings.local.json') `
    -LoginArgs @('auth', 'login') `
    -StatusArgs @('auth', 'status') `
    -UsageText $usage `
    -RawArgs @($args) `
    -ExitCode ([ref]$code)

exit $code
