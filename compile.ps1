# Compile Papyrus scripts (.psc -> .pex) for the active mod
# Usage:
#   .\compile.ps1
#   .\compile.ps1 -File MyScript.psc
#   .\compile.ps1 -Compiler ck

param(
    [string]$File = '',
    [ValidateSet('caprica', 'ck', 'auto')]
    [string]$Compiler = 'auto',
    [switch]$Release,
    [switch]$Recurse
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. "$PSScriptRoot\config.ps1"

$sourceRoot = Join-Path $MOD_DIR 'Scripts\Source'
$outputDir  = Join-Path $MOD_DIR 'Scripts'

if (-not (Test-Path $sourceRoot)) {
    throw "Script source folder not found: $sourceRoot"
}

New-Item -ItemType Directory -Force -Path $outputDir | Out-Null

$importPaths = Get-ModImportPaths -ModDir $MOD_DIR

if ($Compiler -eq 'auto') {
    $Compiler = if (Test-Path $CK_COMPILER) { 'ck' } else { 'caprica' }
}

Write-Host "Mod:      $MOD_NAME"
Write-Host "Compiler: $Compiler"
Write-Host "Output:   $outputDir"
Write-Host ''

if ($Compiler -eq 'ck') {
    if (-not (Test-Path $CK_COMPILER)) {
        throw "Creation Kit compiler not found: $CK_COMPILER"
    }

    $compilerArgs = @(
        $sourceRoot,
        '-i=' + $importPaths,
        '-o=' + $outputDir,
        '-f=' + $CK_FLAGS,
        '-all'
    )
    if ($Release) { $compilerArgs += '-release' }

    & $CK_COMPILER @compilerArgs
}
else {
    if (-not (Test-Path $CAPRICA)) {
        throw "Caprica not found: $CAPRICA. Run .\setup-tools.ps1 first."
    }

    if ($File) {
        $target = Join-Path $sourceRoot $File
        if (-not (Test-Path $target)) { $target = $File }
        if (-not (Test-Path $target)) { throw "Script not found: $File" }
    }
    else {
        $target = Join-Path $sourceRoot 'User\MyMod\FollowQuest.psc'
    }

    $compilerArgs = @(
        $target,
        '--game', 'fallout4',
        '-i', $importPaths,
        '-o', $outputDir,
        '-f', $PAPYRUS_FLAGS,
        '--champollion-compat', 'yes',
        '--ignorecwd',
        '--strict', '0',
        '-p'
    )
    if ($Recurse) { $compilerArgs += '-R' }
    if ($Release) { $compilerArgs += @('-r', '--final', '-O') }

    & $CAPRICA @compilerArgs
}

if ($LASTEXITCODE -ne 0) {
    throw "Compile failed with exit code $LASTEXITCODE"
}

Write-Host ''
Write-Host 'Done. Enable the mod in MO2 and launch with F4SE.' -ForegroundColor Green
