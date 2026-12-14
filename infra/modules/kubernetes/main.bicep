// Azure Kubernetes Service: a small cluster. Its nodes pull images with the cluster's
// "kubelet" identity, which the container registry module grants AcrPull.
// Billable while it exists: it is deployed only when asked for.
//
// Follows the module contract of embergershared/azd-private-starter-template:
//   params  : name, location, tags
//   outputs : id, name

@description('Resource name. Build it with azName(abbreviations.kubernetesCluster, ...) from infra/core/naming.bicep.')
@minLength(1)
@maxLength(63)
param name string

@description('Azure region.')
param location string = resourceGroup().location

@description('Common tags from infra/core/tags.bicep.')
param tags object = {}

@description('Resource group Azure creates for the nodes; use managedResourceGroupName(resourceGroupName). Changing it recreates the cluster.')
@maxLength(80)
param nodeResourceGroupName string

@description('Number of nodes (virtual machines). Two, so that pods visibly spread and move.')
@minValue(1)
@maxValue(5)
param nodeCount int = 2

@description('Size of each node. A small general-purpose size is enough for the sample app.')
param nodeVmSize string = 'Standard_D2s_v6'

resource cluster 'Microsoft.ContainerService/managedClusters@2024-09-01' = {
  name: name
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
    dnsPrefix: name
    nodeResourceGroup: nodeResourceGroupName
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

@description('Resource ID.')
output id string = cluster.id

@description('Resource name.')
output name string = cluster.name

@description('Object ID of the identity the nodes pull images with, for the AcrPull role.')
output kubeletPrincipalId string = cluster.properties.identityProfile.kubeletidentity.objectId
