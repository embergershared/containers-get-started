// The Azure resources of the demos, deployed with the Azure Developer CLI (azd).
// Names, tags and the shared modules come from embergershared/azd-private-starter-template
// (infra/core and its container-registry, container-apps-environment, managed-identity and
// monitoring modules), in its public "core" shape: no virtual network or private endpoints.
//
// Always: a resource group, monitoring, the identity the runtimes pull with, and the
// container registry (demo 3).
// Once IMAGE_TAG names images that are in the registry: the Container Apps environment, the
// API as a container app and the worker as two jobs (demo 7).
// Once DEPLOY_AKS is true: an Azure Kubernetes Service cluster (demo 11).
// Once WINDOWS_IMAGE_TAG names a Windows image that is in the registry: the API as a Windows
// container on App Service (demo 10).
// Once GITHUB_SUBJECT_PREFIX names a GitHub repository: the identity its workflow deploys with
// (demo 9).
targetScope = 'subscription'

import {
  abbreviations
  tenantCodeFor
  locationCodeFor
  azName
  globalName
  managedResourceGroupName
} from './core/naming.bicep'
import { commonTags } from './core/tags.bicep'

@description('Short azd environment name used in resource names and tags. Keep it to 6 characters or fewer: container app and job names are limited to 32.')
@minLength(2)
@maxLength(32)
param environmentName string

@description('Azure region for the resource group and all resources.')
param location string = 'eastus2'

@description('Stable s<N> code derived from the Azure subscription display name (or ID) by scripts/set-deployment-tags.ps1.')
@minLength(2)
@maxLength(5)
param subscriptionCode string

@description('Repository identifier applied to the common tags. Seeded from the git remote by the azd preprovision hook.')
@minLength(1)
@maxLength(256)
param repository string

@description('Creation timestamp seeded once by the azd preprovision hook.')
@minLength(25)
@maxLength(25)
param createdOn string

@description('Last-update timestamp refreshed by the azd preprovision hook.')
@minLength(25)
@maxLength(25)
param lastUpdatedOn string

@description('Tag of the images to run in Azure Container Apps (azd: IMAGE_TAG). Empty: no container app is created, because an app cannot start before its image is in the registry.')
param imageTag string = ''

@allowed(['true', 'false'])
@description('Create the Azure Kubernetes Service cluster (azd: DEPLOY_AKS). Off by default: its nodes are billed while the cluster exists.')
param deployKubernetes string = 'false'

@description('Tag of the Windows image of the API to run on App Service (azd: WINDOWS_IMAGE_TAG). Empty: no plan is created; a plan is billed while it exists.')
param windowsImageTag string = ''

@description('Region of that App Service plan (azd: WINDOWS_LOCATION). Empty: the same as the rest. Many subscriptions have no quota for this plan size in some regions.')
param windowsLocation string = ''

@description('How GitHub names the repository in its tokens (azd: GITHUB_SUBJECT_PREFIX). Empty: no GitHub workflow can sign in.')
param githubSubjectPrefix string = ''

// The demos use the template's public profile only.
var deploymentProfile = 'core'
var deployContainerApps = !empty(imageTag)
var deployCluster = deployKubernetes == 'true'
var deployWindows = !empty(windowsImageTag)
var deployPipelineIdentity = !empty(githubSubjectPrefix)
var windowsRegion = empty(windowsLocation) ? location : windowsLocation

// Resolved from infra/core/tenant-codes.json (local file); an unlisted tenant fails here.
var tenantCode = tenantCodeFor(tenant().tenantId)
var locationCode = locationCodeFor(location)
var shortUniqueSuffix = take(uniqueString(subscription().id, environmentName, location), 3)

var resourceGroupName = azName(abbreviations.resourceGroup, tenantCode, locationCode, subscriptionCode, environmentName, '')
var logAnalyticsName = azName(abbreviations.logAnalytics, tenantCode, locationCode, subscriptionCode, environmentName, '')
var appInsightsName = azName(abbreviations.applicationInsights, tenantCode, locationCode, subscriptionCode, environmentName, '')
var pullIdentityName = azName(abbreviations.managedIdentity, tenantCode, locationCode, subscriptionCode, environmentName, 'pull')
var pipelineIdentityName = azName(abbreviations.managedIdentity, tenantCode, locationCode, subscriptionCode, environmentName, 'pipeline')
var registryName = globalName(abbreviations.containerRegistry, locationCode, subscriptionCode, environmentName, shortUniqueSuffix, '', 50)
var environmentResourceName = azName(abbreviations.containerAppsEnvironment, tenantCode, locationCode, subscriptionCode, environmentName, '')
var apiAppName = azName(abbreviations.containerApp, tenantCode, locationCode, subscriptionCode, environmentName, 'api')
var manualJobName = azName(abbreviations.containerAppsJob, tenantCode, locationCode, subscriptionCode, environmentName, 'manual')
var scheduledJobName = azName(abbreviations.containerAppsJob, tenantCode, locationCode, subscriptionCode, environmentName, 'sched')
var windowsPlanName = azName(abbreviations.appServicePlan, tenantCode, locationCodeFor(windowsRegion), subscriptionCode, environmentName, 'win')
// Part of a public address: the suffix makes it unique in Azure.
var windowsAppName = azName(abbreviations.webApp, tenantCode, locationCodeFor(windowsRegion), subscriptionCode, environmentName, 'win-${shortUniqueSuffix}')
var clusterName = azName(abbreviations.kubernetesCluster, tenantCode, locationCode, subscriptionCode, environmentName, '')

