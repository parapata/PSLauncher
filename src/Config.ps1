<#
.SYNOPSIS
    Configuration management for PSLauncher.
.DESCRIPTION
    Provides functions to load, save, and validate the launcher configuration file.
#>

function Get-LauncherConfig {
    <#
    .SYNOPSIS
        Loads the launcher configuration from a JSON file.
    .PARAMETER ConfigPath
        Path to the JSON configuration file.
    .OUTPUTS
        PSCustomObject representing the configuration.
    #>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true)]
        [string] $ConfigPath
    )

    if (-not (Test-Path -LiteralPath $ConfigPath)) {
        throw "Configuration file not found: $ConfigPath"
    }

    $raw = Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8
    $config = $raw | ConvertFrom-Json

    if ($null -eq $config.entries) {
        $config | Add-Member -NotePropertyName entries -NotePropertyValue @()
    }

    return $config
}

function Save-LauncherConfig {
    <#
    .SYNOPSIS
        Saves the launcher configuration to a JSON file.
    .PARAMETER Config
        The configuration object to save.
    .PARAMETER ConfigPath
        Path to the JSON configuration file.
    #>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true)]
        [PSCustomObject] $Config,

        [Parameter(Mandatory = $true)]
        [string] $ConfigPath
    )

    $Config | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $ConfigPath -Encoding UTF8
}

function New-LauncherEntry {
    <#
    .SYNOPSIS
        Creates a new launcher entry object.
    .PARAMETER Name
        Display name shown in the menu.
    .PARAMETER Command
        The executable or script to run.
    .PARAMETER Args
        Optional arguments to pass to the command.
    .PARAMETER Description
        Optional description of the entry.
    .PARAMETER WorkingDirectory
        Optional working directory for the command.
    #>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true)]
        [string] $Name,

        [Parameter(Mandatory = $true)]
        [string] $Command,

        [Parameter(Mandatory = $false)]
        [string[]] $Args = @(),

        [Parameter(Mandatory = $false)]
        [string] $Description = '',

        [Parameter(Mandatory = $false)]
        [string] $WorkingDirectory = ''
    )

    return [PSCustomObject]@{
        name             = $Name
        command          = $Command
        args             = $Args
        description      = $Description
        workingDirectory = $WorkingDirectory
    }
}

function New-DefaultConfig {
    <#
    .SYNOPSIS
        Creates a default configuration object with sample entries.
    .OUTPUTS
        PSCustomObject representing the default configuration.
    #>
    [CmdletBinding()]
    param()

    return [PSCustomObject]@{
        entries = @(
            [PSCustomObject]@{
                name             = 'PowerShell'
                command          = 'pwsh'
                args             = @()
                description      = 'Open a new PowerShell session'
                workingDirectory = ''
            },
            [PSCustomObject]@{
                name             = 'List Files'
                command          = 'pwsh'
                args             = @('-NoExit', '-Command', 'Get-ChildItem')
                description      = 'List files in current directory'
                workingDirectory = ''
            }
        )
    }
}
