<#
.SYNOPSIS
    Pester tests for PSLauncher.
#>

BeforeAll {
    $scriptRoot = Split-Path -Parent $PSScriptRoot
    . (Join-Path $scriptRoot 'src' 'Config.ps1')
    . (Join-Path $scriptRoot 'src' 'Menu.ps1')

    # Temporary directory for test config files
    $script:TempDir = Join-Path ([System.IO.Path]::GetTempPath()) "PSLauncher_Tests_$([System.Diagnostics.Process]::GetCurrentProcess().Id)"
    New-Item -ItemType Directory -Path $script:TempDir -Force | Out-Null
}

AfterAll {
    if (Test-Path -LiteralPath $script:TempDir) {
        Remove-Item -LiteralPath $script:TempDir -Recurse -Force
    }
}

# ─── Config.ps1 tests ────────────────────────────────────────────────────────

Describe 'Get-LauncherConfig' {

    It 'loads a valid JSON configuration file' {
        $configPath = Join-Path $script:TempDir 'valid.json'
        $json = @'
{
  "entries": [
    {
      "name": "Test Entry",
      "command": "echo",
      "args": ["hello"],
      "description": "A test entry",
      "workingDirectory": ""
    }
  ]
}
'@
        Set-Content -LiteralPath $configPath -Value $json -Encoding UTF8

        $config = Get-LauncherConfig -ConfigPath $configPath

        $config.entries.Count | Should -Be 1
        $config.entries[0].name | Should -Be 'Test Entry'
        $config.entries[0].command | Should -Be 'echo'
    }

    It 'adds an empty entries array when entries property is missing' {
        $configPath = Join-Path $script:TempDir 'no_entries.json'
        Set-Content -LiteralPath $configPath -Value '{}' -Encoding UTF8

        $config = Get-LauncherConfig -ConfigPath $configPath

        $config.PSObject.Properties.Name | Should -Contain 'entries'
        $config.entries.Count | Should -Be 0
    }

    It 'throws when the configuration file does not exist' {
        $missing = Join-Path $script:TempDir 'nonexistent.json'

        { Get-LauncherConfig -ConfigPath $missing } | Should -Throw
    }
}

Describe 'Save-LauncherConfig' {

    It 'saves configuration to a JSON file' {
        $configPath = Join-Path $script:TempDir 'save_test.json'

        $config = [PSCustomObject]@{
            entries = @(
                [PSCustomObject]@{
                    name             = 'Saved Entry'
                    command          = 'notepad'
                    args             = @()
                    description      = 'Saved'
                    workingDirectory = ''
                }
            )
        }

        Save-LauncherConfig -Config $config -ConfigPath $configPath

        Test-Path -LiteralPath $configPath | Should -BeTrue
        $loaded = Get-LauncherConfig -ConfigPath $configPath
        $loaded.entries[0].name | Should -Be 'Saved Entry'
    }

    It 'overwrites an existing configuration file' {
        $configPath = Join-Path $script:TempDir 'overwrite_test.json'
        Set-Content -LiteralPath $configPath -Value '{"entries":[]}' -Encoding UTF8

        $config = [PSCustomObject]@{
            entries = @(
                [PSCustomObject]@{
                    name             = 'New Entry'
                    command          = 'cmd'
                    args             = @()
                    description      = ''
                    workingDirectory = ''
                }
            )
        }

        Save-LauncherConfig -Config $config -ConfigPath $configPath
        $loaded = Get-LauncherConfig -ConfigPath $configPath
        $loaded.entries[0].name | Should -Be 'New Entry'
    }
}

