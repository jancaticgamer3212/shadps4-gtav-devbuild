param(
    [string]$ExePath = (Join-Path $PSScriptRoot 'shadPS4.exe'),
    [switch]$Restore,
    [string]$LauncherDir = (Join-Path $env:APPDATA 'shadPS4QtLauncher')
)

$ErrorActionPreference = 'Stop'

$manifestPath = Join-Path $LauncherDir 'versions.json'
if (-not (Test-Path $manifestPath)) {
    throw "Qt launcher not found at $LauncherDir. Install shadPS4 v.0.21.0 through the launcher's Version Manager first."
}

$entries = Get-Content $manifestPath -Raw | ConvertFrom-Json
$entry = $entries | Where-Object { $_.name -eq 'v.0.21.0' } | Select-Object -First 1
if (-not $entry) {
    $names = ($entries | ForEach-Object { $_.name }) -join ', '
    throw "No v.0.21.0 entry in versions.json (found: $names). Install v.0.21.0 via the launcher first."
}

$target = $entry.path -replace '/', '\'
$backup = "$target.stock-backup"
$legacyBackup = "$target.orig"
if (-not (Test-Path $backup) -and (Test-Path $legacyBackup)) {
    $backup = $legacyBackup
}

if ($Restore) {
    if (-not (Test-Path $backup)) {
        throw "No stock backup found at $target.stock-backup"
    }
    Copy-Item $backup $target -Force
    Write-Output "Restored stock shadPS4.exe from $backup"
    exit 0
}

if (-not (Test-Path $ExePath)) {
    throw "Patched shadPS4.exe not found at $ExePath. Put install-launcher.cmd and shadPS4.exe in the same folder."
}

try {
    $srcHash = (Get-FileHash $ExePath).Hash
    $dstHash = (Get-FileHash $target).Hash
} catch {
    throw "Could not read $target. Close the Qt launcher and try again."
}

if ($srcHash -eq $dstHash) {
    Write-Output "Already installed: $target"
    exit 0
}

if (-not (Test-Path $backup)) {
    Copy-Item $target $backup
    Write-Output "Backed up stock exe -> $backup"
}

Copy-Item $ExePath $target -Force
Write-Output "Installed patched exe -> $target"
Write-Output "Select v.0.21.0 in the launcher and start the game."