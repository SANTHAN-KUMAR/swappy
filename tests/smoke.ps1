#requires -Version 5.1
# Basic repository smoke test: every PowerShell file must parse, and ai-as must answer help.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$fail = 0

Get-ChildItem -LiteralPath $root -Recurse -Filter *.ps1 | ForEach-Object {
    $tokens = $null; $errors = $null
    [System.Management.Automation.Language.Parser]::ParseFile($_.FullName, [ref]$tokens, [ref]$errors) | Out-Null
    if ($errors.Count -gt 0) {
        Write-Host ("FAIL {0}: {1}" -f $_.FullName, $errors[0].Message) -ForegroundColor Red
        $script:fail++
    }
    else { Write-Host ("OK   {0}" -f $_.FullName.Substring($root.Length + 1)) -ForegroundColor DarkGray }
}

$help = (& (Join-Path $root 'src\ai-as.ps1') --help *>&1 | Out-String)
if (-not ($help -match 'ai-as - switch accounts')) { Write-Host 'FAIL ai-as help' -ForegroundColor Red; $fail++ }
$autoHelp = (& (Join-Path $root 'src\auto-as.ps1') --help *>&1 | Out-String)
if (-not ($autoHelp -match 'auto-as - retry a CLI turn')) { Write-Host 'FAIL auto-as help' -ForegroundColor Red; $fail++ }

if ($fail -gt 0) { throw "$fail smoke test(s) failed" }
Write-Host 'All smoke tests passed.' -ForegroundColor Green
