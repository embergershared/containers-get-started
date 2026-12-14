<#
.SYNOPSIS
    Builds the API and worker images and tags each with a version and the short commit hash.
.DESCRIPTION
    One build per app, two tags on the same image:
      readings-api:0.1.0     the version people talk about
      readings-api:e0664a6   the exact commit it was built from (7 characters)
    The full commit hash goes into the image label org.opencontainers.image.revision.
    With -Registry the names are prefixed (localhost:5001/readings-api:0.1.0); with -Push
    they are pushed there.
    With -CloudRegistry the build runs inside that Azure container registry (az acr build):
    no container engine is needed on the workstation, and the images land in the registry.
.EXAMPLE
    ./scripts/build-images.ps1 -Version 0.1.0
.EXAMPLE
    ./scripts/build-images.ps1 -Version 0.1.0 -Registry localhost:5001 -Push
.EXAMPLE
    ./scripts/build-images.ps1 -Version 0.1.0 -CloudRegistry <registry-name>
#>
param(
    [Parameter(Mandatory)] [string] $Version,
    [string] $Registry = '',
    [switch] $Push,
    # Name of an Azure container registry (not its address): build there instead of locally.
    [string] $CloudRegistry = '',
    # The container command: docker or podman.
    [string] $Engine = 'docker'
)
$ErrorActionPreference = 'Stop'

$apps = @('api', 'worker')
$imagePrefix = 'readings-'
$shortHashLength = 7

if ($CloudRegistry -and ($Registry -or $Push)) { throw '-CloudRegistry builds and stores in Azure: leave out -Registry and -Push.' }
if ($Push -and -not $Registry) { throw '-Push needs -Registry.' }

$root = Split-Path -Parent $PSScriptRoot
Push-Location $root
try {
    $commit = git rev-parse HEAD
    if ($LASTEXITCODE -ne 0) { throw 'Could not read the commit hash: is this a Git checkout?' }
    $shortHash = $commit.Substring(0, $shortHashLength)
    if (git status --porcelain) {
        Write-Warning "The working tree has uncommitted changes: the images will not match commit $shortHash exactly."
    }

    foreach ($app in $apps) {
        if ($CloudRegistry) {
            $name = "$imagePrefix$app"
            Write-Host "Building ${name}:$Version and ${name}:$shortHash in the registry $CloudRegistry ..."
            az acr build --registry $CloudRegistry `
                --image "${name}:$Version" --image "${name}:$shortHash" `
                --build-arg "APP_VERSION=$Version" --build-arg "GIT_COMMIT=$commit" `
                "src/$app"
            if ($LASTEXITCODE -ne 0) { throw "Build in the registry failed for $app." }
            continue
        }
        $name = if ($Registry) { "$Registry/$imagePrefix$app" } else { "$imagePrefix$app" }
        $tags = @("${name}:$Version", "${name}:$shortHash")

        Write-Host "Building $($tags -join ' and ') ..."
        & $Engine build --quiet `
            --tag $tags[0] --tag $tags[1] `
            --build-arg "APP_VERSION=$Version" --build-arg "GIT_COMMIT=$commit" `
            "src/$app"
        if ($LASTEXITCODE -ne 0) { throw "Build failed for $app." }

        if ($Push) {
            foreach ($tag in $tags) {
                & $Engine push --quiet $tag
                if ($LASTEXITCODE -ne 0) { throw "Push failed for $tag." }
            }
        }
    }
    Write-Host "Done: version $Version, commit $shortHash."
}
finally {
    Pop-Location
}
