<#
.SYNOPSIS
    Removes the Stratosphere modern-Windows fix installed by install-fix.ps1.

.DESCRIPTION
    Restores the original ddraw.dll from _backup_original_wrapper\ if that
    backup exists; otherwise removes the DDrawCompat ddraw.dll (only if it
    still has the expected v0.7.2 hash, unless -Force is given). Also removes
    DDrawCompat.ini. Save games and the backup folder are left in place.
#>
[CmdletBinding()]
param(
    [string]$GameDir,
    [switch]$Force
)
$ErrorActionPreference = "Stop"

$DDC_DLL_SHA256 = "94895CF6EDE8FD0F74EE1447FDC08B7044A9C65A1A25A49A4DF893A0370975A3"

function Find-GameDir([string]$Hint) {
    $candidates = @()
    if ($Hint) { $candidates += $Hint }
    $candidates += $PSScriptRoot
    $candidates += "C:\Games\Zomb's Lair\Stratosphere"
    $candidates += "$env:USERPROFILE\Games\Zomb's Lair\Stratosphere"
    $candidates += "$env:USERPROFILE\Games\Stratosphere"
    $candidates += "C:\Stratosphere"
    foreach ($c in $candidates) {
        if ($c -and (Test-Path (Join-Path $c "strat.exe"))) { return (Resolve-Path $c).Path }
    }
    throw "Game folder not found. Re-run with -GameDir `"C:\path\to\Stratosphere`"."
}

$GameDir = Find-GameDir $GameDir
Write-Host "Game folder: $GameDir"

$targetDll = Join-Path $GameDir "ddraw.dll"
$backupDll = Join-Path $GameDir "_backup_original_wrapper\ddraw.dll"

if (Test-Path $backupDll) {
    Copy-Item $backupDll $targetDll -Force
    Write-Host "Restored original ddraw.dll from _backup_original_wrapper\."
} elseif (Test-Path $targetDll) {
    $hash = (Get-FileHash $targetDll -Algorithm SHA256).Hash
    if ($hash -eq $DDC_DLL_SHA256 -or $Force) {
        Remove-Item $targetDll -Force
        Write-Host "Removed DDrawCompat ddraw.dll (no backup was present)."
    } else {
        throw "ddraw.dll exists but is not the expected DDrawCompat v0.7.2 build and no backup was found. Refusing to delete it; re-run with -Force if you really want it gone."
    }
} else {
    Write-Host "No ddraw.dll present; nothing to restore."
}

$ini = Join-Path $GameDir "DDrawCompat.ini"
if (Test-Path $ini) { Remove-Item $ini; Write-Host "Removed DDrawCompat.ini." }

foreach ($f in @("strat-watchdog.ps1", "play-fixed.bat")) {
    $p = Join-Path $GameDir $f
    if (Test-Path $p) { Remove-Item $p; Write-Host "Removed $f." }
}

Write-Host "Uninstall complete. Save games were not touched."
