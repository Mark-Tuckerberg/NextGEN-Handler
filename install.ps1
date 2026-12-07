# Registers the nextgen:// URL scheme handler for the current user (Windows).
# No admin rights required: per-user HKCU registry registration + config templates.
#
# If a standalone nextgen-handler.exe is available (.\nextgen-handler.exe or
# .\dist\nextgen-handler.exe), it is installed and used directly -- no Python
# needed at runtime. Otherwise the Python handler (nextgen-handler.py) is
# installed with a .cmd launcher that finds Python 3.
param(
    [switch]$Quiet,
    [switch]$BuildExe
)

$ErrorActionPreference = 'Stop'

function Write-Info($msg) { if (-not $Quiet) { Write-Host $msg } }

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$SourceHandler = Join-Path $ScriptDir 'nextgen-handler.py'
if (-not (Test-Path $SourceHandler)) {
    throw "Source handler not found: $SourceHandler"
}

$InstallDir = Join-Path $env:LOCALAPPDATA 'NextGEN Handler\bin'
$ConfigDir = Join-Path $env:APPDATA 'nextgen'
New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
New-Item -ItemType Directory -Force -Path $ConfigDir | Out-Null

$InstalledExe = Join-Path $InstallDir 'nextgen-handler.exe'
$InstalledHandler = Join-Path $InstallDir 'nextgen-handler.py'
$LauncherCmd = Join-Path $InstallDir 'nextgen-handler.cmd'

# Prefer a prebuilt standalone exe (no Python needed on the target).
$ExeCandidates = @(
    (Join-Path $ScriptDir 'nextgen-handler.exe'),
    (Join-Path $ScriptDir 'dist\nextgen-handler.exe')
)
$SourceExe = $ExeCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1

if (-not $SourceExe -and $BuildExe) {
    $buildScript = Join-Path $ScriptDir 'build-windows-exe.ps1'
    if (-not (Test-Path $buildScript)) { throw "Build script not found: $buildScript" }
    Write-Info "Building standalone handler exe..."
    & $buildScript
    $SourceExe = $ExeCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
}

if ($SourceExe) {
    Copy-Item -Force $SourceExe $InstalledExe
    # Convenience launcher for shells/commands that expect a command name.
    Set-Content -Path $LauncherCmd -Value "@echo off`r`n`"$InstalledExe`" %*`r`n" -Encoding ASCII
    $RunTarget = $InstalledExe
    $IconTarget = $InstalledExe
    Write-Info "Installed standalone handler (no Python needed): $InstalledExe"
} else {
    Copy-Item -Force $SourceHandler $InstalledHandler
    $launcherContent = @"
@echo off
setlocal
set "HANDLER=$InstalledHandler"
where py >nul 2>nul
if %ERRORLEVEL%==0 (
  py -3 "%HANDLER%" %*
  exit /b %ERRORLEVEL%
)
where python >nul 2>nul
if %ERRORLEVEL%==0 (
  python "%HANDLER%" %*
  exit /b %ERRORLEVEL%
)
where python3 >nul 2>nul
if %ERRORLEVEL%==0 (
  python3 "%HANDLER%" %*
  exit /b %ERRORLEVEL%
)
echo NextGEN Handler requires Python 3. Install Python and try again. 1>&2
exit /b 9009
"@
    Set-Content -Path $LauncherCmd -Value $launcherContent -Encoding ASCII
    $RunTarget = $LauncherCmd
    $IconTarget = $LauncherCmd
    Write-Info "Installed Python handler: $InstalledHandler (Python 3 required)"
    Write-Info "Tip: run .\build-windows-exe.ps1 first for a standalone exe with no Python dependency."
}

# Register nextgen:// scheme (per-user, no admin)
$baseKey = 'HKCU:\Software\Classes\nextgen'
New-Item -Path $baseKey -Force | Out-Null
Set-ItemProperty -Path $baseKey -Name '(default)' -Value 'URL:NextGEN Protocol'
New-ItemProperty -Path $baseKey -Name 'URL Protocol' -Value '' -PropertyType String -Force | Out-Null
try {
    $iconKey = Join-Path $baseKey 'DefaultIcon'
    New-Item -Path $iconKey -Force | Out-Null
    Set-ItemProperty -Path $iconKey -Name '(default)' -Value "`"$IconTarget`",0"
} catch { }

$cmdKey = Join-Path $baseKey 'shell\open\command'
New-Item -Path $cmdKey -Force | Out-Null
# %1 is the full nextgen:// URL passed by Windows
Set-ItemProperty -Path $cmdKey -Name '(default)' -Value "`"$RunTarget`" `"%1`""

# First-run config templates (never overwrite existing settings)
$settingsPath = Join-Path $ConfigDir 'settings.json'
if (-not (Test-Path $settingsPath)) {
@'
{
  "player": ["vlc"],
  "titleArg": "--meta-title={t}"
}
'@ | Set-Content -Path $settingsPath -Encoding UTF8
}

$appsPath = Join-Path $ConfigDir 'apps.json'
if (-not (Test-Path $appsPath)) {
@'
{
  "_comment": "Add app ids here. Values are command lists executed directly (no shell).",
  "steam": ["steam", "-tenfoot"]
}
'@ | Set-Content -Path $appsPath -Encoding UTF8
}

$keysPath = Join-Path $ConfigDir 'keys.json'
if (-not (Test-Path $keysPath)) {
@'
{
  "_comment": "Global hotkeys for the --listen daemon. Use --capture to see key names for your system.",
  "bindings": [
    { "keys": ["KEY_LEFTCTRL", "KEY_LEFTMETA"], "action": "focus_nextweb" },
    { "keys": ["KEY_RIGHTCTRL", "KEY_LEFTMETA"], "action": "focus_nextweb" },
    { "keys": ["KEY_LEFTCTRL", "KEY_RIGHTMETA"], "action": "focus_nextweb" },
    { "keys": ["KEY_RIGHTCTRL", "KEY_RIGHTMETA"], "action": "focus_nextweb" }
  ],
  "remap": []
}
'@ | Set-Content -Path $keysPath -Encoding UTF8
}

Write-Info "Installed:"
Write-Info "  handler : $RunTarget"
Write-Info "  scheme  : HKCU\Software\Classes\nextgen (x-scheme-handler/nextgen equivalent)"
Write-Info "  config  : $ConfigDir\{settings,apps,keys}.json"
Write-Info ""
Write-Info "Self-test:"
Write-Info "  `$env:NEXTGEN_DRY_RUN='1'; & `"$RunTarget`" `"nextgen://play?url=https%3A%2F%2Fexample.com%2Fstream.m3u8&title=Test`""
Write-Info "  & `"$RunTarget`" --capture   (prints key names, Ctrl+C to stop)"
