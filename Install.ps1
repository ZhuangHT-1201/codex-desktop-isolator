[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'CodexDesktopIsolator'),

    [string]$DefaultCodexHome = (Join-Path $env:USERPROFILE '.codex'),

    [string]$IsolatedCodexHome = (Join-Path $env:USERPROFILE '.codex-official'),

    [string]$IsolatedUserData = (
        Join-Path $env:LOCALAPPDATA 'CodexDesktopIsolator\official-user-data'
    ),

    [string]$IsolatedProxyUrl = '',

    [string]$DefaultLabel = 'Open with Codex DeepSeek',

    [string]$IsolatedLabel = 'Open with Codex Official',

    [string]$DefaultShortcutName = 'Codex Desktop (DeepSeek).lnk',

    [string]$IsolatedShortcutName = 'Codex Desktop (Official).lnk',

    [switch]$NoContextMenu,

    [switch]$NoDesktopShortcuts
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$sourceDir = Join-Path $PSScriptRoot 'src'
if (-not (Test-Path -LiteralPath $sourceDir)) {
    throw "The source directory was not found: $sourceDir"
}
if (-not (Test-Path -LiteralPath $DefaultCodexHome)) {
    throw (
        "The default Codex home does not exist: $DefaultCodexHome. " +
        'Start and configure the Codex desktop app first.'
    )
}

Import-Module (Join-Path $sourceDir 'CodexDesktop.Common.psm1') -Force
$package = Get-CodexDesktopPackage

$InstallDir = [IO.Path]::GetFullPath($InstallDir)
$DefaultCodexHome = [IO.Path]::GetFullPath($DefaultCodexHome)
$IsolatedCodexHome = [IO.Path]::GetFullPath($IsolatedCodexHome)
$IsolatedUserData = [IO.Path]::GetFullPath($IsolatedUserData)

if (-not $DefaultShortcutName.EndsWith('.lnk', [StringComparison]::OrdinalIgnoreCase)) {
    $DefaultShortcutName += '.lnk'
}
if (-not $IsolatedShortcutName.EndsWith('.lnk', [StringComparison]::OrdinalIgnoreCase)) {
    $IsolatedShortcutName += '.lnk'
}

