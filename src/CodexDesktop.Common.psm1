Set-StrictMode -Version Latest

function Get-CodexDesktopPackage {
    [CmdletBinding()]
    param()

    $packages = @(
        Get-AppxPackage -Name 'OpenAI.Codex' -ErrorAction SilentlyContinue |
            Sort-Object Version -Descending
    )
    if ($packages.Count -eq 0) {
        throw 'The OpenAI.Codex desktop package is not installed for this user.'
    }

    $package = $packages[0]
    $appExe = Join-Path $package.InstallLocation 'app\ChatGPT.exe'
    $iconPath = Join-Path $package.InstallLocation 'app\resources\chatgpt-app-light.ico'
    if (-not (Test-Path -LiteralPath $appExe)) {
        throw "The Codex desktop executable was not found at: $appExe"
    }

    [pscustomobject]@{
        PackageFamilyName = $package.PackageFamilyName
        Version           = $package.Version
        InstallLocation   = $package.InstallLocation
        AppExe            = $appExe
        IconPath          = $iconPath
    }
}

function ConvertTo-SingleQuotedLiteral {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Value
    )

    $Value.Replace("'", "''")
}

function Resolve-ProjectDirectory {
    [CmdletBinding()]
    param(
        [AllowNull()]
        [AllowEmptyString()]
        [string]$Path
    )

    if ([string]::IsNullOrWhiteSpace($Path)) {
        return $null
    }

    $resolved = Resolve-Path -LiteralPath $Path -ErrorAction Stop
    $item = Get-Item -LiteralPath $resolved.ProviderPath -Force
    if (-not $item.PSIsContainer) {
        throw "The selected path is not a folder: $Path"
    }

    $item.FullName
}

function Invoke-CodexDesktopInstance {
    [CmdletBinding()]
    param(
        [AllowNull()]
        [AllowEmptyString()]
        [string]$Workspace,

        [Parameter(Mandatory)]
        [string]$CodexHome,

        [AllowNull()]
        [AllowEmptyString()]
        [string]$ElectronUserData,

        [switch]$UseDefaultElectronData,

        [AllowNull()]
        [AllowEmptyString()]
        [string]$LogPath
    )

    $ErrorActionPreference = 'Stop'
    $workspacePath = Resolve-ProjectDirectory -Path $Workspace
    $package = Get-CodexDesktopPackage

    if ($UseDefaultElectronData) {
        $electronData = $null
    } else {
        if ([string]::IsNullOrWhiteSpace($ElectronUserData)) {
            throw 'ElectronUserData is required for an isolated instance.'
        }
        $electronData = [IO.Path]::GetFullPath($ElectronUserData)
        New-Item -ItemType Directory -Path $CodexHome -Force | Out-Null
        New-Item -ItemType Directory -Path $electronData -Force | Out-Null
    }

    $launchArguments = ''
    if (-not $UseDefaultElectronData) {
        $launchArguments = '--user-data-dir="' +
            (ConvertTo-SingleQuotedLiteral -Value $electronData) + '"'
    }
    if ($null -ne $workspacePath) {
        if (-not [string]::IsNullOrEmpty($launchArguments)) {
            $launchArguments += ' '
        }
        $launchArguments += '--open-project "' +
            (ConvertTo-SingleQuotedLiteral -Value $workspacePath) + '"'
    }

    $lines = New-Object 'System.Collections.Generic.List[string]'
    if ($UseDefaultElectronData) {
        $lines.Add(
            "`$env:CODEX_HOME = '" +
            (ConvertTo-SingleQuotedLiteral -Value $CodexHome) + "'"
        )
        $lines.Add(
            "Remove-Item Env:CODEX_ELECTRON_USER_DATA_PATH " +
            '-ErrorAction SilentlyContinue'
        )
    } else {
        $lines.Add(
            "`$env:CODEX_HOME = '" +
            (ConvertTo-SingleQuotedLiteral -Value $CodexHome) + "'"
        )
        $lines.Add(
            "`$env:CODEX_ELECTRON_USER_DATA_PATH = '" +
            (ConvertTo-SingleQuotedLiteral -Value $electronData) + "'"
        )
    }

    $startLine = "Start-Process -FilePath '" +
        (ConvertTo-SingleQuotedLiteral -Value $package.AppExe) + "'"
    if (-not [string]::IsNullOrEmpty($launchArguments)) {
        $startLine += " -ArgumentList '" +
            (ConvertTo-SingleQuotedLiteral -Value $launchArguments) + "'"
    }
    $lines.Add($startLine)
    $innerScript = $lines -join "`r`n"

    $encoded = [Convert]::ToBase64String(
        [Text.Encoding]::Unicode.GetBytes($innerScript)
    )
    Invoke-CommandInDesktopPackage `
        -PackageFamilyName $package.PackageFamilyName `
        -AppId 'App' `
        -Command 'powershell.exe' `
        -Args "-NoProfile -EncodedCommand $encoded"

    if (-not [string]::IsNullOrWhiteSpace($LogPath)) {
        $mode = if ($UseDefaultElectronData) { 'default' } else { 'isolated' }
        $detail = if ($null -ne $workspacePath) {
            " workspace=$workspacePath"
        } else {
            ''
        }
        Add-Content -LiteralPath $LogPath -Value (
            '{0:o} launched mode={1}{2}' -f (Get-Date), $mode, $detail
        )
    }
}

Export-ModuleMember -Function `
    Get-CodexDesktopPackage, `
    ConvertTo-SingleQuotedLiteral, `
    Resolve-ProjectDirectory, `
    Invoke-CodexDesktopInstance
