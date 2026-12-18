// The API as a Windows container on Azure App Service (demo 10). Container Apps runs Linux
// containers only. The image is pulled with the shared managed identity: no password.
// Billable while the plan exists, used or not: it is deployed only when asked for.
//
// Follows the module contract of embergershared/azd-private-starter-template:
//   params  : name, location, tags
//   outputs : id, name

@description('Name of the web app, part of its public address, so unique in Azure. Build it with azName(abbreviations.webApp, ...).')
@minLength(2)
@maxLength(60)
param name string

@description('Name of the App Service plan. Build it with azName(abbreviations.appServicePlan, ...).')
@minLength(1)
@maxLength(60)
param planName string

@description('Azure region.')
param location string = resourceGroup().location

@description('Common tags from infra/core/tags.bicep.')
param tags object = {}

@description('Size of the plan. P1v3 is the smallest Premium v3 size that runs Windows containers.')
param planSku string = 'P1v3'

@description('Resource ID of the user-assigned identity that has AcrPull on the registry.')
param pullIdentityId string

@description('Client ID of the same identity.')
param pullIdentityClientId string

@description('Full name of the Windows image: <registry address>/<repository>:<tag>.')
param image string

@description('Port the API listens on inside its container.')
param apiPort int = 8080

resource plan 'Microsoft.Web/serverfarms@2023-12-01' = {
  name: planName
  location: location
  tags: tags
  kind: 'windows'
  sku: {
    name: planSku
    capacity: 1
  }
  properties: {
    // Windows containers run isolated by Hyper-V.
    hyperV: true
  }
}

resource app 'Microsoft.Web/sites@2023-12-01' = {
  name: name
  location: location
  tags: tags
  kind: 'app,container,windows'
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${pullIdentityId}': {}
    }
  }
  properties: {
    serverFarmId: plan.id
    hyperV: true
    httpsOnly: true
    siteConfig: {
      windowsFxVersion: 'DOCKER|${image}'
      acrUseManagedIdentityCreds: true
      acrUserManagedIdentityID: pullIdentityClientId
      alwaysOn: true
      ftpsState: 'Disabled'
      minTlsVersion: '1.2'
      healthCheckPath: '/healthz'
      appSettings: [
        {
          name: 'PORT'
          value: string(apiPort)
        }
        {
          // Where App Service sends the requests inside the container.
          name: 'WEBSITES_PORT'
          value: string(apiPort)
        }
        {
          name: 'SITE_NAME'
          value: 'app-service-windows'
        }
      ]
    }
  }
}

@description('Resource ID of the web app.')
output id string = app.id

@description('Name of the web app.')
output name string = app.name
output planName string = plan.name
output apiUrl string = 'https://${app.properties.defaultHostName}'
