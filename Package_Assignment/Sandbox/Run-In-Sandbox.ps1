[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$ProjectRoot = "C:\Sandbox\Package_Assignment"
$EvidencePath = Join-Path $ProjectRoot "Evidence\msi-properties.txt"
$ResultsPath = Join-Path $ProjectRoot "Sandbox-Test-Results.md"

function Write-ResultLine {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Line
    )

    Add-Content -LiteralPath $ResultsPath -Value $Line
    Write-Output $Line
}

function Get-MsiSection {
    param(
        [Parameter(Mandatory = $true)]
        [string]$FileName
    )

    $lines = Get-Content -LiteralPath $EvidencePath
    $capture = $false
    $section = @()

    foreach ($line in $lines) {
        if ($line -match '^=+$') {
            if ($capture) {
                break
            }
            continue
        }

        if ($line -eq ("MsiFileName                  : {0}" -f $FileName)) {
            $capture = $true
        }

        if ($capture) {
            $section += $line
        }
    }

    if ($section.Count -eq 0) {
        throw "Could not find MSI section for $FileName"
    }

    return $section
}

function Get-SectionValue {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Section,
        [Parameter(Mandatory = $true)]
        [string]$Key
    )

    foreach ($line in $Section) {
        if ($line -like ("{0}*" -f $Key)) {
            return ($line -split ":", 2)[1].Trim()
        }
    }

    throw "Could not find key '$Key' in MSI section."
}

function Invoke-TestCommand {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Label,
        [Parameter(Mandatory = $true)]
        [string]$ScriptPath,
        [string[]]$Arguments = @()
    )

    $allArguments = @("-ExecutionPolicy", "Bypass", "-File", $ScriptPath) + $Arguments
    $previewParts = @()

    foreach ($argument in $allArguments) {
        if ($argument -match '\s') {
            $previewParts += ('"{0}"' -f $argument)
        }
        else {
            $previewParts += $argument
        }
    }

    Write-ResultLine "## $Label"
    Write-ResultLine ""
    Write-ResultLine '```powershell'
    Write-ResultLine ("powershell.exe {0}" -f ($previewParts -join ' '))
    Write-ResultLine '```'

    & powershell.exe @allArguments
    $exitCode = $LASTEXITCODE

    Write-ResultLine ""
    Write-ResultLine ("- ExitCode: {0}" -f $exitCode)
    Write-ResultLine ""

    return $exitCode
}

if (-not (Test-Path -LiteralPath $ProjectRoot)) {
    throw "Mapped project root was not found: $ProjectRoot"
}

Set-Location -LiteralPath $ProjectRoot

$chromeSection = Get-MsiSection -FileName "GoogleChromeStandaloneEnterprise64.msi"
$firefoxSection = Get-MsiSection -FileName "Firefox Setup 140.12.0esr.msi"
$sevenZipSection = Get-MsiSection -FileName "7z2601-x64.msi"

$chromeVersion = Get-SectionValue -Section $chromeSection -Key "ProductVersion"
$chromeProductCode = Get-SectionValue -Section $chromeSection -Key "ProductCode"

$firefoxVersion = Get-SectionValue -Section $firefoxSection -Key "ProductVersion"
$firefoxProductCode = Get-SectionValue -Section $firefoxSection -Key "ProductCode"

$sevenZipVersion = Get-SectionValue -Section $sevenZipSection -Key "ProductVersion"
$sevenZipProductCode = Get-SectionValue -Section $sevenZipSection -Key "ProductCode"

Set-Content -LiteralPath $ResultsPath -Value @(
    "# Sandbox Test Results",
    "",
    "- StartedAt: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')",
    "- ProjectRoot: $ProjectRoot",
    "- Networking: Disabled",
    ""
)

$testMatrix = @(
    @{
        Name = "Chrome"
        Requirements = ".\Chrome\Requirements.ps1"
        Detect = ".\Chrome\Detect.ps1"
        Install = ".\Chrome\Install.ps1"
        DetectArgs = @("-TargetVersion", $chromeVersion, "-ProductCode", $chromeProductCode)
        InstallArgs = @("-InstallerPath", ".\Installers\GoogleChromeStandaloneEnterprise64.msi", "-TargetVersion", $chromeVersion, "-ProductCode", $chromeProductCode)
    },
    @{
        Name = "Firefox"
        Requirements = ".\Firefox\Requirements.ps1"
        Detect = ".\Firefox\Detect.ps1"
        Install = ".\Firefox\Install.ps1"
        DetectArgs = @("-TargetVersion", $firefoxVersion, "-ProductCode", $firefoxProductCode)
        InstallArgs = @("-InstallerPath", ".\Installers\Firefox Setup 140.12.0esr.msi", "-TargetVersion", $firefoxVersion, "-ProductCode", $firefoxProductCode)
    },
    @{
        Name = "7Zip"
        Requirements = ".\7Zip\Requirements.ps1"
        Detect = ".\7Zip\Detect.ps1"
        Install = ".\7Zip\Install.ps1"
        DetectArgs = @("-TargetVersion", $sevenZipVersion, "-ProductCode", $sevenZipProductCode)
        InstallArgs = @("-InstallerPath", ".\Installers\7z2601-x64.msi", "-TargetVersion", $sevenZipVersion, "-ProductCode", $sevenZipProductCode)
    }
)

foreach ($item in $testMatrix) {
    Write-ResultLine "# $($item.Name)"
    Write-ResultLine ""

    [void](Invoke-TestCommand -Label "$($item.Name) Requirements" -ScriptPath $item.Requirements)
    [void](Invoke-TestCommand -Label "$($item.Name) Detect Before Install" -ScriptPath $item.Detect -Arguments $item.DetectArgs)
    [void](Invoke-TestCommand -Label "$($item.Name) Install" -ScriptPath $item.Install -Arguments $item.InstallArgs)
    [void](Invoke-TestCommand -Label "$($item.Name) Detect After Install" -ScriptPath $item.Detect -Arguments $item.DetectArgs)
}

Write-ResultLine "# Log Inventory"
Write-ResultLine ""

$logItems = Get-ChildItem -Recurse .\Chrome\Logs, .\Firefox\Logs, .\7Zip\Logs -ErrorAction SilentlyContinue
foreach ($logItem in $logItems) {
    Write-ResultLine ("- {0}" -f $logItem.FullName)
}

Write-ResultLine ""
Write-ResultLine ("- FinishedAt: {0}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))

notepad.exe $ResultsPath