var tags = commonTags(repository, tenantCode, environmentName, deploymentProfile, createdOn, lastUpdatedOn, '', '')

resource resourceGroup 'Microsoft.Resources/resourceGroups@2024-11-01' = {
  name: resourceGroupName
  location: location
  tags: tags
}

module monitoring './modules/monitoring/main.bicep' = {
  name: 'monitoring'
  scope: resourceGroup
  params: {
    name: logAnalyticsName
    applicationInsightsName: appInsightsName
    location: location
    tags: tags
  }
}

// One identity for the container app and the jobs: it only gets the right to pull images.
module pullIdentity './modules/managed-identity/main.bicep' = {
  name: 'managed-identity'
  scope: resourceGroup
  params: {
    name: pullIdentityName
    location: location
    tags: tags
  }
}

module kubernetes './modules/kubernetes/main.bicep' = if (deployCluster) {
  name: 'kubernetes'
  scope: resourceGroup
  params: {
    name: clusterName
    location: location
    tags: tags
    nodeResourceGroupName: managedResourceGroupName(resourceGroupName)
  }
}

// The registry grants AcrPull to every runtime that pulls from it.
module containerRegistry './modules/container-registry/main.bicep' = {
  name: 'container-registry'
  scope: resourceGroup
  params: {
    name: registryName
    location: location
    tags: tags
    pullPrincipalIds: concat(
      [pullIdentity.outputs.principalId],
      deployCluster ? [kubernetes!.outputs.kubeletPrincipalId] : []
    )
  }
}

module containerAppsEnvironment './modules/container-apps-environment/main.bicep' = if (deployContainerApps) {
  name: 'container-apps-environment'
  scope: resourceGroup
  params: {
    name: environmentResourceName
    location: location
    tags: tags
    logAnalyticsWorkspaceId: monitoring.outputs.logAnalyticsWorkspaceId
  }
}

module containerApps './modules/container-apps/main.bicep' = if (deployContainerApps) {
  name: 'container-apps'
  scope: resourceGroup
  params: {
    name: apiAppName
    manualJobName: manualJobName
    scheduledJobName: scheduledJobName
    location: location
    tags: tags
    environmentId: containerAppsEnvironment!.outputs.id
    pullIdentityId: pullIdentity.outputs.id
    registryLoginServer: containerRegistry.outputs.loginServer
    imageTag: imageTag
  }
}

module windowsContainer './modules/windows-container/main.bicep' = if (deployWindows) {
  name: 'windows-container'
  scope: resourceGroup
  params: {
    name: windowsAppName
    planName: windowsPlanName
    location: windowsRegion
    tags: tags
    pullIdentityId: pullIdentity.outputs.id
    pullIdentityClientId: pullIdentity.outputs.clientId
    image: '${containerRegistry.outputs.loginServer}/readings-api:${windowsImageTag}'
  }
}

module pipelineIdentity './modules/pipeline-identity/main.bicep' = if (deployPipelineIdentity) {
  name: 'pipeline-identity'
  scope: resourceGroup
  params: {
    name: pipelineIdentityName
    location: location
    tags: tags
    githubSubjectPrefix: githubSubjectPrefix
    registryName: containerRegistry.outputs.name
    pullIdentityName: pullIdentity.outputs.name
  }
}

output AZURE_RESOURCE_GROUP string = resourceGroup.name
output AZURE_CONTAINER_REGISTRY_NAME string = containerRegistry.outputs.name
output AZURE_CONTAINER_REGISTRY_ENDPOINT string = containerRegistry.outputs.loginServer
output AZURE_LOG_ANALYTICS_WORKSPACE_ID string = monitoring.outputs.logAnalyticsWorkspaceId
// Empty until the container apps exist.
output API_URL string = deployContainerApps ? containerApps!.outputs.apiUrl : ''
output CONTAINER_APP_NAME string = deployContainerApps ? containerApps!.outputs.name : ''
output CONTAINER_APPS_JOB_MANUAL_NAME string = deployContainerApps ? containerApps!.outputs.manualJobName : ''
output CONTAINER_APPS_JOB_SCHEDULED_NAME string = deployContainerApps ? containerApps!.outputs.scheduledJobName : ''
// Empty until the cluster exists.
output AZURE_AKS_CLUSTER_NAME string = deployCluster ? kubernetes!.outputs.name : ''
// Empty until the Windows container exists.
output WINDOWS_APP_NAME string = deployWindows ? windowsContainer!.outputs.name : ''
output WINDOWS_PLAN_NAME string = deployWindows ? windowsContainer!.outputs.planName : ''
output WINDOWS_API_URL string = deployWindows ? windowsContainer!.outputs.apiUrl : ''
// Empty until the GitHub workflow may deploy.
output PIPELINE_CLIENT_ID string = deployPipelineIdentity ? pipelineIdentity!.outputs.clientId : ''
