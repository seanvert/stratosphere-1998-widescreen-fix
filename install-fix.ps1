<#
.SYNOPSIS
    Installs the Stratosphere (1998) modern-Windows fix: DDrawCompat v0.7.2
    in exclusive fullscreen at 1920x1080, stretched to fill the display.

.DESCRIPTION
    - Downloads DDrawCompat v0.7.2 from the official GitHub release and
      verifies its SHA256 before touching anything.
    - Backs up any existing ddraw.dll (e.g. the wrapper bundled with the
      Zomb's Lair release) into _backup_original_wrapper\ inside the game
      folder, so uninstall-fix.ps1 can restore it.
    - Copies the new ddraw.dll and writes DDrawCompat.ini.
    - Does NOT modify any game executable or data file.

    You must own a legitimate copy of Stratosphere. This script contains
    no game files and no DDrawCompat binary; it fetches the wrapper from
    upstream at install time (DDrawCompat is GPLv3, see the upstream repo).

.PARAMETER GameDir
    Folder containing strat.exe. Auto-detected if omitted.

.PARAMETER Resolution
    Display resolution to force: 'desktop' (default - the game runs at your
    desktop resolution, so Alt+Tab never switches display mode and is nearly
    instant) or an explicit size like 1920x1080 (crisper exact resolution,
    but Alt+Tab then pays a display-mode switch).

.PARAMETER ZipPath
    Use a local DDrawCompat-v0.7.2.zip instead of downloading (offline use).

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\install-fix.ps1
    powershell -ExecutionPolicy Bypass -File .\install-fix.ps1 -GameDir "D:\Games\Stratosphere" -Resolution 1920x1200
#>
[CmdletBinding()]
param(
    [string]$GameDir,
    [string]$Resolution = "desktop",
    [string]$ZipPath
)
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$DDC_VERSION   = "v0.7.2"
$DDC_ZIP_NAME  = "DDrawCompat-v0.7.2.zip"
$DDC_URL       = "https://github.com/narzoul/DDrawCompat/releases/download/v0.7.2/DDrawCompat-v0.7.2.zip"
$DDC_ZIP_SHA256 = "A932A4DCB2100552B6918FD4A3CC7DE138BB97448BBCA2A7051954993A397B39"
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
    $typed = Read-Host "Could not auto-detect the game folder. Paste the path to the folder containing strat.exe"
    if ($typed -and (Test-Path (Join-Path $typed.Trim('"') "strat.exe"))) {
        return (Resolve-Path $typed.Trim('"')).Path
    }
    throw "Game folder not found. Re-run with -GameDir `"C:\path\to\Stratosphere`"."
}

if ($Resolution -ne "desktop" -and $Resolution -notmatch '^\d{2,5}x\d{2,5}$') {
    throw "Invalid -Resolution '$Resolution'. Use 'desktop' or WIDTHxHEIGHT, e.g. 1920x1080."
}

$GameDir = Find-GameDir $GameDir
Write-Host "Game folder : $GameDir"
Write-Host "Resolution  : $Resolution"

# --- obtain and verify the wrapper zip -------------------------------------
$work = Join-Path $env:TEMP "StratosphereModernFix"
New-Item -ItemType Directory -Force -Path $work | Out-Null
$zip = Join-Path $work $DDC_ZIP_NAME

if ($ZipPath) {
    if (-not (Test-Path $ZipPath)) { throw "ZipPath not found: $ZipPath" }
    $zip = (Resolve-Path $ZipPath).Path
} elseif (-not (Test-Path $zip)) {
    Write-Host "Downloading DDrawCompat $DDC_VERSION from upstream..."
    Invoke-WebRequest -Uri $DDC_URL -OutFile $zip -UseBasicParsing
}

$zipHash = (Get-FileHash $zip -Algorithm SHA256).Hash
if ($zipHash -ne $DDC_ZIP_SHA256) {
    throw "Downloaded zip failed SHA256 verification.`n  expected: $DDC_ZIP_SHA256`n  actual:   $zipHash`nAborting; nothing was changed."
}
Write-Host "Zip SHA256 verified."

$extract = Join-Path $work "extracted"
if (Test-Path $extract) { Remove-Item $extract -Recurse -Force }
Expand-Archive -Path $zip -DestinationPath $extract -Force
$newDll = Get-ChildItem $extract -Recurse -Filter "ddraw.dll" | Select-Object -First 1
if (-not $newDll) { throw "ddraw.dll not found inside the DDrawCompat zip." }
if ((Get-FileHash $newDll.FullName -Algorithm SHA256).Hash -ne $DDC_DLL_SHA256) {
    throw "Extracted ddraw.dll hash mismatch; aborting."
}

# --- back up whatever ddraw.dll is currently in the game folder ------------
$targetDll = Join-Path $GameDir "ddraw.dll"
$backupDir = Join-Path $GameDir "_backup_original_wrapper"
$backupDll = Join-Path $backupDir "ddraw.dll"
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null

if (Test-Path $targetDll) {
    $curHash = (Get-FileHash $targetDll -Algorithm SHA256).Hash
    if ($curHash -eq $DDC_DLL_SHA256) {
        Write-Host "ddraw.dll is already DDrawCompat $DDC_VERSION; skipping backup."
    } elseif (-not (Test-Path $backupDll)) {
        Copy-Item $targetDll $backupDll
        Write-Host "Backed up existing ddraw.dll -> _backup_original_wrapper\ddraw.dll"
    }
}

# --- install -----------------------------------------------------------------
Copy-Item $newDll.FullName $targetDll -Force

$ini = @"
LogLevel = info
FullscreenMode = exclusive
DisplayResolution = $Resolution
DisplayAspectRatio = display
DisplayFilter = bilinear(25)
AltTabFix = keepvidmem(0)
VertexFixup = cpu
"@
Set-Content -Path (Join-Path $GameDir "DDrawCompat.ini") -Value $ini -Encoding ASCII

$log = Join-Path $GameDir "DDrawCompat-strat.log"
if (Test-Path $log) { Remove-Item $log }

# cursor-clip watchdog + launcher (fixes the mouse staying trapped after Alt+Tab)
foreach ($f in @("strat-watchdog.ps1", "play-fixed.bat")) {
    $src = Join-Path $PSScriptRoot $f
    if (Test-Path $src) { Copy-Item $src (Join-Path $GameDir $f) -Force }
}

Write-Host ""
Write-Host "Done. Changes in $GameDir :"
Write-Host "  ddraw.dll        -> DDrawCompat $DDC_VERSION (official release, hash-verified)"
Write-Host "  DDrawCompat.ini  -> exclusive fullscreen, $Resolution, stretched to fill"
Write-Host "  (previous wrapper backed up in _backup_original_wrapper\ if one existed)"
Write-Host ""
Write-Host "Launch the game via 'play-fixed.bat' in that folder (adds the cursor watchdog),"
Write-Host "or via 'Start Stratosphere.exe' directly without it."
Write-Host "Notes: the screen blanks briefly while the display mode switches (normal),"
Write-Host "and this engine only plays video while the game window has focus."
