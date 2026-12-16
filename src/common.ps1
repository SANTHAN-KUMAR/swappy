#requires -Version 5.1
# common.ps1 - shared helpers for ai-cli-account-switcher wrappers.

$script:AiAsVersion = '1.1.0'

function Get-AiAsVersion {
    return $script:AiAsVersion
}

function Test-ColorEnabled {
    return [string]::IsNullOrEmpty($env:NO_COLOR)
}

function Write-Styled {
    param(
        [string] $Message = '',
        [string] $Color = 'Gray',
        [switch] $NoNewline
    )
    if (Test-ColorEnabled) {
        if ($NoNewline) { Write-Host $Message -ForegroundColor $Color -NoNewline }
        else { Write-Host $Message -ForegroundColor $Color }
    }
    else {
        if ($NoNewline) { Write-Host $Message -NoNewline }
        else { Write-Host $Message }
    }
}

function Write-Banner {
    param(
        [string] $Title,
        [string] $Subtitle = ''
    )
    Write-Styled ''
    Write-Styled ("  {0}" -f $Title) 'Cyan'
    if ($Subtitle) {
        Write-Styled ("  {0}" -f $Subtitle) 'DarkGray'
    }
}

function Write-Ok([string] $Message) { Write-Styled ("  [+] {0}" -f $Message) 'Green' }
function Write-Info([string] $Message) { Write-Styled ("  [*] {0}" -f $Message) 'Cyan' }
function Write-Warn([string] $Message) { Write-Styled ("  [!] {0}" -f $Message) 'Yellow' }
function Write-Err([string] $Message) { Write-Styled ("  [x] {0}" -f $Message) 'Red' }
function Write-Muted([string] $Message) { Write-Styled ("  {0}" -f $Message) 'DarkGray' }

function Get-Tool {
    param([Parameter(Mandatory = $true)] [string] $Name)
    $c = Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c) { return $c.Source }
    return $null
}

function Get-AgyAuthExe {
    param([string] $BinDir = $PSScriptRoot)
    foreach ($candidate in @('agy-auth.exe', 'agy-auth.cmd')) {
        $local = Join-Path $BinDir $candidate
        if (Test-Path -LiteralPath $local) { return $local }
    }
    # Search PATH in directory order so test shims or user overrides take precedence.
    $onPath = Get-Command 'agy-auth' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($onPath) { return $onPath.Source }
    $repoVendor = Join-Path (Split-Path -Parent $BinDir) 'vendor\agy-auth.exe'
    if (Test-Path -LiteralPath $repoVendor) { return $repoVendor }
    return $null
}

function Invoke-Captured {
    param(
        [Parameter(Mandatory = $true)] [string] $Exe,
        [string[]] $Arguments = @()
    )
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $lines = & $Exe @Arguments 2>&1
        $code = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $prev
    }
    $text = @($lines | ForEach-Object {
        if ($_ -is [System.Management.Automation.ErrorRecord]) { $_.Exception.Message } else { [string]$_ }
    })
    return [pscustomobject]@{
        Code   = $code
        Text   = $text
        Joined = ($text -join "`n")
    }
}

function Invoke-Streaming {
    param(
        [Parameter(Mandatory = $true)] [string] $Exe,
        [string[]] $Arguments = @()
    )
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $captured = New-Object System.Collections.Generic.List[string]
    try {
        & $Exe @Arguments 2>&1 | ForEach-Object {
            $line = if ($_ -is [System.Management.Automation.ErrorRecord]) { $_.Exception.Message } else { [string]$_ }
            $captured.Add($line)
            Write-Host $line
        }
        $code = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $prev
    }
    $arr = $captured.ToArray()
    return [pscustomobject]@{
        Code   = $code
        Text   = $arr
        Joined = ($arr -join "`n")
    }
}

function Assert-AccountName {
    param([Parameter(Mandatory = $true)] [string] $Name)
    if ($Name -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$') {
        throw "Invalid name '$Name'. Use 1-64 characters: letters, numbers, '.', '-', '_' (must start with a letter or digit)."
    }
}

function Restore-EnvVar {
    param(
        [Parameter(Mandatory = $true)] [string] $Name,
        $PreviousValue
    )
    if ($null -eq $PreviousValue) {
        Remove-Item ("Env:{0}" -f $Name) -ErrorAction SilentlyContinue
    }
    else {
        [Environment]::SetEnvironmentVariable($Name, [string]$PreviousValue)
    }
}

