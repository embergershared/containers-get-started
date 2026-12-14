// Azure Kubernetes Service: a small cluster that pulls its images from the registry with its
// own managed identity. Billable while it exists: it is deployed only when asked for.

@description('Short unique suffix for the resource names.')
param resourceToken string
param location string
param tags object = {}

@description('Name of the container registry that holds the images (same resource group).')
param registryName string

@description('Number of nodes (virtual machines). Two, so that pods visibly spread and move.')
@minValue(1)
@maxValue(5)
param nodeCount int = 2

@description('Size of each node. A small general-purpose size is enough for the sample app.')
param nodeVmSize string = 'Standard_D2s_v5'

// Built-in role "AcrPull": the right to pull images, nothing else.
var acrPullRoleId = '7f951dda-4ed3-4680-a7ca-43fe172d538d'

resource registry 'Microsoft.ContainerRegistry/registries@2023-07-01' existing = {
  name: registryName
}

resource cluster 'Microsoft.ContainerService/managedClusters@2024-09-01' = {
  name: 'aks-${resourceToken}'
  location: location
  tags: tags
  sku: {
    name: 'Base'
    tier: 'Free'
  }
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    dnsPrefix: 'aks-${resourceToken}'
    // Pods get addresses from their own range, separate from the virtual network's.
    networkProfile: {
      networkPlugin: 'azure'
      networkPluginMode: 'overlay'
    }
    agentPoolProfiles: [
      {
        name: 'system'
        mode: 'System'
        osType: 'Linux'
        count: nodeCount
        vmSize: nodeVmSize
      }
    ]
  }
}

// The nodes pull images as the cluster's "kubelet" identity: give it the right to pull.
resource pullRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(registry.id, cluster.id, acrPullRoleId)
  scope: registry
  properties: {
    principalId: cluster.properties.identityProfile.kubeletidentity.objectId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', acrPullRoleId)
  }
}

output name string = cluster.name
