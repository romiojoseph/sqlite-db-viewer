[CmdletBinding()]
param(
    [string]$ExePath = '',
    [switch]$Unregister
)

$ErrorActionPreference = 'Stop'

$ProgId = 'DBLens.File'
$FriendlyName = 'DB Lens File'
$AppName = 'DB Lens'
$CapabilitiesKey = 'HKCU:\Software\DBLens\Capabilities'
$RegisteredAppsKey = 'HKCU:\Software\RegisteredApplications'
$ClassesRoot = 'HKCU:\Software\Classes'
$Extensions = @('.db', '.sqlite', '.sqlite3', '.parquet', '.sql')
$ReleaseDir = Join-Path $PSScriptRoot '..\build\windows\x64\runner\Release'
$DefaultExePath = Join-Path $ReleaseDir 'DbLens.exe'

function Invoke-ExplorerRefresh {
    $signature = @'
using System;
using System.Runtime.InteropServices;

public static class DBLensShellNativeMethods {
    [DllImport("shell32.dll")]
    public static extern void SHChangeNotify(int wEventId, int uFlags, IntPtr dwItem1, IntPtr dwItem2);
}
'@
    if (-not ('DBLensShellNativeMethods' -as [type])) {
        Add-Type -TypeDefinition $signature
    }

    # SHCNE_ASSOCCHANGED, SHCNF_IDLIST
    [DBLensShellNativeMethods]::SHChangeNotify(0x08000000, 0x0000, [IntPtr]::Zero, [IntPtr]::Zero)
}

function Show-Windows11Notes {
    Write-Host ''
    Write-Host 'Windows 11 default-app note:' -ForegroundColor Cyan
    Write-Host '  If an extension already has a locked default, select DB Lens once via:'
    Write-Host '    Right-click a file > Open with > Choose another app > Always'
    Write-Host '    or Settings > Apps > Default apps > DB Lens'
    Write-Host '  These associations are per-user under HKCU and do not require administrator rights.'
}

function Unregister-FileAssociations {
    $progIdKey = Join-Path $ClassesRoot $ProgId
    if (Test-Path -Path $progIdKey) {
        Remove-Item -Path $progIdKey -Recurse -Force
    }

    foreach ($ext in $Extensions) {
        $openWithKey = Join-Path (Join-Path $ClassesRoot $ext) 'OpenWithProgids'
        if (-not (Test-Path -Path $openWithKey)) {
            continue
        }

        $valueNames = @((Get-Item -Path $openWithKey).GetValueNames())
        if ($valueNames -contains $ProgId) {
            Remove-ItemProperty -Path $openWithKey -Name $ProgId -Force
        }

        $remainingValues = @((Get-Item -Path $openWithKey).GetValueNames())
        $remainingSubKeys = @(Get-ChildItem -Path $openWithKey -ErrorAction SilentlyContinue)
        if ($remainingValues.Count -eq 0 -and $remainingSubKeys.Count -eq 0) {
            Remove-Item -Path $openWithKey -Force
        }
    }

    if (Test-Path -Path $CapabilitiesKey) {
        Remove-Item -Path $CapabilitiesKey -Recurse -Force
    }

    $dbLensRoot = 'HKCU:\Software\DBLens'
    if (Test-Path -Path $dbLensRoot) {
        $dbLensValueNames = @((Get-Item -Path $dbLensRoot).GetValueNames())
        if ($dbLensValueNames -contains 'RegisteredExePath') {
            Remove-ItemProperty -Path $dbLensRoot -Name 'RegisteredExePath' -Force
        }
        $remainingValues = @((Get-Item -Path $dbLensRoot).GetValueNames())
        $remainingSubKeys = @(Get-ChildItem -Path $dbLensRoot -ErrorAction SilentlyContinue)
        if ($remainingValues.Count -eq 0 -and $remainingSubKeys.Count -eq 0) {
            Remove-Item -Path $dbLensRoot -Force
        }
    }

    if (Test-Path -Path $RegisteredAppsKey) {
        $registeredValueNames = @((Get-Item -Path $RegisteredAppsKey).GetValueNames())
        if ($registeredValueNames -contains $AppName) {
            Remove-ItemProperty -Path $RegisteredAppsKey -Name $AppName -Force
        }
    }

    Invoke-ExplorerRefresh
    Write-Host 'Removed DB Lens per-user file associations.' -ForegroundColor Green
}

