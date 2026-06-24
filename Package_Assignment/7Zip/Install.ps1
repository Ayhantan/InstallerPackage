[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$InstallerPath,

    [string]$LogDir = "",

    [string]$TargetVersion = "TODO",

    [string]$ProductCode = "TODO",

    [string]$InstallDir = "C:\Program Files\7-Zip",

    [int]$MinimumDiskGB = 0,

    [int]$MinimumRamGB = 0
)

# Package_Assignment - 7Zip - Install
# Purpose: Install 7-Zip MSI x64 via MSI.
# Notes:
# - Uses msiexec.exe for installation.
# - Passes INSTALLDIR to the MSI.
# - Runs detection before install and verification after install.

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
$LogPath = Join-Path $LogDir ("Install_{0}.log" -f $Timestamp)
$MsiLogPath = Join-Path $LogDir ("Install_MSI_{0}.log" -f $Timestamp)
$DetectScript = Join-Path $ScriptRoot "Detect.ps1"
$RequirementsScript = Join-Path $ScriptRoot "Requirements.ps1"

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

function Get-MsiExitMessage {
    param(
        [Parameter(Mandatory = $true)]
        [int]$ExitCode
    )

    switch ($ExitCode) {
        0 { return "Success." }
        3010 { return "Success. Reboot required." }
        1603 { return "Fatal error during installation." }
        1618 { return "Another installation is already in progress." }
        1619 { return "The MSI package could not be opened." }
        1620 { return "The MSI package is invalid." }
        1638 { return "Another version of this product is already installed." }
        default { return "Unexpected msiexec exit code." }
    }
}

try {
    Write-Log -Message "7-Zip install script started."
    Write-Log -Message ("InstallerPath: {0}" -f $InstallerPath)
    Write-Log -Message ("LogDir: {0}" -f $LogDir)
    Write-Log -Message ("TargetVersion: {0}" -f $TargetVersion)
    Write-Log -Message ("ProductCode: {0}" -f $ProductCode)
    Write-Log -Message ("InstallDir: {0}" -f $InstallDir)

    $resolvedInstallerPath = Resolve-Path -LiteralPath $InstallerPath -ErrorAction Stop
    $installerItem = Get-Item -LiteralPath $resolvedInstallerPath.Path -ErrorAction Stop
    Write-Log -Message ("Resolved installer path: {0}" -f $installerItem.FullName)

    if (-not (Test-Path -LiteralPath $DetectScript)) {
        throw "Detect.ps1 was not found."
    }

    Write-Log -Message "Running pre-install detection."
    & $DetectScript -TargetVersion $TargetVersion -ProductCode $ProductCode -InstallDir $InstallDir -LogDir $LogDir
    $detectBeforeExitCode = $LASTEXITCODE
    Write-Log -Message ("Pre-install detect exit code: {0}" -f $detectBeforeExitCode)
    if ($detectBeforeExitCode -eq 0) {
        Write-Log -Message "7-Zip is already installed at target version or higher. No action required."
        exit 0
    }

    if (-not (Test-Path -LiteralPath $RequirementsScript)) {
        throw "Requirements.ps1 was not found."
    }

    Write-Log -Message "Running requirement checks."
    & $RequirementsScript -LogDir $LogDir -MinimumDiskGB $MinimumDiskGB -MinimumRamGB $MinimumRamGB
    $requirementsExitCode = $LASTEXITCODE
    Write-Log -Message ("Requirements exit code: {0}" -f $requirementsExitCode)
    if ($requirementsExitCode -ne 0) {
        throw "Requirement checks failed."
    }

    $msiArguments = @(
        "/i"
        "`"$($installerItem.FullName)`""
        "/qn"
        "/norestart"
        "/L*v"
        "`"$MsiLogPath`""
        "INSTALLDIR=`"$InstallDir`""
    )

    Write-Log -Message "Starting msiexec installation."
    $process = Start-Process -FilePath "msiexec.exe" -ArgumentList $msiArguments -Wait -PassThru
    $msiExitCode = $process.ExitCode
    Write-Log -Message ("msiexec exit code: {0} ({1})" -f $msiExitCode, (Get-MsiExitMessage -ExitCode $msiExitCode))

    switch ($msiExitCode) {
        0 { }
        3010 { }
        1638 {
            Write-Log -Message "msiexec reported another version is already installed. Verifying current state with detection." -Level "WARN"
        }
        1603 { throw (Get-MsiExitMessage -ExitCode $msiExitCode) }
        1618 { throw (Get-MsiExitMessage -ExitCode $msiExitCode) }
        1619 { throw (Get-MsiExitMessage -ExitCode $msiExitCode) }
        1620 { throw (Get-MsiExitMessage -ExitCode $msiExitCode) }
        default { throw ("Unhandled msiexec exit code: {0}" -f $msiExitCode) }
    }

    Write-Log -Message "Running post-install detection."
    & $DetectScript -TargetVersion $TargetVersion -ProductCode $ProductCode -InstallDir $InstallDir -LogDir $LogDir
    $detectAfterExitCode = $LASTEXITCODE
    Write-Log -Message ("Post-install detect exit code: {0}" -f $detectAfterExitCode)
    if ($detectAfterExitCode -ne 0) {
        throw "Post-install detection failed."
    }

    if ($msiExitCode -eq 3010) {
        Write-Log -Message "Install completed and reboot is required." -Level "WARN"
        exit 3010
    }

    Write-Log -Message "Install completed successfully."
    exit 0
}
catch {
    Write-Log -Message $_.Exception.Message -Level "ERROR"
    exit 1
}
