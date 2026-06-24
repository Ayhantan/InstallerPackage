[CmdletBinding()]
param(
    [string]$TargetVersion = "TODO",

    [string]$ProductCode = "TODO",

    [string]$LogDir = ""
)

# Package_Assignment - Firefox - Detect
# Purpose: Detect Mozilla Firefox ESR Turkish Package x86.
# Detection rules:
# - Check both HKLM uninstall hives
# - DisplayName must contain Mozilla Firefox and ESR
# - DisplayVersion >= TargetVersion when TargetVersion is provided
# - firefox.exe expected under Program Files (x86)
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
$FirefoxBasePath = if (-not [string]::IsNullOrWhiteSpace(${env:ProgramFiles(x86)})) { ${env:ProgramFiles(x86)} } else { $env:ProgramFiles }
$FirefoxExePath = Join-Path $FirefoxBasePath "Mozilla Firefox\firefox.exe"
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
                Write-Log -Message ("Firefox ESR registry entry found in: {0}" -f $registryPath)
                return $properties
            }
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
    foreach ($registryPath in $UninstallRegistryPaths) {
        $candidatePath = Join-Path $registryPath ("{{{0}}}" -f $normalizedExpected)
        if (Test-Path -LiteralPath $candidatePath) {
            Write-Log -Message ("ProductCode match found in uninstall registry: {0}" -f $ExpectedProductCode)
            return $true
        }
    }

    Write-Log -Message ("ProductCode was provided but not found in uninstall registries: {0}" -f $ExpectedProductCode) -Level "WARN"
    return $false
}

try {
    Write-Log -Message "Firefox detection started."
    Write-Log -Message ("TargetVersion: {0}" -f $TargetVersion)
    Write-Log -Message ("ProductCode: {0}" -f $ProductCode)
    Write-Log -Message ("Expected firefox.exe path: {0}" -f $FirefoxExePath)

    $registryEntry = Get-FirefoxRegistryEntry
    if ($null -eq $registryEntry) {
        Write-Log -Message "Firefox ESR was not found in the uninstall registries." -Level "WARN"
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

    if (-not (Test-Path -LiteralPath $FirefoxExePath)) {
        Write-Log -Message "firefox.exe was not found at the expected path." -Level "WARN"
        exit 1
    }

    $fileVersion = (Get-Item -LiteralPath $FirefoxExePath).VersionInfo.ProductVersion
    Write-Log -Message ("firefox.exe file version: {0}" -f $fileVersion)

    $fileVersionOk = Test-VersionAtLeast -CurrentVersion $fileVersion -RequiredVersion $TargetVersion
    if (-not $fileVersionOk) {
        Write-Log -Message "firefox.exe file version is lower than TargetVersion." -Level "WARN"
        exit 1
    }

    $productCodeOk = Test-ProductCodeMatch -ExpectedProductCode $ProductCode
    if (-not $productCodeOk) {
        exit 1
    }

    Write-Log -Message "Firefox detection succeeded."
    exit 0
}
catch {
    Write-Log -Message $_.Exception.Message -Level "ERROR"
    exit 1
}