if ($PSCmdlet.ShouldProcess($InstallDir, 'Install Codex Desktop Isolator files')) {
    New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
    New-Item -ItemType Directory -Path $IsolatedCodexHome -Force | Out-Null
    New-Item -ItemType Directory -Path $IsolatedUserData -Force | Out-Null

    $destinationSource = Join-Path $InstallDir 'src'
    New-Item -ItemType Directory -Path $destinationSource -Force | Out-Null
    foreach ($sourceFile in @(Get-ChildItem -LiteralPath $sourceDir -File -Force)) {
        Copy-Item -LiteralPath $sourceFile.FullName `
            -Destination (Join-Path $destinationSource $sourceFile.Name) -Force
    }

    $iconDestination = Join-Path $InstallDir 'codex.ico'
    if (Test-Path -LiteralPath $package.IconPath) {
        Copy-Item -LiteralPath $package.IconPath -Destination $iconDestination -Force
    }

    $settings = [ordered]@{
        schemaVersion              = 1
        defaultCodexHome           = $DefaultCodexHome
        isolatedCodexHome          = $IsolatedCodexHome
        isolatedElectronUserData   = $IsolatedUserData
        isolatedProxyUrl           = $IsolatedProxyUrl
        defaultLabel               = $DefaultLabel
        isolatedLabel              = $IsolatedLabel
        defaultShortcutName        = $DefaultShortcutName
        isolatedShortcutName       = $IsolatedShortcutName
        registryVerbNames          = @(
            'CodexDesktopIsolator.Default.OpenFolder'
            'CodexDesktopIsolator.Isolated.OpenFolder'
        )
    }
    $settings | ConvertTo-Json -Depth 5 | Set-Content `
        -LiteralPath (Join-Path $InstallDir 'settings.json') `
        -Encoding UTF8
}

$entryPoint = Join-Path $InstallDir 'src\CodexDesktop.ps1'
$powershellExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'

function New-MenuCommand {
    param([ValidateSet('Default', 'Isolated')][string]$Mode)

    '"' + $powershellExe + '" -NoProfile -WindowStyle Hidden ' +
        '-ExecutionPolicy Bypass -File "' + $entryPoint + '" ' +
        '-Mode ' + $Mode + ' -Workspace "%V"'
}

if (-not $NoContextMenu) {
    $verbs = @(
        @{
            Name  = 'CodexDesktopIsolator.Default.OpenFolder'
            Label = $DefaultLabel
            Mode  = 'Default'
        }
        @{
            Name  = 'CodexDesktopIsolator.Isolated.OpenFolder'
            Label = $IsolatedLabel
            Mode  = 'Isolated'
        }
    )

    foreach ($root in @(
        'HKCU:\Software\Classes\Directory\shell'
        'HKCU:\Software\Classes\Directory\Background\shell'
    )) {
        foreach ($verb in $verbs) {
            $key = Join-Path $root $verb.Name
            if ($PSCmdlet.ShouldProcess($key, 'Register folder context-menu verb')) {
                New-Item -Path $key -Force | Out-Null
                Set-Item -LiteralPath $key -Value $verb.Label
                New-ItemProperty -LiteralPath $key -Name 'Icon' `
                    -Value $iconDestination -PropertyType String -Force | Out-Null
                New-ItemProperty -LiteralPath $key -Name 'Position' `
                    -Value 'Top' -PropertyType String -Force | Out-Null

                $commandKey = Join-Path $key 'command'
                New-Item -Path $commandKey -Force | Out-Null
                Set-Item -LiteralPath $commandKey -Value (
                    New-MenuCommand -Mode $verb.Mode
                )
            }
        }
    }
}

if (-not $NoDesktopShortcuts) {
    $desktop = [Environment]::GetFolderPath('Desktop')
    $shell = New-Object -ComObject WScript.Shell
    $shortcutSpecs = @(
        @{
            Name        = $DefaultShortcutName
            Description = 'Open the default Codex desktop profile'
            Mode        = 'Default'
        }
        @{
            Name        = $IsolatedShortcutName
            Description = 'Open the isolated Codex desktop profile'
            Mode        = 'Isolated'
        }
    )

    foreach ($spec in $shortcutSpecs) {
        $shortcutPath = Join-Path $desktop $spec.Name
        if ($PSCmdlet.ShouldProcess($shortcutPath, 'Create desktop shortcut')) {
            $shortcut = $shell.CreateShortcut($shortcutPath)
            $shortcut.TargetPath = $powershellExe
            $shortcut.Arguments = (
                '-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass ' +
                '-File "' + $entryPoint + '" -Mode ' + $spec.Mode
            )
            $shortcut.WorkingDirectory = $InstallDir
            $shortcut.IconLocation = $iconDestination + ',0'
            $shortcut.Description = $spec.Description
            $shortcut.Save()
        }
    }
}

Write-Host ''
Write-Host 'Codex Desktop Isolator installed.'
Write-Host "  Program files:    $InstallDir"
Write-Host "  Default home:     $DefaultCodexHome"
Write-Host "  Isolated home:    $IsolatedCodexHome"
Write-Host "  Isolated app data: $IsolatedUserData"
if ([string]::IsNullOrWhiteSpace($IsolatedProxyUrl)) {
    Write-Host '  Isolated proxy:   direct (no proxy override)'
} else {
    Write-Host "  Isolated proxy:   $IsolatedProxyUrl"
}
Write-Host "  Detected package: OpenAI.Codex $($package.Version)"
Write-Host ''
Write-Host 'Start the isolated instance once and sign in there.'