function Invoke-IsolatedCli {
    param(
        [Parameter(Mandatory = $true)] [string] $CliName,
        [Parameter(Mandatory = $true)] [string] $DisplayName,
        [Parameter(Mandatory = $true)] [string] $ScriptName,
        [Parameter(Mandatory = $true)] [string] $EnvVar,
        [Parameter(Mandatory = $true)] [string] $RootDir,
        [Parameter(Mandatory = $true)] [string] $MarkerFile,
        [Parameter(Mandatory = $true)] [string] $SeedSubdir,
        [string[]] $SeedFiles = @(),
        [string[]] $LoginArgs = @('login'),
        [string[]] $StatusArgs = @('login', 'status'),
        [string] $UsageText = '',
        [string[]] $RawArgs = @(),
        [ref] $ExitCode
    )

    $setExit = {
        param([int] $Code)
        if ($ExitCode) { $ExitCode.Value = $Code }
    }

    if ($RawArgs.Count -eq 0 -or $RawArgs[0] -in @('-h', '--help', 'help', '/?', '-?')) {
        Write-Host $UsageText
        & $setExit 0
        return
    }

    if ($RawArgs[0] -in @('-v', '--version', 'version')) {
        Write-Host ("{0} v{1}" -f $ScriptName, (Get-AiAsVersion))
        & $setExit 0
        return
    }

    $head = [string]$RawArgs[0]

    if ($head -ieq 'list' -or $head -ieq 'ls') {
        if (-not (Test-Path -LiteralPath $RootDir)) {
            Write-Muted ("(no {0} accounts yet)  Use: {1} login <name>" -f $DisplayName, $ScriptName)
            & $setExit 0
            return
        }
        $dirs = @(Get-ChildItem -LiteralPath $RootDir -Directory -ErrorAction SilentlyContinue | Sort-Object Name)
        if ($dirs.Count -eq 0) {
            Write-Muted ("(no {0} accounts yet)  Use: {1} login <name>" -f $DisplayName, $ScriptName)
            & $setExit 0
            return
        }
        foreach ($d in $dirs) {
            $hasAuth = Test-Path -LiteralPath (Join-Path $d.FullName $MarkerFile)
            $mark = if ($hasAuth) { 'ready        ' } else { 'not logged in' }
            $color = if ($hasAuth) { 'Green' } else { 'Yellow' }
            if (Test-ColorEnabled) {
                Write-Host ("  {0,-18} " -f $d.Name) -NoNewline
                Write-Host $mark -ForegroundColor $color -NoNewline
                Write-Host ("   {0}" -f $d.FullName) -ForegroundColor DarkGray
            }
            else {
                Write-Host ("  {0,-18} {1}   {2}" -f $d.Name, $mark, $d.FullName)
            }
        }
        & $setExit 0
        return
    }

    if ($head -ieq 'remove' -or $head -ieq 'rm') {
        if ($RawArgs.Count -lt 2) {
            Write-Err ("Usage: {0} remove <name>" -f $ScriptName)
            & $setExit 2
            return
        }
        $name = [string]$RawArgs[1]
        Assert-AccountName $name
        $dir = Join-Path $RootDir $name
        if (-not (Test-Path -LiteralPath $dir)) {
            Write-Err ("No such {0} account: {1}" -f $DisplayName, $name)
            & $setExit 1
            return
        }
        Remove-Item -LiteralPath $dir -Recurse -Force
        Write-Ok ("Removed {0} ({1})" -f $name, $dir)
        & $setExit 0
        return
    }

    $ensureAccountHome = {
        param([string] $AccountName)
        Assert-AccountName $AccountName
        $dir = Join-Path $RootDir $AccountName
        if (-not (Test-Path -LiteralPath $dir)) {
            New-Item -ItemType Directory -Force -Path $dir | Out-Null
            foreach ($f in $SeedFiles) {
                $src = Join-Path $env:USERPROFILE (Join-Path $SeedSubdir $f)
                if (Test-Path -LiteralPath $src) {
                    Copy-Item -LiteralPath $src -Destination (Join-Path $dir $f) -Force
                }
            }
            Write-Muted ("created account home: {0}" -f $dir)
        }
        return $dir
    }

    $resolveCli = {
        $c = Get-Tool $CliName
        if (-not $c) { throw "$CliName not found on PATH." }
        return $c
    }

    if ($head -ieq 'status') {
        if ($RawArgs.Count -lt 2) {
            Write-Err ("Usage: {0} status <name>" -f $ScriptName)
            & $setExit 2
            return
        }
        $name = [string]$RawArgs[1]
        Assert-AccountName $name
        $dir = Join-Path $RootDir $name
        if (-not (Test-Path -LiteralPath $dir)) {
            Write-Err ("No such {0} account: {1}. Run: {2} login {1}" -f $DisplayName, $name, $ScriptName)
            & $setExit 1
            return
        }
        $exe = & $resolveCli
        $prevVal = [Environment]::GetEnvironmentVariable($EnvVar)
        [Environment]::SetEnvironmentVariable($EnvVar, $dir)
        try {
            & $exe @StatusArgs
            & $setExit $LASTEXITCODE
            return
        }
        finally {
            Restore-EnvVar -Name $EnvVar -PreviousValue $prevVal
        }
    }

    if ($head -ieq 'login') {
        if ($RawArgs.Count -lt 2) {
            Write-Err ("Usage: {0} login <name>" -f $ScriptName)
            & $setExit 2
            return
        }
        $name = [string]$RawArgs[1]
        $dir = & $ensureAccountHome $name
        $exe = & $resolveCli
        $prevVal = [Environment]::GetEnvironmentVariable($EnvVar)
        [Environment]::SetEnvironmentVariable($EnvVar, $dir)
        try {
            & $exe @LoginArgs
            & $setExit $LASTEXITCODE
            return
        }
        finally {
            Restore-EnvVar -Name $EnvVar -PreviousValue $prevVal
        }
    }

    # Default: <script> <account> [cli args...]
    $account = $head
    $rest = @()
    if ($RawArgs.Count -gt 1) { $rest = $RawArgs[1..($RawArgs.Count - 1)] }
    $dir = & $ensureAccountHome $account
    if (-not (Test-Path -LiteralPath (Join-Path $dir $MarkerFile))) {
        Write-Warn ("No login for '{0}' yet. Run: {1} login {0}" -f $account, $ScriptName)
    }
    $exe = & $resolveCli
    $prevVal = [Environment]::GetEnvironmentVariable($EnvVar)
    [Environment]::SetEnvironmentVariable($EnvVar, $dir)
    try {
        & $exe @rest
        & $setExit $LASTEXITCODE
        return
    }
    finally {
        Restore-EnvVar -Name $EnvVar -PreviousValue $prevVal
    }
}
