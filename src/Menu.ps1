<#
.SYNOPSIS
    Interactive terminal menu for PSLauncher.
.DESCRIPTION
    Provides functions to render and navigate an interactive terminal menu
    using arrow keys and Enter to select an option.
#>

function Show-Menu {
    <#
    .SYNOPSIS
        Displays an interactive menu and returns the selected index.
    .PARAMETER Title
        The title displayed at the top of the menu.
    .PARAMETER Entries
        Array of entry objects (must have a .name property).
    .OUTPUTS
        [int] Index of the selected entry, or -1 if the user pressed Escape/Q.
    #>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true)]
        [string] $Title,

        [Parameter(Mandatory = $true)]
        [AllowEmptyCollection()]
        [PSCustomObject[]] $Entries
    )

    if ($Entries.Count -eq 0) {
        Write-Host 'No entries configured. Use --add to add an entry.' -ForegroundColor Yellow
        return -1
    }

    $selectedIndex = 0
    $menuActive = $true

    while ($menuActive) {
        Clear-Host
        Write-MenuHeader -Title $Title
        Write-MenuEntries -Entries $Entries -SelectedIndex $selectedIndex
        Write-MenuFooter

        $key = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')

        switch ($key.VirtualKeyCode) {
            38 {
                # Up arrow
                if ($selectedIndex -gt 0) { $selectedIndex-- }
                else { $selectedIndex = $Entries.Count - 1 }
            }
            40 {
                # Down arrow
                if ($selectedIndex -lt $Entries.Count - 1) { $selectedIndex++ }
                else { $selectedIndex = 0 }
            }
            13 {
                # Enter
                $menuActive = $false
                return $selectedIndex
            }
            27 {
                # Escape
                $menuActive = $false
                return -1
            }
            81 {
                # Q
                $menuActive = $false
                return -1
            }
            default {
                # Number keys 1-9
                $charCode = $key.Character
                if ($charCode -ge '1' -and $charCode -le '9') {
                    $num = [int]::Parse([string]$charCode) - 1
                    if ($num -ge 0 -and $num -lt $Entries.Count) {
                        return $num
                    }
                }
            }
        }
    }

    return -1
}

function Write-MenuHeader {
    <#
    .SYNOPSIS
        Renders the menu title header.
    .PARAMETER Title
        Title text to display.
    #>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true)]
        [string] $Title
    )

    $width = [Math]::Max(40, $Title.Length + 4)
    $border = '=' * $width
    Write-Host $border -ForegroundColor Cyan
    $padding = ' ' * [Math]::Floor(($width - $Title.Length) / 2)
    Write-Host "$padding$Title" -ForegroundColor Cyan
    Write-Host $border -ForegroundColor Cyan
    Write-Host ''
}

function Write-MenuEntries {
    <#
    .SYNOPSIS
        Renders the list of menu entries with the selected one highlighted.
    .PARAMETER Entries
        Array of entry objects with .name and .description properties.
    .PARAMETER SelectedIndex
        Index of the currently highlighted entry.
    #>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true)]
        [PSCustomObject[]] $Entries,

        [Parameter(Mandatory = $true)]
        [int] $SelectedIndex
    )

    for ($i = 0; $i -lt $Entries.Count; $i++) {
        $entry = $Entries[$i]
        $number = $i + 1
        $label = "  $number. $($entry.name)"

        if ($entry.description) {
            $label += " — $($entry.description)"
        }

        if ($i -eq $SelectedIndex) {
            Write-Host "► $($label.TrimStart())" -ForegroundColor Black -BackgroundColor Cyan
        } else {
            Write-Host $label -ForegroundColor White
        }
    }

    Write-Host ''
}

function Write-MenuFooter {
    <#
    .SYNOPSIS
        Renders the navigation help text at the bottom of the menu.
    #>
    [CmdletBinding()]
    param()

    Write-Host '  [↑/↓] Navigate   [Enter] Select   [Q/Esc] Quit' -ForegroundColor DarkGray
}