Describe 'New-LauncherEntry' {

    It 'creates an entry with required fields' {
        $entry = New-LauncherEntry -Name 'My App' -Command 'myapp.exe'

        $entry.name    | Should -Be 'My App'
        $entry.command | Should -Be 'myapp.exe'
    }

    It 'creates an entry with all optional fields' {
        $entry = New-LauncherEntry `
            -Name             'Full Entry' `
            -Command          'run.ps1' `
            -Args             @('-Verbose', '-Debug') `
            -Description      'Full example' `
            -WorkingDirectory 'C:\Work'

        $entry.args             | Should -Be @('-Verbose', '-Debug')
        $entry.description      | Should -Be 'Full example'
        $entry.workingDirectory | Should -Be 'C:\Work'
    }

    It 'defaults args to an empty array' {
        $entry = New-LauncherEntry -Name 'No Args' -Command 'noargs.exe'
        $entry.args | Should -HaveCount 0
    }
}

Describe 'New-DefaultConfig' {

    It 'returns a configuration object with at least one entry' {
        $config = New-DefaultConfig
        $config.entries.Count | Should -BeGreaterThan 0
    }

    It 'returns entries that have required properties' {
        $config = New-DefaultConfig
        foreach ($entry in $config.entries) {
            $entry.name    | Should -Not -BeNullOrEmpty
            $entry.command | Should -Not -BeNullOrEmpty
        }
    }
}

# ─── Menu.ps1 tests ──────────────────────────────────────────────────────────

Describe 'Write-MenuHeader' {

    It 'runs without error for a short title' {
        { Write-MenuHeader -Title 'Test' } | Should -Not -Throw
    }

    It 'runs without error for a long title' {
        { Write-MenuHeader -Title ('A' * 80) } | Should -Not -Throw
    }
}

Describe 'Write-MenuEntries' {

    It 'runs without error with a valid entry list' {
        $entries = @(
            [PSCustomObject]@{ name = 'Entry 1'; description = 'Desc 1' },
            [PSCustomObject]@{ name = 'Entry 2'; description = ''       }
        )
        { Write-MenuEntries -Entries $entries -SelectedIndex 0 } | Should -Not -Throw
    }

    It 'highlights the selected entry without error' {
        $entries = @(
            [PSCustomObject]@{ name = 'A'; description = '' },
            [PSCustomObject]@{ name = 'B'; description = '' }
        )
        { Write-MenuEntries -Entries $entries -SelectedIndex 1 } | Should -Not -Throw
    }
}

Describe 'Write-MenuFooter' {

    It 'runs without error' {
        { Write-MenuFooter } | Should -Not -Throw
    }
}

Describe 'Show-Menu' {

    It 'returns -1 when entries list is empty' {
        $result = Show-Menu -Title 'Empty' -Entries @()
        $result | Should -Be -1
    }
}

# ─── Integration: round-trip config ──────────────────────────────────────────

Describe 'Config round-trip' {

    It 'saves and reloads an entry with special characters in the name' {
        $configPath = Join-Path $script:TempDir 'roundtrip.json'

        $entry  = New-LauncherEntry -Name 'Hello "World"' -Command 'echo' -Description 'quotes'
        $config = [PSCustomObject]@{ entries = @($entry) }
        Save-LauncherConfig -Config $config -ConfigPath $configPath

        $loaded = Get-LauncherConfig -ConfigPath $configPath
        $loaded.entries[0].name | Should -Be 'Hello "World"'
    }

    It 'preserves multiple entries through save/load cycle' {
        $configPath = Join-Path $script:TempDir 'multi.json'

        $entries = @(
            (New-LauncherEntry -Name 'Alpha' -Command 'a.exe'),
            (New-LauncherEntry -Name 'Beta'  -Command 'b.exe'),
            (New-LauncherEntry -Name 'Gamma' -Command 'c.exe')
        )
        $config = [PSCustomObject]@{ entries = $entries }
        Save-LauncherConfig -Config $config -ConfigPath $configPath

        $loaded = Get-LauncherConfig -ConfigPath $configPath
        $loaded.entries.Count | Should -Be 3
        $loaded.entries[1].name | Should -Be 'Beta'
    }
}
