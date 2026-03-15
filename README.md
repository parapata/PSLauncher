# PSLauncher

A PowerShell terminal launcher that lets you register commands and scripts in a JSON configuration file and run them through an interactive menu — entirely inside your terminal.

---

## Requirements

- [PowerShell 7+](https://github.com/PowerShell/PowerShell/releases) (`pwsh`)

---

## Getting Started

```powershell
# Clone the repository
git clone https://github.com/parapata/PSLauncher.git
cd PSLauncher

# Start the interactive launcher
.\PSLauncher.ps1
```

The first time you run PSLauncher, it automatically creates `config/launcher.json` with sample entries.

---

## Interactive Menu

```
========================================
              PSLauncher
========================================

► 1. PowerShell — Open a new PowerShell session
  2. List Files — List files in the current directory
  3. System Info — Show system information

  [↑/↓] Navigate   [Enter] Select   [Q/Esc] Quit
```

| Key | Action |
|-----|--------|
| `↑` / `↓` | Move selection up / down |
| `Enter` | Launch selected entry |
| `1` – `9` | Jump directly to an entry by number |
| `Q` / `Esc` | Quit |

---

## Command-Line Options

### List all entries

```powershell
.\PSLauncher.ps1 -List
```

### Add a new entry interactively

```powershell
.\PSLauncher.ps1 -Add
```

You will be prompted for:

| Field | Required | Description |
|-------|----------|-------------|
| Name | ✅ | Display label shown in the menu |
| Command | ✅ | Executable or script path |
| Arguments | | Space-separated arguments |
| Description | | Short description shown beside the name |
| Working directory | | Directory to run the command in |

### Remove an entry

```powershell
# Remove the second entry (1-based index)
.\PSLauncher.ps1 -Remove 2
```

### Use a custom configuration file

```powershell
.\PSLauncher.ps1 -ConfigPath 'C:\MyConfig\custom.json'
```

---

## Configuration File

Entries are stored in `config/launcher.json` (or your custom path).

```json
{
  "entries": [
    {
      "name": "PowerShell",
      "command": "pwsh",
      "args": [],
      "description": "Open a new PowerShell session",
      "workingDirectory": ""
    },
    {
      "name": "My Script",
      "command": "pwsh",
      "args": ["-File", "C:\\Scripts\\deploy.ps1"],
      "description": "Run the deployment script",
      "workingDirectory": "C:\\Projects\\MyApp"
    }
  ]
}
```

| Field | Type | Description |
|-------|------|-------------|
| `name` | string | Display name in the menu |
| `command` | string | Executable or script to run |
| `args` | string[] | Arguments passed to the command |
| `description` | string | Optional description shown in the menu |
| `workingDirectory` | string | Optional working directory |

---

## Project Structure

```
PSLauncher/
├── PSLauncher.ps1          # Main launcher script
├── config/
│   └── launcher.json       # Default configuration
├── src/
│   ├── Config.ps1          # Config load/save helpers
│   └── Menu.ps1            # Interactive terminal menu
└── tests/
    └── PSLauncher.Tests.ps1 # Pester unit tests
```

---

## Running Tests

```powershell
# Install Pester (first time only)
Install-Module -Name Pester -Force -Scope CurrentUser

# Run tests
Invoke-Pester -Path .\tests\PSLauncher.Tests.ps1 -Output Detailed
```

---

## License

[MIT](LICENSE)
