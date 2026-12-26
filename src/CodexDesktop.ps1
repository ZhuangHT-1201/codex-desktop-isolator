[CmdletBinding()]
param(
    [Parameter(Mandatory, Position = 0)]
    [ValidateSet('Default', 'Isolated')]
    [string]$Mode,

    [Parameter(Position = 1)]
    [AllowNull()]
    [AllowEmptyString()]
    [string]$Workspace
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$modulePath = Join-Path $PSScriptRoot 'CodexDesktop.Common.psm1'
$settingsPath = Join-Path $PSScriptRoot '..\settings.json'
$logPath = Join-Path $PSScriptRoot '..\launch.log'

try {
    Import-Module $modulePath -Force
    if (-not (Test-Path -LiteralPath $settingsPath)) {
        throw "Installed settings were not found at: $settingsPath"
    }

    $settings = Get-Content -Raw -LiteralPath $settingsPath | ConvertFrom-Json
    if ($Mode -eq 'Default') {
        Invoke-CodexDesktopInstance `
            -Workspace $Workspace `
            -CodexHome $settings.defaultCodexHome `
            -UseDefaultElectronData `
            -LogPath $logPath
    } else {
        Invoke-CodexDesktopInstance `
            -Workspace $Workspace `
            -CodexHome $settings.isolatedCodexHome `
            -ElectronUserData $settings.isolatedElectronUserData `
            -ProxyUrl $settings.isolatedProxyUrl `
            -LogPath $logPath
    }
}
catch {
    Add-Content -LiteralPath $logPath -Value (
        '{0:o} launch failed mode={1}: {2}' -f
            (Get-Date), $Mode, $_.Exception.Message
    )
    exit 1
}
