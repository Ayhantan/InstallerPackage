[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$MsiPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$ScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$OutputPath = Join-Path $ScriptRoot "msi-properties.txt"

function Get-MsiPropertyValue {
    param(
        [Parameter(Mandatory = $true)]
        $Database,
        [Parameter(Mandatory = $true)]
        [string]$PropertyName
    )

    $view = $null
    try {
        $query = "SELECT `Value` FROM `Property` WHERE `Property`='{0}'" -f $PropertyName
        $view = $Database.GetType().InvokeMember("OpenView", "InvokeMethod", $null, $Database, @($query))
        $null = $view.GetType().InvokeMember("Execute", "InvokeMethod", $null, $view, $null)
        $record = $view.GetType().InvokeMember("Fetch", "InvokeMethod", $null, $view, $null)
        if ($null -eq $record) {
            return "Not found"
        }

        $value = $record.GetType().InvokeMember("StringData", "GetProperty", $null, $record, 1)
        if ([string]::IsNullOrWhiteSpace($value)) {
            return "Not found"
        }

        return $value
    }
    catch {
        return "Not found"
    }
    finally {
        if ($null -ne $view) {
            [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($view)
        }
    }
}

function Test-RemoveExistingProductsInSequence {
    param(
        [Parameter(Mandatory = $true)]
        $Database
    )

    $view = $null
    try {
        $query = "SELECT `Action` FROM `InstallExecuteSequence` WHERE `Action`='RemoveExistingProducts'"
        $view = $Database.GetType().InvokeMember("OpenView", "InvokeMethod", $null, $Database, @($query))
        $null = $view.GetType().InvokeMember("Execute", "InvokeMethod", $null, $view, $null)
        $record = $view.GetType().InvokeMember("Fetch", "InvokeMethod", $null, $view, $null)
        if ($null -eq $record) {
            return "No"
        }

        return "Yes"
    }
    catch {
        return "Not found"
    }
    finally {
        if ($null -ne $view) {
            [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($view)
        }
    }
}

function Get-SummaryInformationValue {
    param(
        [Parameter(Mandatory = $true)]
        $SummaryInformation,
        [Parameter(Mandatory = $true)]
        [int]$PropertyId
    )

    try {
        $value = $SummaryInformation.GetType().InvokeMember("Property", "GetProperty", $null, $SummaryInformation, $PropertyId)
        if ($null -eq $value -or [string]::IsNullOrWhiteSpace([string]$value)) {
            return "Not found"
        }

        return [string]$value
    }
    catch {
        return "Not found"
    }
}

try {
    $resolvedPath = Resolve-Path -LiteralPath $MsiPath -ErrorAction Stop
    $msiItem = Get-Item -LiteralPath $resolvedPath.Path -ErrorAction Stop
}
catch {
    throw "MSI file was not found: $MsiPath"
}

$installer = $null
$database = $null
$summaryInformation = $null

try {
    $installer = New-Object -ComObject WindowsInstaller.Installer
    $database = $installer.GetType().InvokeMember("OpenDatabase", "InvokeMethod", $null, $installer, @($msiItem.FullName, 0))
    $summaryInformation = $database.GetType().InvokeMember("SummaryInformation", "GetProperty", $null, $database, 0)
}
catch {
    throw "MSI could not be opened: $($msiItem.FullName). $($_.Exception.Message)"
}

try {
    $productName = Get-MsiPropertyValue -Database $database -PropertyName "ProductName"
    $productVersion = Get-MsiPropertyValue -Database $database -PropertyName "ProductVersion"
    $manufacturer = Get-MsiPropertyValue -Database $database -PropertyName "Manufacturer"
    $productCode = Get-MsiPropertyValue -Database $database -PropertyName "ProductCode"
    $upgradeCode = Get-MsiPropertyValue -Database $database -PropertyName "UpgradeCode"
    $allUsers = Get-MsiPropertyValue -Database $database -PropertyName "ALLUSERS"
    $removeExistingProducts = Test-RemoveExistingProductsInSequence -Database $database

    $summaryTitle = Get-SummaryInformationValue -SummaryInformation $summaryInformation -PropertyId 2
    $summarySubject = Get-SummaryInformationValue -SummaryInformation $summaryInformation -PropertyId 3
    $summaryAuthor = Get-SummaryInformationValue -SummaryInformation $summaryInformation -PropertyId 4
    $summaryKeywords = Get-SummaryInformationValue -SummaryInformation $summaryInformation -PropertyId 5
    $summaryComments = Get-SummaryInformationValue -SummaryInformation $summaryInformation -PropertyId 6
    $summaryTemplate = Get-SummaryInformationValue -SummaryInformation $summaryInformation -PropertyId 7
    $summaryLastSavedBy = Get-SummaryInformationValue -SummaryInformation $summaryInformation -PropertyId 8
    $summaryRevision = Get-SummaryInformationValue -SummaryInformation $summaryInformation -PropertyId 9
    $summaryCreated = Get-SummaryInformationValue -SummaryInformation $summaryInformation -PropertyId 12
    $summaryLastPrinted = Get-SummaryInformationValue -SummaryInformation $summaryInformation -PropertyId 11
    $summaryLastSaved = Get-SummaryInformationValue -SummaryInformation $summaryInformation -PropertyId 13
    $summaryPageCount = Get-SummaryInformationValue -SummaryInformation $summaryInformation -PropertyId 14
    $summaryWordCount = Get-SummaryInformationValue -SummaryInformation $summaryInformation -PropertyId 15
    $summaryCharacterCount = Get-SummaryInformationValue -SummaryInformation $summaryInformation -PropertyId 16
    $summaryCreatingApp = Get-SummaryInformationValue -SummaryInformation $summaryInformation -PropertyId 18
    $summarySecurity = Get-SummaryInformationValue -SummaryInformation $summaryInformation -PropertyId 19
}
finally {
    if ($null -ne $summaryInformation) {
        [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($summaryInformation)
    }
    if ($null -ne $database) {
        [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($database)
    }
    if ($null -ne $installer) {
        [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($installer)
    }
}

$collectedAt = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$lines = @(
    "============================================================",
    "CollectedAt                  : $collectedAt",
    "MsiFileName                  : $($msiItem.Name)",
    "MsiFilePath                  : $($msiItem.FullName)",
    "ProductName                  : $productName",
    "ProductVersion               : $productVersion",
    "Manufacturer                 : $manufacturer",
    "ProductCode                  : $productCode",
    "UpgradeCode                  : $upgradeCode",
    "ALLUSERS                     : $allUsers",
    "RemoveExistingProductsExists : $removeExistingProducts",
    "SummaryInformation.Title     : $summaryTitle",
    "SummaryInformation.Subject   : $summarySubject",
    "SummaryInformation.Author    : $summaryAuthor",
    "SummaryInformation.Keywords  : $summaryKeywords",
    "SummaryInformation.Comments  : $summaryComments",
    "SummaryInformation.Template  : $summaryTemplate",
    "SummaryInformation.LastSavedBy : $summaryLastSavedBy",
    "SummaryInformation.Revision  : $summaryRevision",
    "SummaryInformation.Created   : $summaryCreated",
    "SummaryInformation.LastPrinted : $summaryLastPrinted",
    "SummaryInformation.LastSaved : $summaryLastSaved",
    "SummaryInformation.PageCount : $summaryPageCount",
    "SummaryInformation.WordCount : $summaryWordCount",
    "SummaryInformation.CharacterCount : $summaryCharacterCount",
    "SummaryInformation.CreatingApp : $summaryCreatingApp",
    "SummaryInformation.Security  : $summarySecurity",
    ""
)

try {
    Add-Content -LiteralPath $OutputPath -Value $lines
}
catch {
    throw "Failed to append MSI properties to '$OutputPath': $($_.Exception.Message)"
}

$lines | ForEach-Object { Write-Output $_ }
