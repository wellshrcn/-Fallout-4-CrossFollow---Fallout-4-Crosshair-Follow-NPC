$ErrorActionPreference = 'Stop'
$pythonScript = Join-Path $PSScriptRoot 'create-follow-travel-esp.py'
$esp = 'D:\f4\Mod Organizer 2\mods\CrossFollow-Dev\CrossFollow-Dev.esp'

if (-not (Test-Path $pythonScript)) {
    throw "Python builder not found: $pythonScript"
}

Write-Host '========================================'
Write-Host 'CrossFollow-Dev Travel ESP build (Python/bethkit)'
Write-Host '========================================'

python $pythonScript
if ($LASTEXITCODE -ne 0) {
    throw "Python ESP build failed with exit code $LASTEXITCODE"
}

if (-not (Test-Path $esp)) {
    throw "ESP was not created: $esp"
}

$size = (Get-Item $esp).Length
Write-Host ''
Write-Host "ESP: $esp ($size bytes)"
if ($size -lt 500) {
    throw "ESP too small for Travel Package setup ($size bytes)."
}

Write-Host 'Travel ESP build OK.'
