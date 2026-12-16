[CmdletBinding()]
param(
    [string] $InstallDir = (Join-Path $env:USERPROFILE '.local\bin'),
    [switch] $NoPathUpdate,
    [switch] $NoSetup
)

$ErrorActionPreference = 'Stop'

function Say([string] $Message = '', [string] $Color = 'Gray') {
    Write-Host $Message -ForegroundColor $Color
}

Say ''
Say '  Swappy - installer' 'Cyan'
Say '  ==================' 'Cyan'
Say '  agy | Codex | Claude Code | OpenCode | any CLI via env profiles' 'DarkGray'
Say ''

if (-not [Environment]::Is64BitOperatingSystem) { throw 'Swappy requires 64-bit Windows.' }

$src = Join-Path $PSScriptRoot 'src'
$files = @(
    'common.ps1',
    'swappy.cmd', 'swappy.ps1',
    'auto-as.cmd', 'auto-as.ps1',
    'agy-as.cmd', 'agy-as.ps1',
    'codex-as.cmd', 'codex-as.ps1',
    'claude-as.cmd', 'claude-as.ps1',
    'oc-as.cmd', 'oc-as.ps1'
)
foreach ($f in $files) {
    if (-not (Test-Path -LiteralPath (Join-Path $src $f))) { throw "Package incomplete: src\$f missing." }
}
$authSrc = Join-Path $PSScriptRoot 'vendor\agy-auth.exe'
if (-not (Test-Path -LiteralPath $authSrc)) { throw 'Package incomplete: vendor\agy-auth.exe missing.' }

New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
$all = $files + @('agy-auth.exe')
$updated = $false
foreach ($f in $all) {
    $source = if ($f -eq 'agy-auth.exe') { $authSrc } else { Join-Path $src $f }
    $dest = Join-Path $InstallDir $f
    if (Test-Path -LiteralPath $dest) {
        try { Copy-Item -LiteralPath $dest -Destination ($dest + '.bak') -Force } catch { }
        $updated = $true
    }
    Copy-Item -LiteralPath $source -Destination $dest -Force
    try { Unblock-File -LiteralPath $dest } catch { }
}

# Remove legacy ai-as shims from earlier installs if present.
foreach ($legacy in @('ai-as.cmd', 'ai-as.ps1', 'ai-as.cmd.bak', 'ai-as.ps1.bak')) {
    $lp = Join-Path $InstallDir $legacy
    if (Test-Path -LiteralPath $lp) {
        Remove-Item -LiteralPath $lp -Force -ErrorAction SilentlyContinue
    }
}

Say ("  {0} {1} files to: {2}" -f $(if ($updated) { 'Updated' } else { 'Installed' }), $all.Count, $InstallDir) 'Green'

if (-not $NoPathUpdate) {
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    if (-not $userPath) { $userPath = '' }
    $parts = @($userPath -split ';' | Where-Object { $_ -and $_.Trim() })
    $already = $false
    foreach ($p in $parts) {
        if ($p.Trim().TrimEnd('\') -ieq $InstallDir.TrimEnd('\')) { $already = $true; break }
    }
    if (-not $already) {
        $newPath = if ($parts.Count -gt 0) { ($parts -join ';') + ';' + $InstallDir } else { $InstallDir }
        [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
        $env:PATH = $env:PATH + ';' + $InstallDir
        Say '  Added install folder to your user PATH (new terminals only).' 'Green'
    }
    else {
        Say '  PATH already contains the install folder.' 'Green'
    }
}

$prev = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
$version = (& (Join-Path $InstallDir 'agy-auth.exe') version 2>&1 |
    ForEach-Object { if ($_ -is [System.Management.Automation.ErrorRecord]) { $_.Exception.Message } else { [string]$_ } } |
    Select-Object -First 1)
$ErrorActionPreference = $prev
if ($version) { Say ("  agy-auth: {0}" -f $version.Trim()) 'Green' }

Say ''
Say '  Detected CLIs:' 'Cyan'
$any = $false
foreach ($h in @('agy', 'codex', 'claude', 'opencode')) {
    $c = Get-Command $h -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c) {
        $any = $true
        Say ("    {0,-10} {1}" -f $h, $c.Source)
    }
    else {
        Say ("    {0,-10} not installed" -f $h) 'DarkGray'
    }
}
if (-not $any) { Say '  None found yet - install any one of them later; no need to re-run this installer.' 'Yellow' }

Say ''
Say '  Open a NEW terminal, then:' 'Cyan'
Say '    swappy doctor        # what is installed'
Say '    swappy setup         # guided one-time account sign-in'
Say '    swappy list          # all saved accounts'
Say ''

$skipSetup = $NoSetup -or ($env:SWAPPY_NO_SETUP -eq '1')
if (-not $skipSetup -and [Environment]::UserInteractive) {
    $ans = Read-Host '  Run guided account setup now? [y/N]'
    if ($ans -match '^[yY]') { & (Join-Path $InstallDir 'swappy.ps1') setup }
}