function Register-FileAssociations {
    $candidateExe = if ([string]::IsNullOrWhiteSpace($ExePath)) { $DefaultExePath } else { $ExePath }
    if ([string]::IsNullOrWhiteSpace($ExePath) -and -not (Test-Path -Path $candidateExe)) {
        $fallbackExe = Join-Path $ReleaseDir 'db_lens.exe'
        if (Test-Path -Path $fallbackExe) {
            $candidateExe = $fallbackExe
        }
    }

    if (-not (Test-Path -Path $candidateExe -PathType Leaf)) {
        Write-Host "ERROR: Executable not found: $candidateExe" -ForegroundColor Red
        Write-Host 'Build the Windows release first (for example: .\build.ps1), or pass -ExePath <path>.' -ForegroundColor Yellow
        exit 1
    }

    $resolvedExe = (Resolve-Path -Path $candidateExe).Path

    $progIdKey = Join-Path $ClassesRoot $ProgId
    New-Item -Path $progIdKey -Force | Out-Null
    Set-Item -Path $progIdKey -Value $FriendlyName
    New-ItemProperty -Path $progIdKey -Name 'DefaultIcon' -Value ('"{0}",0' -f $resolvedExe) -PropertyType String -Force | Out-Null

    $commandKey = Join-Path $progIdKey 'shell\open\command'
    New-Item -Path $commandKey -Force | Out-Null
    Set-Item -Path $commandKey -Value ('"{0}" "%1"' -f $resolvedExe)

    foreach ($ext in $Extensions) {
        $extKey = Join-Path $ClassesRoot $ext
        New-Item -Path $extKey -Force | Out-Null

        $openWithKey = Join-Path $extKey 'OpenWithProgids'
        New-Item -Path $openWithKey -Force | Out-Null
        New-ItemProperty -Path $openWithKey -Name $ProgId -Value '' -PropertyType String -Force | Out-Null
    }

    $dbLensRoot = 'HKCU:\Software\DBLens'
    New-Item -Path $dbLensRoot -Force | Out-Null
    New-ItemProperty -Path $dbLensRoot -Name 'RegisteredExePath' -Value $resolvedExe -PropertyType String -Force | Out-Null

    New-Item -Path $CapabilitiesKey -Force | Out-Null
    New-ItemProperty -Path $CapabilitiesKey -Name 'ApplicationName' -Value $AppName -PropertyType String -Force | Out-Null
    New-ItemProperty -Path $CapabilitiesKey -Name 'ApplicationDescription' -Value 'View SQLite databases, Parquet files, and SQL scripts with DB Lens.' -PropertyType String -Force | Out-Null

    $fileAssociationsKey = Join-Path $CapabilitiesKey 'FileAssociations'
    New-Item -Path $fileAssociationsKey -Force | Out-Null
    foreach ($ext in $Extensions) {
        New-ItemProperty -Path $fileAssociationsKey -Name $ext -Value $ProgId -PropertyType String -Force | Out-Null
    }

    New-Item -Path $RegisteredAppsKey -Force | Out-Null
    New-ItemProperty -Path $RegisteredAppsKey -Name $AppName -Value 'Software\DBLens\Capabilities' -PropertyType String -Force | Out-Null

    Invoke-ExplorerRefresh
    Write-Host "Registered DB Lens file associations for: $($Extensions -join ', ')" -ForegroundColor Green
    Write-Host "Executable: $resolvedExe"
}

if ($Unregister) {
    Unregister-FileAssociations
} else {
    Register-FileAssociations
}

Show-Windows11Notes
