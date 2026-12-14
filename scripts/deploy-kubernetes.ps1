<#
.SYNOPSIS
    Deploys the sample app to the Kubernetes cluster kubectl currently points at.
.DESCRIPTION
    Fills the registry address and the image version into the manifests of infra/kubernetes
    and applies them: the API first (a Deployment and a Service), then, once the API is ready,
    the worker (a Job and a CronJob). With -ApiOnly the worker is left out.
.EXAMPLE
    ./scripts/deploy-kubernetes.ps1 -Registry <registry-address> -Version 0.1.0
#>
param(
    # Address of the registry that holds the images, for example myregistry.azurecr.io.
    [Parameter(Mandatory)] [string] $Registry,
    [Parameter(Mandatory)] [string] $Version,
    [string] $Namespace = 'readings',
    [switch] $ApiOnly
)
$ErrorActionPreference = 'Stop'

$manifestFolder = Join-Path (Split-Path -Parent $PSScriptRoot) 'infra/kubernetes'
$apiDeployment = 'deployment/readings-api'
$rolloutTimeout = '120s'

function Invoke-Apply([string] $file) {
    $manifest = (Get-Content -Raw (Join-Path $manifestFolder $file)).
        Replace('__REGISTRY__', $Registry).Replace('__VERSION__', $Version)
    $manifest | kubectl apply --namespace $Namespace --filename -
    if ($LASTEXITCODE -ne 0) { throw "kubectl apply failed for $file." }
}

# Create the namespace if it is not there yet.
kubectl create namespace $Namespace --dry-run=client --output yaml | kubectl apply --filename -
if ($LASTEXITCODE -ne 0) { throw "Could not create the namespace $Namespace." }

Invoke-Apply 'api.yaml'
kubectl rollout status $apiDeployment --namespace $Namespace --timeout $rolloutTimeout
if ($LASTEXITCODE -ne 0) { throw 'The API did not become ready.' }

if (-not $ApiOnly) {
    # A finished Job cannot be changed: remove the previous run before applying again.
    kubectl delete job readings-worker --namespace $Namespace --ignore-not-found
    Invoke-Apply 'worker.yaml'
}
Write-Host "Done: version $Version in namespace $Namespace."
