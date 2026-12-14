// Azure Container Registry: where the images are stored and where every runtime pulls from.

@minLength(5)
@maxLength(50)
@description('Registry name: globally unique, letters and digits only.')
param name string

param location string
param tags object = {}

@allowed(['Basic', 'Standard', 'Premium'])
@description('Basic is enough for the demos. Private endpoints and geo-replication need Premium.')
param sku string = 'Basic'

resource registry 'Microsoft.ContainerRegistry/registries@2023-07-01' = {
  name: name
  location: location
  tags: tags
  sku: {
    name: sku
  }
  properties: {
    // No shared admin password: people sign in with Microsoft Entra ID (az acr login),
    // and runtimes pull with a managed identity.
    // Anonymous pull is off by default, so nobody pulls without signing in.
    adminUserEnabled: false
  }
}

output name string = registry.name
output loginServer string = registry.properties.loginServer
