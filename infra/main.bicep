// The Azure resources of the demos, deployed with the Azure Developer CLI (azd).
// Always: a resource group and the container registry (demo 4).
// Once IMAGE_TAG names images that are in the registry: the Container Apps environment, the API
// as a container app and the worker as two jobs (demo 6).
// Once DEPLOY_AKS is true: an Azure Kubernetes Service cluster (demo 11).
targetScope = 'subscription'

@minLength(1)
@maxLength(64)
@description('Name of the azd environment; used to name the resource group and to derive unique resource names.')
param environmentName string

@minLength(1)
@description('Azure region for all resources.')
param location string

@description('Tag of the images to run in Azure Container Apps (azd: IMAGE_TAG). Empty: no container app is created, because an app cannot start before its image is in the registry.')
param imageTag string = ''

@allowed(['true', 'false'])
@description('Create the Azure Kubernetes Service cluster (azd: DEPLOY_AKS). Off by default: its nodes are billed while the cluster exists.')
param deployKubernetes string = 'false'

var tags = {
  'azd-env-name': environmentName
  purpose: 'containers-get-started demos'
}
// A short, stable suffix so that globally unique names (the registry) do not collide.
var resourceToken = toLower(uniqueString(subscription().id, environmentName, location))

resource resourceGroup 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: 'rg-${environmentName}'
  location: location
  tags: tags
}

module registry 'modules/registry.bicep' = {
  name: 'registry'
  scope: resourceGroup
  params: {
    name: 'cr${resourceToken}'
    location: location
    tags: tags
  }
}

module containerApps 'modules/container-apps.bicep' = if (!empty(imageTag)) {
  name: 'container-apps'
  scope: resourceGroup
  params: {
    resourceToken: resourceToken
    location: location
    tags: tags
    registryName: registry.outputs.name
    imageTag: imageTag
  }
}

module kubernetes 'modules/kubernetes.bicep' = if (deployKubernetes == 'true') {
  name: 'kubernetes'
  scope: resourceGroup
  params: {
    resourceToken: resourceToken
    location: location
    tags: tags
    registryName: registry.outputs.name
  }
}

output AZURE_RESOURCE_GROUP string = resourceGroup.name
output AZURE_CONTAINER_REGISTRY_NAME string = registry.outputs.name
output AZURE_CONTAINER_REGISTRY_ENDPOINT string = registry.outputs.loginServer
// Empty until the container apps exist.
output API_URL string = !empty(imageTag) ? containerApps!.outputs.apiUrl : ''
// Empty until the cluster exists.
output AZURE_AKS_CLUSTER_NAME string = deployKubernetes == 'true' ? kubernetes!.outputs.name : ''
