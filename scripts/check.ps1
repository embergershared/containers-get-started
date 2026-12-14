<#
.SYNOPSIS
    Runs the project checks: creates the Python environment if needed, compiles the sources, runs the unit tests.
.DESCRIPTION
    The sample app uses the Python standard library only, so no package is installed.
    Run from anywhere: ./scripts/check.ps1
#>
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$onWindows = $IsWindows -or $env:OS -eq 'Windows_NT'
# One environment per operating system: the same folder can be open on Windows and in a
# Linux dev container at once, and an environment made by one does not run on the other.
$venvName = if ($onWindows) { '.venv' } else { ".venv-$((uname -s).ToLower())" }
$venv = Join-Path $root $venvName
$python = if ($onWindows) {
    Join-Path $venv 'Scripts/python.exe'
} else {
    Join-Path $venv 'bin/python'
}

if (-not (Test-Path $python)) {
    Write-Host "Creating $venvName ..."
    python -m venv $venv
    if ($LASTEXITCODE -ne 0) { throw "Could not create $venvName." }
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
