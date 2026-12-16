#requires -Version 5.1
# codex-as - launch Codex under a named account (isolated CODEX_HOME).
# Usage: codex-as <account> [codex args...] | codex-as login <account> | codex-as list

$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'common.ps1')

$usage = @'
codex-as - run Codex as a named account (separate CODEX_HOME per account)

  codex-as work                        run codex as "work"
  codex-as work resume --last          resume last session as "work"
  codex-as login work                  sign "work" in (one time)
  codex-as list                        saved accounts
  codex-as status work                 login status for "work"
  codex-as remove work                 delete that account's local home

Notes
  * Each account has its own CODEX_HOME: %USERPROFILE%\.codex-accounts\<name>
  * No global swap - two terminals can use different accounts at the same time.
  * config.toml is copied from ~/.codex on first use (auth is not copied).
'@

$code = 0
Invoke-IsolatedCli `
    -CliName 'codex' `
    -DisplayName 'Codex' `
    -ScriptName 'codex-as' `
    -EnvVar 'CODEX_HOME' `
    -RootDir (Join-Path $env:USERPROFILE '.codex-accounts') `
    -MarkerFile 'auth.json' `
    -SeedSubdir '.codex' `
    -SeedFiles @('config.toml') `
    -LoginArgs @('login') `
    -StatusArgs @('login', 'status') `
    -UsageText $usage `
    -RawArgs @($args) `
    -ExitCode ([ref]$code)

exit $code
