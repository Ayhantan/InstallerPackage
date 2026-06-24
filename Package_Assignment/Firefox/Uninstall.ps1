[CmdletBinding()]
param(
    [string]$ProductCode = "TODO",

    [string]$LogDir = ""
)

# Package_Assignment - Firefox - Uninstall
# Purpose: Uninstall Mozilla Firefox ESR Turkish Package x86.
# Notes:
# - Uses ProductCode when provided.
# - Falls back to registry uninstall string when ProductCode is not provided.
# - Firefox profile data is intentionally preserved in the user profile.

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$ScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
if ([string]::IsNullOrWhiteSpace($LogDir)) {
    $LogDir = Join-Path $ScriptRoot "Logs"
}
if (-not (Test-Path -LiteralPath $LogDir)) {
    New-Item -ItemType Directory -Path $LogDir -Force | Out-Null
}

$Timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$LogPath = Join-Path $LogDir ("Uninstall_{0}.log" -f $Timestamp)
$MsiLogPath = Join-Path $LogDir ("Uninstall_MSI_{0}.log" -f $Timestamp)
$DetectScript = Join-Path $ScriptRoot "Detect.ps1"
$UninstallRegistryPaths = @(
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall"
)

function Write-Log {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Message,
        [ValidateSet("INFO", "WARN", "ERROR")]
        [string]$Level = "INFO"
    )

    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $entry = "{0} [{1}] {2}" -f $timestamp, $Level, $Message
    Add-Content -LiteralPath $LogPath -Value $entry
    Write-Output $entry
}

function Get-OptionalPropertyValue {
    param(
        [Parameter(Mandatory = $true)]
        [object]$InputObject,
        [Parameter(Mandatory = $true)]
        [string]$PropertyName
    )

    $property = $InputObject.PSObject.Properties[$PropertyName]
    if ($null -eq $property) {
        return $null
    }

    return $property.Value
}

function Get-MsiExitMessage {
    param(
        [Parameter(Mandatory = $true)]
        [int]$ExitCode
    )

    switch ($ExitCode) {
        0 { return "Success." }
        3010 { return "Success. Reboot required." }
        1603 { return "Fatal error during uninstall." }
        1618 { return "Another installation is already in progress." }
        1605 { return "This action is only valid for products that are currently installed." }
        default { return "Unexpected msiexec exit code." }
    }
}

function Get-FirefoxRegistryEntry {
    foreach ($registryPath in $UninstallRegistryPaths) {
        $items = Get-ChildItem -LiteralPath $registryPath -ErrorAction SilentlyContinue
        foreach ($item in $items) {
            $properties = Get-ItemProperty -LiteralPath $item.PSPath -ErrorAction SilentlyContinue
            if ($null -eq $properties) {
                continue
            }

            $displayName = [string](Get-OptionalPropertyValue -InputObject $properties -PropertyName "DisplayName")
            if ([string]::IsNullOrWhiteSpace($displayName)) {
                continue
            }

            if ($displayName -match "Mozilla Firefox" -and $displayName -match "ESR") {
                return $properties
            }
        }
    }

    return $null
}

function Get-RegistryUninstallCommand {
    $entry = Get-FirefoxRegistryEntry
    if ($null -eq $entry) {
        return $null
    }

    if (-not [string]::IsNullOrWhiteSpace($entry.QuietUninstallString)) {
        return [string]$entry.QuietUninstallString
    }

    if (-not [string]::IsNullOrWhiteSpace($entry.UninstallString)) {
        return [string]$entry.UninstallString
    }

    return $null
}

