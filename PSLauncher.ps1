<#
.SYNOPSIS
    PSLauncher — A PowerShell terminal launcher application.
.DESCRIPTION
    PSLauncher lets you register commands and scripts in a JSON configuration
    file and launch them through an interactive terminal menu.

    Navigation:
        ↑ / ↓    Move selection
        Enter     Run selected entry
        1 – 9     Jump to entry by number
        Q / Esc   Quit

.PARAMETER ConfigPath
    Path to the JSON configuration file.
    Defaults to 'config/launcher.json' relative to this script.

.PARAMETER List
    List all configured entries and exit.

.PARAMETER Add
    Add a new entry interactively.

.PARAMETER Remove
    Remove an entry by its 1-based index number.

.EXAMPLE
    .\PSLauncher.ps1
    Start the interactive launcher menu.

.EXAMPLE
    .\PSLauncher.ps1 -List
    Display all configured entries.

.EXAMPLE
    .\PSLauncher.ps1 -Add
    Interactively add a new launcher entry.

.EXAMPLE
    .\PSLauncher.ps1 -Remove 2
    Remove the second entry from the configuration.

.EXAMPLE
    .\PSLauncher.ps1 -ConfigPath 'C:\MyConfig\custom.json'
    Use a custom configuration file.
#>

[CmdletBinding(DefaultParameterSetName = 'Interactive')]
param (
    [Parameter(ParameterSetName = 'Interactive')]
    [Parameter(ParameterSetName = 'List')]
    [Parameter(ParameterSetName = 'Add')]
    [Parameter(ParameterSetName = 'Remove')]
    [string] $ConfigPath = '',

    [Parameter(ParameterSetName = 'List', Mandatory = $true)]
    [switch] $List,

    [Parameter(ParameterSetName = 'Add', Mandatory = $true)]
    [switch] $Add,

    [Parameter(ParameterSetName = 'Remove', Mandatory = $true)]
    [int] $Remove
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ─── Resolve paths ──────────────────────────────────────────────────────────

$scriptDir = $PSScriptRoot
if (-not $scriptDir) { $scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path }

$srcDir = Join-Path $scriptDir 'src'

# Source helper modules
. (Join-Path $srcDir 'Config.ps1')
. (Join-Path $srcDir 'Menu.ps1')

if (-not $ConfigPath) {
    $ConfigPath = Join-Path $scriptDir 'config' 'launcher.json'
}

# ─── Ensure configuration file exists ───────────────────────────────────────

if (-not (Test-Path -LiteralPath $ConfigPath)) {
    Write-Host "Configuration file not found at: $ConfigPath" -ForegroundColor Yellow
    Write-Host 'Creating default configuration...' -ForegroundColor Yellow

    $defaultConfig = New-DefaultConfig
    $configDir = Split-Path -Parent $ConfigPath
    if ($configDir -and -not (Test-Path -LiteralPath $configDir)) {
        New-Item -ItemType Directory -Path $configDir -Force | Out-Null
    }
    Save-LauncherConfig -Config $defaultConfig -ConfigPath $ConfigPath
    Write-Host "Default configuration saved to: $ConfigPath" -ForegroundColor Green
}

# ─── Load configuration ──────────────────────────────────────────────────────

$config = Get-LauncherConfig -ConfigPath $ConfigPath

# ─── Helper: Invoke an entry ─────────────────────────────────────────────────

function Invoke-LauncherEntry {
    <#
    .SYNOPSIS
        Executes the command defined in a launcher entry.
    .PARAMETER Entry
        The launcher entry object.
    #>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true)]
        [PSCustomObject] $Entry
    )

    $processParams = @{
        FilePath = $Entry.command
    }

    if ($Entry.args -and $Entry.args.Count -gt 0) {
        $processParams['ArgumentList'] = $Entry.args
    }

    if ($Entry.workingDirectory -and (Test-Path -LiteralPath $Entry.workingDirectory)) {
        $processParams['WorkingDirectory'] = $Entry.workingDirectory
    }

    Write-Host "Launching: $($Entry.name)" -ForegroundColor Green
    try {
        Start-Process @processParams
    } catch {
        Write-Error "Failed to launch '$($Entry.name)': $_"
    }
}

# ─── Mode: List ──────────────────────────────────────────────────────────────

if ($List) {
    if ($config.entries.Count -eq 0) {
        Write-Host 'No entries configured.' -ForegroundColor Yellow
    } else {
        Write-Host 'Configured launcher entries:' -ForegroundColor Cyan
        Write-Host ''
        for ($i = 0; $i -lt $config.entries.Count; $i++) {
            $e = $config.entries[$i]
            $num = $i + 1
            Write-Host "  $num. $($e.name)" -ForegroundColor White -NoNewline
            if ($e.description) {
                Write-Host " — $($e.description)" -ForegroundColor DarkGray
            } else {
                Write-Host ''
            }
            Write-Host "     Command: $($e.command)" -ForegroundColor DarkGray
            if ($e.args -and $e.args.Count -gt 0) {
                Write-Host "     Args:    $($e.args -join ' ')" -ForegroundColor DarkGray
            }
        }
    }
    exit 0
}

# ─── Mode: Add ───────────────────────────────────────────────────────────────

if ($Add) {
    Write-Host 'Add a new launcher entry' -ForegroundColor Cyan
    Write-Host ''

    $name = Read-Host 'Name (display label)'
    if (-not $name) { Write-Error 'Name is required.'; exit 1 }

    $command = Read-Host 'Command (executable or script path)'
    if (-not $command) { Write-Error 'Command is required.'; exit 1 }

    $argsInput = Read-Host 'Arguments (space-separated, leave blank for none)'
    $argsList  = if ($argsInput) { $argsInput -split '\s+' } else { @() }

    $description = Read-Host 'Description (optional)'
    $workingDir  = Read-Host 'Working directory (optional)'

    $entry = New-LauncherEntry `
        -Name        $name `
        -Command     $command `
        -Args        $argsList `
        -Description $description `
        -WorkingDirectory $workingDir

    $entries = [System.Collections.Generic.List[PSCustomObject]]::new()
    foreach ($e in $config.entries) { $entries.Add($e) }
    $entries.Add($entry)
    $config.entries = $entries.ToArray()

    Save-LauncherConfig -Config $config -ConfigPath $ConfigPath
    Write-Host "Entry '$name' added successfully." -ForegroundColor Green
    exit 0
}

# ─── Mode: Remove ────────────────────────────────────────────────────────────

if ($PSCmdlet.ParameterSetName -eq 'Remove') {
    $index = $Remove - 1
    if ($index -lt 0 -or $index -ge $config.entries.Count) {
        Write-Error "Invalid entry number: $Remove. Valid range: 1–$($config.entries.Count)"
        exit 1
    }

    $removed = $config.entries[$index]
    $entries = [System.Collections.Generic.List[PSCustomObject]]::new()
    foreach ($e in $config.entries) { $entries.Add($e) }
    $entries.RemoveAt($index)
    $config.entries = $entries.ToArray()

    Save-LauncherConfig -Config $config -ConfigPath $ConfigPath
    Write-Host "Entry '$($removed.name)' removed." -ForegroundColor Green
    exit 0
}

# ─── Mode: Interactive menu ──────────────────────────────────────────────────

$selectedIndex = Show-Menu -Title 'PSLauncher' -Entries $config.entries

if ($selectedIndex -ge 0) {
    Invoke-LauncherEntry -Entry $config.entries[$selectedIndex]
} else {
    Write-Host 'Exiting PSLauncher.' -ForegroundColor DarkGray
}
