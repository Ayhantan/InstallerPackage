[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$InstallerPath,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$ProductName
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$ScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$HashesPath = Join-Path $ScriptRoot "hashes.txt"
$AuthenticodePath = Join-Path $ScriptRoot "authenticode.txt"
$FileVersionPath = Join-Path $ScriptRoot "file-version.txt"

function Write-Section {
    param(
        [Parameter(Mandatory = $true)]
        [string]$OutputPath,
        [Parameter(Mandatory = $true)]
        [string[]]$Lines
    )

    Add-Content -LiteralPath $OutputPath -Value $Lines
    Add-Content -LiteralPath $OutputPath -Value ""
}

function Get-TimestampInfo {
    param(
        [Parameter(Mandatory = $true)]
        [System.Management.Automation.Signature]$Signature
    )

    if ($null -eq $Signature.TimeStamperCertificate) {
        return "Not present"
    }

    $notBefore = $Signature.TimeStamperCertificate.NotBefore.ToString("yyyy-MM-dd HH:mm:ss")
    $notAfter = $Signature.TimeStamperCertificate.NotAfter.ToString("yyyy-MM-dd HH:mm:ss")
    return "Present | Subject: {0} | ValidFrom: {1} | ValidTo: {2}" -f `
        $Signature.TimeStamperCertificate.Subject, `
        $notBefore, `
        $notAfter
}

try {
    $resolvedInstallerPath = Resolve-Path -LiteralPath $InstallerPath -ErrorAction Stop
    $installerItem = Get-Item -LiteralPath $resolvedInstallerPath.Path -ErrorAction Stop
}
catch {
    throw "Installer file was not found: $InstallerPath"
}

try {
    $hash = Get-FileHash -LiteralPath $installerItem.FullName -Algorithm SHA256
    $signature = Get-AuthenticodeSignature -LiteralPath $installerItem.FullName
    $versionInfo = $installerItem.VersionInfo
}
catch {
    throw "Evidence collection failed for '$($installerItem.FullName)': $($_.Exception.Message)"
}

$collectedAt = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$fileSizeBytes = $installerItem.Length
$signatureSubject = if ($null -ne $signature.SignerCertificate) { $signature.SignerCertificate.Subject } else { "Not present" }
$signatureIssuer = if ($null -ne $signature.SignerCertificate) { $signature.SignerCertificate.Issuer } else { "Not present" }
$timestampInfo = Get-TimestampInfo -Signature $signature
$fileVersion = if ([string]::IsNullOrWhiteSpace($versionInfo.FileVersion)) { "Not present" } else { $versionInfo.FileVersion }
$productVersion = if ([string]::IsNullOrWhiteSpace($versionInfo.ProductVersion)) { "Not present" } else { $versionInfo.ProductVersion }

$hashLines = @(
    "============================================================",
    "CollectedAt   : $collectedAt",
    "ProductName   : $ProductName",
    "FileName      : $($installerItem.Name)",
    "FilePath      : $($installerItem.FullName)",
    "FileSizeBytes : $fileSizeBytes",
    "SHA256        : $($hash.Hash)"
)

$authenticodeLines = @(
    "============================================================",
    "CollectedAt              : $collectedAt",
    "ProductName              : $ProductName",
    "FileName                 : $($installerItem.Name)",
    "FilePath                 : $($installerItem.FullName)",
    "AuthenticodeStatus       : $($signature.Status)",
    "SignerCertificateSubject : $signatureSubject",
    "SignerCertificateIssuer  : $signatureIssuer",
    "Timestamp                : $timestampInfo"
)

$fileVersionLines = @(
    "============================================================",
    "CollectedAt    : $collectedAt",
    "ProductName    : $ProductName",
    "FileName       : $($installerItem.Name)",
    "FilePath       : $($installerItem.FullName)",
    "FileVersion    : $fileVersion",
    "ProductVersion : $productVersion"
)

try {
    Write-Section -OutputPath $HashesPath -Lines $hashLines
    Write-Section -OutputPath $AuthenticodePath -Lines $authenticodeLines
    Write-Section -OutputPath $FileVersionPath -Lines $fileVersionLines
}
catch {
    throw "Failed to append evidence output: $($_.Exception.Message)"
}

Write-Output "Evidence collection completed successfully."
Write-Output "ProductName   : $ProductName"
Write-Output "FileName      : $($installerItem.Name)"
Write-Output "FilePath      : $($installerItem.FullName)"
Write-Output "FileSizeBytes : $fileSizeBytes"
Write-Output "SHA256        : $($hash.Hash)"
Write-Output "Signature     : $($signature.Status)"
Write-Output "FileVersion   : $fileVersion"
Write-Output "ProductVersion: $productVersion"
