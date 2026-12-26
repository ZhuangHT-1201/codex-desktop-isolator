[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'CodexDesktopIsolator'),
    [switch]$RemoveProfileData
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$InstallDir = [IO.Path]::GetFullPath($InstallDir)
$settingsPath = Join-Path $InstallDir 'settings.json'
if (-not (Test-Path -LiteralPath $settingsPath)) {
    throw "Installed settings were not found at: $settingsPath"
}
$settings = Get-Content -Raw -LiteralPath $settingsPath | ConvertFrom-Json

foreach ($root in @(
    'HKCU:\Software\Classes\Directory\shell'
    'HKCU:\Software\Classes\Directory\Background\shell'
)) {
    foreach ($name in @($settings.registryVerbNames)) {
        $key = Join-Path $root $name
        if (Test-Path -LiteralPath $key) {
            if ($PSCmdlet.ShouldProcess($key, 'Remove context-menu verb')) {
                Remove-Item -LiteralPath $key -Recurse -Force
            }
        }
    }
}

$desktop = [Environment]::GetFolderPath('Desktop')
foreach ($name in @(
    $settings.defaultShortcutName
    $settings.isolatedShortcutName
)) {
    $shortcutPath = Join-Path $desktop $name
    if (Test-Path -LiteralPath $shortcutPath) {
        if ($PSCmdlet.ShouldProcess($shortcutPath, 'Remove desktop shortcut')) {
            Remove-Item -LiteralPath $shortcutPath -Force
        }
    }
}

if ($RemoveProfileData) {
    foreach ($path in @(
        $settings.isolatedCodexHome
        $settings.isolatedElectronUserData
    )) {
        if (Test-Path -LiteralPath $path) {
            if ($PSCmdlet.ShouldProcess($path, 'Remove isolated profile data')) {
                Remove-Item -LiteralPath $path -Recurse -Force
            }
        }
    }
}

if (Test-Path -LiteralPath $InstallDir) {
    if ($PSCmdlet.ShouldProcess($InstallDir, 'Remove installed program files')) {
        Remove-Item -LiteralPath $InstallDir -Recurse -Force
    }
}

Write-Host 'Codex Desktop Isolator uninstalled.'
if (-not $RemoveProfileData) {
    Write-Host 'The isolated profile data was kept. Use -RemoveProfileData to remove it.'
}
