#requires -Version 5.1
# Basic repository smoke test: every PowerShell file must parse, and all CLIs must answer help/version.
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

$checks = @(
    @{ Script = 'src\ai-as.ps1';     Expect = 'ai-as v' },
    @{ Script = 'src\auto-as.ps1';   Expect = 'auto-as - retry a CLI turn' },
    @{ Script = 'src\agy-as.ps1';    Expect = 'agy-as - run agy' },
    @{ Script = 'src\codex-as.ps1';  Expect = 'codex-as - run Codex' },
    @{ Script = 'src\claude-as.ps1'; Expect = 'claude-as - run Claude Code' },
    @{ Script = 'src\oc-as.ps1';     Expect = 'oc-as - run OpenCode' }
)

foreach ($c in $checks) {
    $out = (& (Join-Path $root $c.Script) --help *>&1 | Out-String)
    if ($out -notmatch [regex]::Escape($c.Expect)) {
        Write-Host ("FAIL {0} --help" -f $c.Script) -ForegroundColor Red
        $fail++
    }
    $ver = (& (Join-Path $root $c.Script) --version *>&1 | Out-String)
    if ($ver -notmatch 'v\d+\.\d+\.\d+') {
        Write-Host ("FAIL {0} --version" -f $c.Script) -ForegroundColor Red
        $fail++
    }
}

$nodeCmd = Get-Command node -ErrorAction SilentlyContinue
if ($nodeCmd) {
    $nver = (& $nodeCmd.Source (Join-Path $root 'bin\ai-as.js') --version *>&1 | Out-String)
    if ($nver -notmatch 'ai-as v\d+\.\d+\.\d+') { Write-Host 'FAIL node bin/ai-as.js --version' -ForegroundColor Red; $fail++ }
    else { Write-Host 'OK   bin\ai-as.js --version' -ForegroundColor DarkGray }
}

$pyCmd = Get-Command python -ErrorAction SilentlyContinue
if ($pyCmd) {
    $env:PYTHONPATH = $root
    try {
        $pver = (& $pyCmd.Source -m ai_cli_account_switcher --version *>&1 | Out-String)
        if ($pver -notmatch 'ai-as v\d+\.\d+\.\d+') { Write-Host 'FAIL python -m ai_cli_account_switcher --version' -ForegroundColor Red; $fail++ }
        else { Write-Host 'OK   python -m ai_cli_account_switcher --version' -ForegroundColor DarkGray }
    }
    finally {
        Remove-Item Env:PYTHONPATH -ErrorAction SilentlyContinue
    }
}

if ($fail -gt 0) { throw "$fail smoke test(s) failed" }
Write-Host 'All smoke tests passed.' -ForegroundColor Green
