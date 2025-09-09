# Windows Search Indexing - Wildcard Exclusions

# Configure Windows Search to exclude specific folders via wildcard patterns.
# For fixing a Windows bug that excludes repo parent folders instead of just .git\

#######################################################
# WARNING! This script will RESET EXISTING EXCLUSIONS.#
#######################################################

# Exclusion patterns are defined in `.searchignore` file, see repo.
# Backup your registry before running this script.

# Usage:
# 1. Start from a clean slate, no indexed locations.
# 2. Edit the provided `.searchignore` file with your wildcard patterns, one per line.
#    Make sure to include eg. D:\*\.git\ to fix the bug that excludes parent repos.
# 3. Install PsExec from Sysinternals: https://learn.microsoft.com/en-us/sysinternals/downloads/psexec
#    choco install psexec
# 4. In an elevated command prompt:
#    psexec -i -s powershell.exe -File ".\Windows-Search-Exceptions.ps1"
# 5. This should add the rules. You may add your indexed locations now.
#    Git repos and your other wildcard patterns won't be excluded anymore.

# The script will:
# - Stop the Windows Search service
# - Reset existing exclusions
# - Add exclusions from the `.searchignore` file
# - Restart the Windows Search service

if ([System.Security.Principal.WindowsIdentity]::GetCurrent().Name -ne "NT AUTHORITY\SYSTEM") {
  Write-Warning "This script must be run as SYSTEM to modify registry permissions.
  Use PsExec: psexec -i -s powershell.exe -File $($MyInvocation.MyCommand.Path)"
  exit 1
}

function Stop-SearchService {
  Stop-Service WSearch -Force
  Write-Host "Search service stopped"
}

function Start-SearchService {
  Start-Service WSearch
  Write-Host "Search service started"
}

function Get-RootGuid {
    $roots = Get-ChildItem -Path $searchRoots -ErrorAction SilentlyContinue
    foreach ($root in $roots) {
        $props = Get-ItemProperty -Path $root.PSPath -ErrorAction SilentlyContinue
        if ($props.URL -match "file:///$volumeLetter\\[([0-9a-fA-F\-]{36})\]\\") {
            return $matches[1]
        }
    }
    Write-Host "Warning: using default GUID" -ForegroundColor Yellow
    return $defaultGuid
}

function Reset-Exclusions {
    $subKeys = Get-ChildItem -Path $registryBase
    foreach ($subKey in $subKeys) {
        Remove-Item -Path $subKey.PSPath -Recurse -Force
    }
    Write-Host "Exclusions reset"
}

function Initialize-DefaultSearch {
    param (
        [String]$path,
        [String]$url,
        [Int]$isDefault
    )
    $subKeyPath = Join-Path $registryBase $counter
    New-Item -Path $subKeyPath -Force | Out-Null
    New-ItemProperty -Path $subKeyPath -Name "Container" -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -Path $subKeyPath -Name "Default"   -PropertyType DWord -Value $isDefault -Force | Out-Null
    New-ItemProperty -Path $subKeyPath -Name "Include"   -PropertyType DWord -Value 1 -Force | Out-Null
    New-ItemProperty -Path $subKeyPath -Name "NoContent" -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -Path $subKeyPath -Name "Policy"    -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -Path $subKeyPath -Name "Suppress"  -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -Path $subKeyPath -Name "URL"       -PropertyType String -Value $url -Force | Out-Null
    $global:counter++
    Set-ItemProperty -Path $registryBase -Name "ItemCount" -Value $global:counter -Force | Out-Null
    Write-Host "Included folder $counter : $path" -ForegroundColor Green
}

function Set-SearchExclusions {
    param (
        [String]$Path
    )
    # This function reads exclusion patterns from a `.searchignore` file
    # and creates corresponding registry entries for each pattern.

    # --- Configuration ---
    # Define the path to the .searchignore file.
    # $PSScriptRoot is an automatic variable that contains the full path
    # of the script's parent directory.
    $ignoreFilePath = Join-Path $PSScriptRoot ".searchignore"

    # --- Pre-flight Check ---
    # Check if the .searchignore file actually exists before we try to read it.
    if (-not (Test-Path $ignoreFilePath)) {
        Write-Error "The .searchignore file was not found at $ignoreFilePath"
        # Stop the function if the file is missing.
        return
    }

    # --- Processing ---
    # Read all patterns from the .searchignore file into an array.
    $patterns = Get-Content -Path $ignoreFilePath

    # Iterate over each pattern (which is one line from the file).
    foreach ($pattern in $patterns) {
        # Skip any empty or whitespace-only lines in the file
        # Comment with # or ; or // at the begining of the line
        if ($pattern -match '^\s*(#|;|//)') {
            continue
        }

        # The subKeyPath is created by joining the base registry path and the current counter.
        $subKeyPath = Join-Path $registryBase $counter
        
        # Construct the URL as requested: "file:///" followed by the pattern from the file.
        $url = "file:///$volumeLetter$pattern"

        # Create the new registry key for the current pattern.
        # Write-Host $subKeyPath $url -ForegroundColor Magenta # DEBUG
        New-Item -Path $subKeyPath -Force | Out-Null
        
        # Set all the required registry properties for this key.
        New-ItemProperty -Path $subKeyPath -Name "Container" -PropertyType DWord -Value 0 -Force | Out-Null
        New-ItemProperty -Path $subKeyPath -Name "Default"   -PropertyType DWord -Value 0 -Force | Out-Null
        New-ItemProperty -Path $subKeyPath -Name "Include"   -PropertyType DWord -Value 0 -Force | Out-Null
        New-ItemProperty -Path $subKeyPath -Name "NoContent" -PropertyType DWord -Value 0 -Force | Out-Null
        New-ItemProperty -Path $subKeyPath -Name "Policy"    -PropertyType DWord -Value 0 -Force | Out-Null
        New-ItemProperty -Path $subKeyPath -Name "Suppress"  -PropertyType DWord -Value 0 -Force | Out-Null
        New-ItemProperty -Path $subKeyPath -Name "URL"       -PropertyType String -Value $url -Force | Out-Null
        
        # Increment the global counter for the next item.
        $global:counter++
        
        # Update the master ItemCount in the parent registry key.
        # Write-Host $global:counter -ForegroundColor Magenta
        # DEBUG
        Set-ItemProperty -Path $registryBase -Name "ItemCount" -Value $global:counter -Force | Out-Null
        
        # Provide feedback to the console that the pattern was processed.
        Write-Host "Added pattern $counter : $pattern" -ForegroundColor Green
    }
}

$registryBase = "HKLM:\SOFTWARE\Microsoft\Windows Search\CrawlScopeManager\Windows\SystemIndex\WorkingSetRules"
$searchRoots = "HKLM:\SOFTWARE\Microsoft\Windows Search\CrawlScopeManager\Windows\SystemIndex\SearchRoots"
$volumeLetter = "C:\"
$defaultGuid = "98da7f83-099d-4591-afed-be354bdaf82b"
$guid = Get-RootGuid
$global:counter = 0 # Key with last number that exists in Registry, not incremented by 1

Stop-SearchService
Reset-Exclusions
Initialize-DefaultSearch -path "$volumeLetter" -url "file:///$volumeLetter[$guid]\" -isDefault 0
Set-SearchExclusions -Path "$volumeLetter"
Start-SearchService
