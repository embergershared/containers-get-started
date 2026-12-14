// Azure Container Apps: the API as a container app (a service) and the worker as two jobs
// (started by hand, and on a schedule). All three pull their image from the registry with one
// managed identity: no password anywhere.

@description('Short unique suffix for the resource names.')
param resourceToken string
param location string
param tags object = {}

@description('Name of the container registry that holds the images (same resource group).')
param registryName string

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

@description('Days the logs are kept.')
param logRetentionDays int = 30

// The smallest size Container Apps offers: enough for the sample app.
var containerResources = {
  cpu: json('0.25')
  memory: '0.5Gi'
}
// Built-in role "AcrPull": the right to pull images, nothing else.
var acrPullRoleId = '7f951dda-4ed3-4680-a7ca-43fe172d538d'

var apiImage = '${registry.properties.loginServer}/readings-api:${imageTag}'
var workerImage = '${registry.properties.loginServer}/readings-worker:${imageTag}'

resource registry 'Microsoft.ContainerRegistry/registries@2023-07-01' existing = {
  name: registryName
}

// One identity for the app and the jobs, allowed to pull from the registry.
resource pullIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-${resourceToken}'
  location: location
  tags: tags
}

resource pullRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(registry.id, pullIdentity.id, acrPullRoleId)
  scope: registry
  properties: {
    principalId: pullIdentity.properties.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', acrPullRoleId)
  }
}

resource logs 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: 'log-${resourceToken}'
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

// The environment: the shared boundary (network, logs) the app and the jobs run in.
resource environment 'Microsoft.App/managedEnvironments@2024-03-01' = {
  name: 'cae-${resourceToken}'
  location: location
  tags: tags
  properties: {
    // Logs go through Azure Monitor, so no workspace key is needed here.
    appLogsConfiguration: {
      destination: 'azure-monitor'
    }
  }
}

resource environmentLogs 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'to-log-analytics'
  scope: environment
  properties: {
    workspaceId: logs.id
    logs: [
      {
        categoryGroup: 'allLogs'
        enabled: true
      }
    ]
  }
}

// The service: always running, reached over HTTPS, restarted and scaled by the platform.
resource api 'Microsoft.App/containerApps@2024-03-01' = {
  name: 'readings-api'
  location: location
  tags: tags
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${pullIdentity.id}': {}
    }
  }
  properties: {
    environmentId: environment.id
    configuration: {
      ingress: {
        external: true
        targetPort: apiPort
        allowInsecure: false
      }
      registries: [
        {
          server: registry.properties.loginServer
          identity: pullIdentity.id
        }
      ]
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
  dependsOn: [
    pullRole
  ]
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
var workerRegistries = [
  {
    server: registry.properties.loginServer
    identity: pullIdentity.id
  }
]
var workerIdentity = {
  type: 'UserAssigned'
  userAssignedIdentities: {
    '${pullIdentity.id}': {}
  }
}

// The job, started by hand: runs once, exits, and is judged by its exit code.
resource workerManual 'Microsoft.App/jobs@2024-03-01' = {
  name: 'readings-worker-manual'
  location: location
  tags: tags
  identity: workerIdentity
  properties: {
    environmentId: environment.id
    configuration: {
      triggerType: 'Manual'
      manualTriggerConfig: {
        parallelism: 1
        replicaCompletionCount: 1
      }
      replicaTimeout: workerTimeoutSeconds
      replicaRetryLimit: workerRetryLimit
      registries: workerRegistries
    }
    template: {
      containers: workerContainers
    }
  }
  dependsOn: [
    pullRole
  ]
}

// The same image, started by the platform on a schedule.
resource workerScheduled 'Microsoft.App/jobs@2024-03-01' = {
  name: 'readings-worker-scheduled'
  location: location
  tags: tags
  identity: workerIdentity
  properties: {
    environmentId: environment.id
    configuration: {
      triggerType: 'Schedule'
      scheduleTriggerConfig: {
        cronExpression: workerSchedule
        parallelism: 1
        replicaCompletionCount: 1
      }
      replicaTimeout: workerTimeoutSeconds
      replicaRetryLimit: workerRetryLimit
      registries: workerRegistries
    }
    template: {
      containers: workerContainers
    }
  }
  dependsOn: [
    pullRole
  ]
}

output apiUrl string = 'https://${api.properties.configuration.ingress.fqdn}'
output apiName string = api.name
output manualJobName string = workerManual.name
output scheduledJobName string = workerScheduled.name
