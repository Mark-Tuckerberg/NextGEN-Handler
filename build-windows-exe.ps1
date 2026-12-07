# Builds a standalone Windows nextgen-handler.exe with PyInstaller.
# No admin rights needed; installs PyInstaller for the current user if missing.
#
# Usage:
#   .\build-windows-exe.ps1                 # build into .\dist
#   .\build-windows-exe.ps1 -Clean          # clean PyInstaller cache first
#   .\build-windows-exe.ps1 -NoGuiCopy      # don't copy into the GUI's binaries dir
param(
    [string]$OutputDir,
    [string]$TargetTriple = 'x86_64-pc-windows-msvc',
    [switch]$NoGuiCopy,
    [switch]$Clean
)

$ErrorActionPreference = 'Stop'

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $OutputDir) { $OutputDir = Join-Path $ScriptDir 'dist' }

function Find-Python {
    $candidates = New-Object System.Collections.Generic.List[object]
    foreach ($cand in @(
            @{ Exe = 'py'; Args = @('-3') },
            @{ Exe = 'python'; Args = @() },
            @{ Exe = 'python3'; Args = @() })) {
        if (Get-Command $cand.Exe -ErrorAction SilentlyContinue) { $candidates.Add($cand) }
    }
    # PATH can be stale in the current session right after installing Python;
    # probe the usual install locations as well.
    $exePaths = @()
    $exePaths += Get-ChildItem (Join-Path $env:LOCALAPPDATA 'Programs\Python') -Directory -ErrorAction SilentlyContinue |
        ForEach-Object { Join-Path $_.FullName 'python.exe' }
    $exePaths += Get-ChildItem 'C:\' -Directory -Filter 'Python3*' -ErrorAction SilentlyContinue |
        ForEach-Object { Join-Path $_.FullName 'python.exe' }
    $exePaths += Get-ChildItem 'C:\Program Files' -Directory -Filter 'Python*' -ErrorAction SilentlyContinue |
        ForEach-Object { Join-Path $_.FullName 'python.exe' }
    foreach ($p in $exePaths) {
        if (Test-Path $p) { $candidates.Add(@{ Exe = $p; Args = @() }) }
    }

    $best = $null
    $bestVer = $null
    $oldEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'  # the Store alias stub writes to stderr
    try {
        foreach ($cand in $candidates) {
            $out = & $cand.Exe @($cand.Args + @('--version')) 2>&1
            $exit = $LASTEXITCODE
            if ($exit -ne 0) { continue }  # e.g. the Microsoft Store alias stub
            if ("$out" -match 'Python (\d+)\.(\d+)\.(\d+)') {
                $ver = [version]"$($Matches[1]).$($Matches[2]).$($Matches[3])"
                if (-not $bestVer -or $ver -gt $bestVer) { $bestVer = $ver; $best = $cand }
            }
        }
    } finally {
        $ErrorActionPreference = $oldEap
    }
    if ($best) { return $best }
    throw 'Python 3 not found. Install it from https://python.org (or the Microsoft Store) and re-run.'
}

$py = Find-Python
$pyExe = $py.Exe
$pyArgs = @($py.Args)

Write-Host "Using Python: $pyExe $($pyArgs -join ' ')"

# Native commands (pip/PyInstaller) write normal progress to stderr; with
# $ErrorActionPreference = 'Stop' that would abort the script. Scope 'Continue'
# around them and check the exit code instead.

# Ensure PyInstaller is available (per-user install, no admin).
$oldEap = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
try {
    & $pyExe @($pyArgs + @('-m', 'PyInstaller', '--version')) *> $null
    $havePyInstaller = ($LASTEXITCODE -eq 0)
} finally { $ErrorActionPreference = $oldEap }

if (-not $havePyInstaller) {
    Write-Host 'PyInstaller not found; installing for the current user...'
    $oldEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        & $pyExe @($pyArgs + @('-m', 'pip', 'install', '--user', '--upgrade', 'pyinstaller'))
        $pipExit = $LASTEXITCODE
    } finally { $ErrorActionPreference = $oldEap }
    if ($pipExit -ne 0) { throw 'Failed to install PyInstaller (pip install --user pyinstaller).' }
}

New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
$WorkDir = Join-Path $ScriptDir 'build\pyinstaller'

$buildArgs = @(
    '-m', 'PyInstaller',
    '--noconfirm',
    '--distpath', $OutputDir,
    '--workpath', $WorkDir
)
if ($Clean) { $buildArgs += '--clean' }
$buildArgs += (Join-Path $ScriptDir 'nextgen-handler.spec')

Write-Host "Building standalone handler exe..."
$oldEap = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
try {
    & $pyExe @($pyArgs + $buildArgs)
    $buildExit = $LASTEXITCODE
} finally { $ErrorActionPreference = $oldEap }
if ($buildExit -ne 0) { throw "PyInstaller failed (exit $buildExit)." }

$builtExe = Join-Path $OutputDir 'nextgen-handler.exe'
if (-not (Test-Path $builtExe)) { throw "Build finished but $builtExe was not found." }
Write-Host "Built: $builtExe"

if (-not $NoGuiCopy) {
    $guiBin = Join-Path $ScriptDir 'nextgen-handler-gui\src-tauri\binaries'
    New-Item -ItemType Directory -Force -Path $guiBin | Out-Null
    $guiExe = Join-Path $guiBin "nextgen-handler-$TargetTriple.exe"
    Copy-Item -Force $builtExe $guiExe
    Write-Host "Copied for GUI bundling: $guiExe"
}

Write-Host ''
Write-Host 'Next steps:'
Write-Host '  .\install.ps1            # install/register using the exe (no Python needed at runtime)'
Write-Host '  npm run tauri build      # in nextgen-handler-gui to bundle the GUI + handler'
