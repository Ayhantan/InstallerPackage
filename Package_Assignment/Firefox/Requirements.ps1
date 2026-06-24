[CmdletBinding()]
param(
    [string]$LogDir = "",

    [int]$MinimumDiskGB = 0,

    [int]$MinimumRamGB = 0
)

# Package_Assignment - Firefox - Requirements
# Purpose: Validate environment requirements for Mozilla Firefox ESR Turkish Package x86.
# Requirements:
# - Windows OS
# - Admin rights
# - x86 application allowed on x64 Windows
# - Disk space check
# - RAM information logged
# - Pending reboot check
# - Windows Installer service check

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$ScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
if ([string]::IsNullOrWhiteSpace($LogDir)) {
    $LogDir = Join-Path $ScriptRoot "Logs"
}
if (-not (Test-Path -LiteralPath $LogDir)) {
    New-Item -ItemType Directory -Path $LogDir -Force | Out-Null
}

$LogPath = Join-Path $LogDir "Requirements.log"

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

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Test-PendingReboot {
    $rebootKeys = @(
        "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending",
        "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired"
    )

    foreach ($key in $rebootKeys) {
        if (Test-Path -LiteralPath $key) {
            Write-Log -Message ("Pending reboot key detected: {0}" -f $key) -Level "WARN"
            return $true
        }
    }

    $sessionManagerPath = "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager"
    $sessionManager = Get-ItemProperty -LiteralPath $sessionManagerPath -ErrorAction SilentlyContinue
    if ($null -ne $sessionManager -and $sessionManager.PendingFileRenameOperations) {
        Write-Log -Message "PendingFileRenameOperations detected." -Level "WARN"
        return $true
    }

    return $false
}

try {
    Write-Log -Message "Firefox requirement checks started."

    if (-not (Test-IsAdministrator)) {
        throw "Administrator rights are required."
    }
    Write-Log -Message "Administrator rights confirmed."

    $operatingSystem = Get-CimInstance -ClassName Win32_OperatingSystem
    $computerSystem = Get-CimInstance -ClassName Win32_ComputerSystem
    Write-Log -Message ("Operating system: {0}" -f $operatingSystem.Caption)
    Write-Log -Message ("System type: {0}" -f $computerSystem.SystemType)

    if ($operatingSystem.Caption -notlike "*Windows*") {
        throw "Unsupported operating system."
    }

    if ($computerSystem.SystemType -notin @("X86-based PC", "x64-based PC")) {
        throw "Unsupported Windows architecture for Firefox x86 package."
    }

    $systemDrive = [System.IO.Path]::GetPathRoot($env:SystemRoot).TrimEnd('\')
    $disk = Get-CimInstance -ClassName Win32_LogicalDisk -Filter ("DeviceID='{0}'" -f $systemDrive)
    $freeDiskGB = [math]::Round(($disk.FreeSpace / 1GB), 2)
    Write-Log -Message ("Free disk space on {0}: {1} GB" -f $systemDrive, $freeDiskGB)
    if ($MinimumDiskGB -gt 0 -and $freeDiskGB -lt $MinimumDiskGB) {
        throw ("Insufficient disk space. Required: {0} GB, Available: {1} GB." -f $MinimumDiskGB, $freeDiskGB)
    }
    if ($MinimumDiskGB -le 0) {
        Write-Log -Message "MinimumDiskGB is not configured. Disk space was logged only." -Level "WARN"
    }

    $ramGB = [math]::Round(($computerSystem.TotalPhysicalMemory / 1GB), 2)
    Write-Log -Message ("Installed RAM: {0} GB" -f $ramGB)
    if ($MinimumRamGB -gt 0 -and $ramGB -lt $MinimumRamGB) {
        throw ("Insufficient RAM. Required: {0} GB, Available: {1} GB." -f $MinimumRamGB, $ramGB)
    }
    if ($MinimumRamGB -le 0) {
        Write-Log -Message "MinimumRamGB is not configured. RAM value was logged only." -Level "WARN"
    }

    if (Test-PendingReboot) {
        throw "Pending reboot detected."
    }
    Write-Log -Message "No pending reboot detected."

    $msiService = Get-Service -Name "msiserver" -ErrorAction Stop
    $msiServiceConfig = Get-CimInstance -ClassName Win32_Service -Filter "Name='msiserver'"
    Write-Log -Message ("Windows Installer service status: {0}" -f $msiService.Status)
    Write-Log -Message ("Windows Installer service start mode: {0}" -f $msiServiceConfig.StartMode)
    if ($msiServiceConfig.StartMode -eq "Disabled") {
        throw "Windows Installer service is disabled."
    }

    Write-Log -Message "Requirement checks passed."
    exit 0
}
catch {
    Write-Log -Message $_.Exception.Message -Level "ERROR"
    exit 1
}