function Invoke-MsiUninstall {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ProductCodeValue
    )

    $arguments = @(
        "/x"
        $ProductCodeValue
        "/qn"
        "/norestart"
        "/L*v"
        "`"$MsiLogPath`""
    )

    $process = Start-Process -FilePath "msiexec.exe" -ArgumentList $arguments -Wait -PassThru
    return $process.ExitCode
}

try {
    Write-Log -Message "Firefox uninstall script started."
    Write-Log -Message "Firefox profile data will be preserved. User profile folders are not removed."
    Write-Log -Message ("ProductCode: {0}" -f $ProductCode)

    if (Test-Path -LiteralPath $DetectScript) {
        & $DetectScript -TargetVersion "TODO" -ProductCode "TODO" -LogDir $LogDir
        $detectBeforeExitCode = $LASTEXITCODE
        Write-Log -Message ("Pre-uninstall detect exit code: {0}" -f $detectBeforeExitCode)
        if ($detectBeforeExitCode -ne 0) {
            Write-Log -Message "Firefox ESR is not detected. No action required."
            exit 0
        }
    }

    if (-not [string]::IsNullOrWhiteSpace($ProductCode) -and $ProductCode -ne "TODO") {
        Write-Log -Message "Uninstalling with ProductCode via msiexec."
        $uninstallExitCode = Invoke-MsiUninstall -ProductCodeValue $ProductCode
    }
    else {
        $uninstallString = Get-RegistryUninstallCommand
        if ([string]::IsNullOrWhiteSpace($uninstallString)) {
            throw "No ProductCode was provided and no uninstall string was found in the registry."
        }

        Write-Log -Message ("Registry uninstall string found: {0}" -f $uninstallString)

        $guidMatch = [regex]::Match($uninstallString, '\{[A-Fa-f0-9\-]+\}')
        if ($guidMatch.Success) {
            $resolvedProductCode = $guidMatch.Value
            Write-Log -Message ("Using ProductCode extracted from registry uninstall string: {0}" -f $resolvedProductCode)
            $uninstallExitCode = Invoke-MsiUninstall -ProductCodeValue $resolvedProductCode
        }
        else {
            $normalizedCommand = $uninstallString
            $normalizedCommand = $normalizedCommand -replace '(?i)/I', '/X'
            $normalizedCommand = $normalizedCommand -replace '(?i)/passive', ''
            $normalizedCommand = $normalizedCommand -replace '(?i)/quiet', ''
            $normalizedCommand = $normalizedCommand.Trim()

            $fullCommand = '{0} /qn /norestart /L*v "{1}"' -f $normalizedCommand, $MsiLogPath
            Write-Log -Message ("Executing registry uninstall command: {0}" -f $fullCommand)
            $process = Start-Process -FilePath "cmd.exe" -ArgumentList @("/c", $fullCommand) -Wait -PassThru
            $uninstallExitCode = $process.ExitCode
        }
    }

    Write-Log -Message ("Uninstall exit code: {0} ({1})" -f $uninstallExitCode, (Get-MsiExitMessage -ExitCode $uninstallExitCode))

    switch ($uninstallExitCode) {
        0 { }
        3010 { }
        1605 {
            Write-Log -Message "Product is already absent according to Windows Installer." -Level "WARN"
            exit 0
        }
        1603 { throw (Get-MsiExitMessage -ExitCode $uninstallExitCode) }
        1618 { throw (Get-MsiExitMessage -ExitCode $uninstallExitCode) }
        default { throw ("Unhandled uninstall exit code: {0}" -f $uninstallExitCode) }
    }

    if (Test-Path -LiteralPath $DetectScript) {
        & $DetectScript -TargetVersion "TODO" -ProductCode "TODO" -LogDir $LogDir
        $detectAfterExitCode = $LASTEXITCODE
        Write-Log -Message ("Post-uninstall detect exit code: {0}" -f $detectAfterExitCode)
        if ($detectAfterExitCode -eq 0) {
            throw "Post-uninstall detection still reports Firefox ESR as installed."
        }
    }

    if ($uninstallExitCode -eq 3010) {
        Write-Log -Message "Uninstall completed and reboot is required." -Level "WARN"
        exit 3010
    }

    Write-Log -Message "Uninstall completed successfully."
    exit 0
}
catch {
    Write-Log -Message $_.Exception.Message -Level "ERROR"
    exit 1
}
