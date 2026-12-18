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

# True when the environment's Python starts. An environment made by another Python of the same
# system (another Linux distribution or Python version sharing the folder) keeps its files but
# points at an interpreter that is not there: its link is broken, or the launcher exits non-zero.
function Test-VenvPython {
    if (-not (Test-Path $python)) { return $false }
    try {
        & $python -c 'import sys' 2>$null
        return $LASTEXITCODE -eq 0
    }
    catch {
        return $false
    }
}

if (-not (Test-VenvPython)) {
    if (Test-Path $venv) {
        Write-Host "Recreating ${venvName}: its Python does not run here (it was made by another Python) ..."
    } else {
        Write-Host "Creating $venvName ..."
    }
    # --clear empties a stale environment first; the sample app installs no package into it.
    python -m venv --clear $venv
    if ($LASTEXITCODE -ne 0) { throw "Could not create $venvName." }
    if (-not (Test-VenvPython)) { throw "$venvName was created, but its Python does not run." }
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
