# Windows Release Build Helper for DB Lens
# Builds the Windows desktop app and optionally opens the output folder.

$ErrorActionPreference = "Stop"

$rootDir = if ($PSScriptRoot) { $PSScriptRoot } else { $PWD.Path }
$pubspecPath = Join-Path $rootDir "pubspec.yaml"

if (-not (Test-Path $pubspecPath)) {
    Write-Host "ERROR: pubspec.yaml not found at $pubspecPath" -ForegroundColor Red
    exit 1
}

$nameLine = Get-Content $pubspecPath | Where-Object { $_ -match "^name:\s*(.+)$" } | Select-Object -First 1
if (-not $nameLine) {
    Write-Host "ERROR: Could not find 'name:' field in pubspec.yaml." -ForegroundColor Red
    exit 1
}
$appName = ($nameLine -split "name:")[1].Trim()

function Get-WindowsReleaseDir {
    $candidates = @(
        (Join-Path $rootDir "build\windows\x64\runner\Release"),
        (Join-Path $rootDir "build\windows\runner\Release")
    )
    foreach ($dir in $candidates) {
        if (Test-Path $dir) { return $dir }
    }
    return $null
}

function Open-InExplorer([string]$path) {
    if (-not (Test-Path $path)) {
        Write-Host "Path does not exist: $path" -ForegroundColor Yellow
        return
    }
    if ((Get-Item $path) -is [System.IO.DirectoryInfo]) {
        Start-Process explorer.exe -ArgumentList "`"$path`""
    } else {
        Start-Process explorer.exe -ArgumentList "/select,`"$path`""
    }
}

Write-Host "==========================================" -ForegroundColor Cyan
Write-Host " DB Lens Windows Build: $appName" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan

$envFile = Join-Path $rootDir ".env"
if (Test-Path $envFile) {
    flutter build windows --release --dart-define-from-file=.env
} else {
    flutter build windows --release
}
if ($LASTEXITCODE -ne 0) {
    Write-Host "ERROR: Windows build failed." -ForegroundColor Red
    exit 1
}

$releaseDir = Get-WindowsReleaseDir
Write-Host "`nSUCCESS: Windows release build ready in $releaseDir" -ForegroundColor Green

$exe = if ($releaseDir) {
    Get-ChildItem -Path $releaseDir -Filter "*.exe" | Select-Object -First 1
} else {
    $null
}
$target = if ($exe) { $exe.FullName } else { $releaseDir }

$openFolder = Read-Host "Open Windows output folder in Explorer? (y/n) [Default: y]"
if ([string]::IsNullOrWhiteSpace($openFolder) -or $openFolder -match "^[yY]$") {
    Open-InExplorer $target
}
