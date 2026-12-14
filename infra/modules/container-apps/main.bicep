// Azure Container Apps: the API as a container app (a service) and the worker as two jobs
// (started by hand, and on a schedule). All three pull their image from the registry with one
// managed identity: no password anywhere.
//
// Follows the module contract of embergershared/azd-private-starter-template:
//   params  : name, location, tags
//   outputs : id, name
// The environment, the identity and the registry are that template's own modules.

@description('Name of the container app (the API). Build it with azName(abbreviations.containerApp, ...).')
@minLength(2)
@maxLength(32)
param name string

@description('Name of the job started by hand. Build it with azName(abbreviations.containerAppsJob, ...).')
@maxLength(31)
param manualJobName string

@description('Name of the job started on a schedule.')
@maxLength(31)
param scheduledJobName string

@description('Azure region.')
param location string = resourceGroup().location

@description('Common tags from infra/core/tags.bicep.')
param tags object = {}

@description('Resource ID of the Container Apps environment the app and the jobs run in.')
param environmentId string

@description('Resource ID of the user-assigned identity that has AcrPull on the registry.')
param pullIdentityId string

@description('Address of the registry that holds the images, for example acruse2s3dev123.azurecr.io.')
param registryLoginServer string

@description('Tag of the images to run, for example 0.1.0. Both images must already be in the registry.')
param imageTag string

@description('Port the API listens on inside its container.')
param apiPort int = 8080

@description('The API runs between these numbers of replicas; more are added when requests pile up.')
param apiMinReplicas int = 1
param apiMaxReplicas int = 3

@description('Concurrent requests per replica above which a replica is added.')
param apiConcurrentRequests int = 20

@description('When the scheduled job runs (cron, UTC). The default is every five minutes.')
param workerSchedule string = '*/5 * * * *'

@description('Seconds after which a job run is stopped and counted as failed.')
param workerTimeoutSeconds int = 120

@description('How many times a failed job run is tried again.')
param workerRetryLimit int = 1

// The smallest size Container Apps offers: enough for the sample app.
var containerResources = {
  cpu: json('0.25')
  memory: '0.5Gi'
}
var apiImage = '${registryLoginServer}/readings-api:${imageTag}'
var workerImage = '${registryLoginServer}/readings-worker:${imageTag}'
var pullIdentities = {
  type: 'UserAssigned'
  userAssignedIdentities: {
    '${pullIdentityId}': {}
  }
}
var registries = [
  {
    server: registryLoginServer
    identity: pullIdentityId
  }
]

// The service: always running, reached over HTTPS, restarted and scaled by the platform.
resource api 'Microsoft.App/containerApps@2024-03-01' = {
  name: name
  location: location
  tags: tags
  identity: pullIdentities
  properties: {
    environmentId: environmentId
    configuration: {
      ingress: {
        external: true
        targetPort: apiPort
        allowInsecure: false
      }
      registries: registries
    }
    template: {
      containers: [
        {
          name: 'api'
          image: apiImage
          resources: containerResources
          env: [
            {
              name: 'PORT'
              value: string(apiPort)
            }
            {
              name: 'SITE_NAME'
              value: 'container-apps'
            }
          ]
          probes: [
            {
              type: 'Liveness'
              httpGet: {
                path: '/healthz'
                port: apiPort
              }
            }
            {
              type: 'Readiness'
              httpGet: {
                path: '/readyz'
                port: apiPort
              }
            }
          ]
        }
      ]
      scale: {
        minReplicas: apiMinReplicas
        maxReplicas: apiMaxReplicas
        rules: [
          {
            name: 'http'
            http: {
              metadata: {
                concurrentRequests: string(apiConcurrentRequests)
              }
            }
          }
        ]
      }
    }
  }
}

var workerContainers = [
  {
    name: 'worker'
    image: workerImage
    resources: containerResources
    env: [
      {
        name: 'API_URL'
        value: 'https://${api.properties.configuration.ingress.fqdn}'
      }
    ]
  }
]
// The job, started by hand: runs once, exits, and is judged by its exit code.
resource workerManual 'Microsoft.App/jobs@2024-03-01' = {
  name: manualJobName
  location: location
  tags: tags
  identity: pullIdentities
  properties: {
    environmentId: environmentId
    configuration: {
      triggerType: 'Manual'
      manualTriggerConfig: {
        parallelism: 1
        replicaCompletionCount: 1
      }
      replicaTimeout: workerTimeoutSeconds
      replicaRetryLimit: workerRetryLimit
      registries: registries
    }
    template: {
      containers: workerContainers
    }
  }
}

// The same image, started by the platform on a schedule.
resource workerScheduled 'Microsoft.App/jobs@2024-03-01' = {
  name: scheduledJobName
  location: location
  tags: tags
  identity: pullIdentities
  properties: {
    environmentId: environmentId
    configuration: {
      triggerType: 'Schedule'
      scheduleTriggerConfig: {
        cronExpression: workerSchedule
        parallelism: 1
        replicaCompletionCount: 1
      }
      replicaTimeout: workerTimeoutSeconds
      replicaRetryLimit: workerRetryLimit
      registries: registries
    }
    template: {
      containers: workerContainers
    }
  }
}

output apiUrl string = 'https://${api.properties.configuration.ingress.fqdn}'
@description('Resource ID of the container app.')
output id string = api.id

@description('Name of the container app.')
output name string = api.name
output manualJobName string = workerManual.name
output scheduledJobName string = workerScheduled.name
