// The identity the GitHub Actions workflow deploys with (demo 10). GitHub proves which
// repository and environment a job runs for, and Azure trusts that proof: there is no
// password to store, leak or renew.
//
// Follows the module contract of embergershared/azd-private-starter-template:
//   params  : name, location, tags
//   outputs : id, name

@description('Resource name. Build it with azName(abbreviations.managedIdentity, ...) from infra/core/naming.bicep.')
@minLength(3)
@maxLength(128)
param name string

@description('Azure region.')
param location string = resourceGroup().location

@description('Common tags from infra/core/tags.bicep.')
param tags object = {}

@description('How GitHub names the repository in its tokens, for example repo:contoso@1111/shop@2222. Read it from GitHub, never compose it: gh api repos/<owner>/<repo>/actions/oidc/customization/sub --jq .sub_claim_prefix')
@minLength(1)
param githubSubjectPrefix string

@description('GitHub environments whose jobs may sign in. A job outside of them is refused.')
param githubEnvironments array = [
  'staging'
  'production'
]

@description('Name of the registry the workflow pushes to.')
param registryName string

@description('Name of the identity the apps pull with; updating an app that uses it needs the right to assign it.')
param pullIdentityName string

// Built-in roles: https://learn.microsoft.com/azure/role-based-access-control/built-in-roles
var readerRoleId = 'acdd72a7-3385-48ef-bd42-f606fba81ae7'
var acrPushRoleId = '8311e382-0749-4cb8-b61a-304f252e45ec'
var containerAppsContributorRoleId = '358470bc-b998-42bd-ab17-a7e34c199c0f'
var containerAppsJobsContributorRoleId = '4e3d2b60-56ae-4dc6-a233-09c8e5a82e68'
var managedIdentityOperatorRoleId = 'f1a07417-d97a-45cb-824c-7a7467783830'

// On the resource group of the demos only, never on the subscription.
var resourceGroupRoleIds = [
  readerRoleId
  containerAppsContributorRoleId
  containerAppsJobsContributorRoleId
]

resource identity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: name
  location: location
  tags: tags
}

// One at a time: Azure refuses two changes to the credentials of one identity at once.
@batchSize(1)
resource credentials 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2023-01-31' = [
  for environment in githubEnvironments: {
    parent: identity
    name: 'github-${environment}'
    properties: {
      issuer: 'https://token.actions.githubusercontent.com'
      subject: '${githubSubjectPrefix}:environment:${environment}'
      audiences: [
        'api://AzureADTokenExchange'
      ]
    }
  }
]

resource groupRoles 'Microsoft.Authorization/roleAssignments@2022-04-01' = [
  for roleId in resourceGroupRoleIds: {
    name: guid(resourceGroup().id, identity.id, roleId)
    properties: {
      principalId: identity.properties.principalId
      principalType: 'ServicePrincipal'
      roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roleId)
    }
  }
]

resource registry 'Microsoft.ContainerRegistry/registries@2023-07-01' existing = {
  name: registryName
}

resource pushRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: registry
  name: guid(registry.id, identity.id, acrPushRoleId)
  properties: {
    principalId: identity.properties.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', acrPushRoleId)
  }
}

resource pullIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' existing = {
  name: pullIdentityName
}

resource assignPullIdentityRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: pullIdentity
  name: guid(pullIdentity.id, identity.id, managedIdentityOperatorRoleId)
  properties: {
    principalId: identity.properties.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', managedIdentityOperatorRoleId)
  }
}

@description('Resource ID.')
output id string = identity.id

@description('Resource name.')
output name string = identity.name

@description('Client ID: the AZURE_CLIENT_ID secret of the GitHub repository.')
output clientId string = identity.properties.clientId
