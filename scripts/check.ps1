<#
.SYNOPSIS
    Runs the project checks: creates .venv if needed, compiles the sources, runs the unit tests.
.DESCRIPTION
    The sample app uses the Python standard library only, so no package is installed.
    Run from anywhere: ./scripts/check.ps1
#>
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$venv = Join-Path $root '.venv'
$python = if ($IsWindows -or $env:OS -eq 'Windows_NT') {
    Join-Path $venv 'Scripts/python.exe'
} else {
    Join-Path $venv 'bin/python'
}

if (-not (Test-Path $python)) {
    Write-Host 'Creating .venv ...'
    python -m venv $venv
    if ($LASTEXITCODE -ne 0) { throw 'Could not create .venv.' }
}

Push-Location $root
try {
    $env:PYTHONPATH = Join-Path $root 'src'

    Write-Host 'Compiling sources ...'
    & $python -m compileall -q src tests
    if ($LASTEXITCODE -ne 0) { throw 'Compilation failed.' }

    Write-Host 'Running unit tests ...'
    & $python -m unittest discover -s tests -v
    if ($LASTEXITCODE -ne 0) { throw 'Unit tests failed.' }

    Write-Host 'All checks passed.'
}
finally {
    Pop-Location
}
