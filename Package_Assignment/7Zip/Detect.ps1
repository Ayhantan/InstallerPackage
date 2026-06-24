[CmdletBinding()]
param(
    [string]$TargetVersion = "TODO",

    [string]$ProductCode = "TODO",

    [string]$InstallDir = "C:\Program Files\7-Zip",

    [string]$LogDir = ""
)

# Package_Assignment - 7Zip - Detect
# Purpose: Detect 7-Zip MSI x64.
# Detection rules:
# - HKLM uninstall registry in the 64-bit hive
# - DisplayName contains 7-Zip
# - DisplayVersion >= TargetVersion when TargetVersion is provided
# - 7zFM.exe under InstallDir
# - file version >= TargetVersion when TargetVersion is provided
# - ProductCode validation when ProductCode parameter is provided

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$ScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
if ([string]::IsNullOrWhiteSpace($LogDir)) {
    $LogDir = Join-Path $ScriptRoot "Logs"
}
if (-not (Test-Path -LiteralPath $LogDir)) {
    New-Item -ItemType Directory -Path $LogDir -Force | Out-Null
}

$LogPath = Join-Path $LogDir "Detect.log"
$SevenZipExePath = Join-Path $InstallDir "7zFM.exe"
$UninstallRegistryPath = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall"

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

function Test-VersionAtLeast {
    param(
        [string]$CurrentVersion,
        [string]$RequiredVersion
    )

    if ([string]::IsNullOrWhiteSpace($RequiredVersion) -or $RequiredVersion -eq "TODO") {
        return $true
    }

    if ([string]::IsNullOrWhiteSpace($CurrentVersion)) {
        return $false
    }

    try {
        return ([version]$CurrentVersion -ge [version]$RequiredVersion)
    }
    catch {
        Write-Log -Message ("Version comparison failed. Current='{0}', Required='{1}'." -f $CurrentVersion, $RequiredVersion) -Level "WARN"
        return $false
    }
}

function Get-SevenZipRegistryEntry {
    $items = Get-ChildItem -LiteralPath $UninstallRegistryPath -ErrorAction SilentlyContinue
    foreach ($item in $items) {
        $properties = Get-ItemProperty -LiteralPath $item.PSPath -ErrorAction SilentlyContinue
        if ($null -eq $properties) {
            continue
        }

        $displayName = [string](Get-OptionalPropertyValue -InputObject $properties -PropertyName "DisplayName")
        if ([string]::IsNullOrWhiteSpace($displayName)) {
            continue
        }

        if ($displayName -match "7-Zip") {
            return $properties
        }
    }

    return $null
}

function Test-ProductCodeMatch {
    param(
        [string]$ExpectedProductCode
    )

    if ([string]::IsNullOrWhiteSpace($ExpectedProductCode) -or $ExpectedProductCode -eq "TODO") {
        Write-Log -Message "ProductCode parameter not provided. ProductCode validation skipped."
        return $true
    }

    $normalizedExpected = $ExpectedProductCode.Trim().Trim("{}")
    $candidatePath = Join-Path $UninstallRegistryPath ("{{{0}}}" -f $normalizedExpected)
    if (Test-Path -LiteralPath $candidatePath) {
        Write-Log -Message ("ProductCode match found: {0}" -f $ExpectedProductCode)
        return $true
    }

    Write-Log -Message ("ProductCode was provided but not found in the 64-bit uninstall registry: {0}" -f $ExpectedProductCode) -Level "WARN"
    return $false
}

try {
    Write-Log -Message "7-Zip detection started."
    Write-Log -Message ("TargetVersion: {0}" -f $TargetVersion)
    Write-Log -Message ("ProductCode: {0}" -f $ProductCode)
    Write-Log -Message ("InstallDir: {0}" -f $InstallDir)
    Write-Log -Message ("Expected 7zFM.exe path: {0}" -f $SevenZipExePath)

    $registryEntry = Get-SevenZipRegistryEntry
    if ($null -eq $registryEntry) {
        Write-Log -Message "7-Zip was not found in the 64-bit uninstall registry." -Level "WARN"
        exit 1
    }

    $displayVersion = [string]$registryEntry.DisplayVersion
    Write-Log -Message ("Registry DisplayName: {0}" -f $registryEntry.DisplayName)
    Write-Log -Message ("Registry DisplayVersion: {0}" -f $displayVersion)

    $displayVersionOk = Test-VersionAtLeast -CurrentVersion $displayVersion -RequiredVersion $TargetVersion
    if (-not $displayVersionOk) {
        Write-Log -Message "Registry DisplayVersion is lower than TargetVersion." -Level "WARN"
        exit 1
    }

    if (-not (Test-Path -LiteralPath $SevenZipExePath)) {
        Write-Log -Message "7zFM.exe was not found at the expected path." -Level "WARN"
        exit 1
    }

    $fileVersion = (Get-Item -LiteralPath $SevenZipExePath).VersionInfo.ProductVersion
    Write-Log -Message ("7zFM.exe file version: {0}" -f $fileVersion)

    $fileVersionOk = Test-VersionAtLeast -CurrentVersion $fileVersion -RequiredVersion $TargetVersion
    if (-not $fileVersionOk) {
        Write-Log -Message "7zFM.exe file version is lower than TargetVersion." -Level "WARN"
        exit 1
    }

    $productCodeOk = Test-ProductCodeMatch -ExpectedProductCode $ProductCode
    if (-not $productCodeOk) {
        exit 1
    }

    Write-Log -Message "7-Zip detection succeeded."
    exit 0
}
catch {
    Write-Log -Message $_.Exception.Message -Level "ERROR"
    exit 1
}
