param(
    [string]$GameRoot,
    [string]$ConfigDir = (Join-Path $env:APPDATA 'shadPS4')
)

$ErrorActionPreference = 'Stop'

function Stop-WithMessage([string]$Message) {
    Write-Output $Message
    exit 1
}

if (-not $GameRoot) {
    foreach ($candidate in @($PSScriptRoot, 'X:\')) {
        if ($candidate -and (Test-Path (Join-Path $candidate 'gta5\build\dev_ng'))) {
            $GameRoot = $candidate
            break
        }
    }
}
if (-not $GameRoot) {
    Stop-WithMessage "Usage: setup-mounts.cmd <folder that contains gta5\build\dev_ng>"
}

$root = [System.IO.Path]::GetFullPath($GameRoot)
$base = $root.TrimEnd('\')
$elf = "$base\gta5\build\dev_ng\game_orbis_release.elf"
if (-not (Test-Path $elf)) {
    Stop-WithMessage "Not found: $elf`nPoint this at the folder that contains the gta5 folder (the X:\ equivalent of the dev tree)."
}

$audio = "$base\gta5\build\dev_ng\ps4\audio\audio_rel.rpf"
if (-not (Test-Path $audio)) {
    Stop-WithMessage "Game tree is incomplete: missing $audio`nThat missing file is what causes the boot crash right after 'open ... audio_rel.rpf' (ENOENT) with 0xc0000005. Copy the full dev_ng tree, not just the ELF."
}

New-Item -ItemType Directory -Force -Path $ConfigDir | Out-Null
$mountsPath = Join-Path $ConfigDir 'mounts.txt'
if (Test-Path $mountsPath) {
    $backup = "$mountsPath.bak-" + (Get-Date -Format 'yyyyMMdd-HHmmss')
    Copy-Item $mountsPath $backup
    Write-Output "Backed up existing mounts.txt -> $backup"
}

$source = ($root -replace '\\', '/').TrimEnd('/') + '/'
$entry = "$source -> /host/x:"
Set-Content -Path $mountsPath -Value @(
    '# shadPS4 extra mounts, written by setup-mounts.cmd',
    $entry
) -Encoding ASCII

Write-Output "Wrote $mountsPath"
Write-Output "  $entry"
Write-Output ""
Write-Output "Launch:"
Write-Output "  shadPS4.exe --game `"$elf`""
Write-Output "or add $($elf | Split-Path) in the launcher's Game List."