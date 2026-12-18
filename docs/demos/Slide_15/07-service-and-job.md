# Demo 7: service and job on Azure Container Apps

## Overview

| Item | Value |
|---|---|
| Concepts | Service and job on a managed platform: ingress, probes, replicas, manual and scheduled runs, exit codes |
| Presentation section | Architecture and integration, deployment in Azure platforms |
| Runs on | Azure Container Apps, with the images in Azure Container Registry |
| Needs | Azure CLI with the `containerapp` extension, Azure Developer CLI, PowerShell 7; the registry of [demo 3](../Slide_06/03-tagging-and-registry.md) |
| Files | [infra/modules/container-apps/main.bicep](../../../infra/modules/container-apps/main.bicep), [infra/modules/container-apps-environment/main.bicep](../../../infra/modules/container-apps-environment/main.bicep), [infra/main.bicep](../../../infra/main.bicep) |
| Time | 20 minutes (the deployment itself takes a few minutes) |

| | Service: the API (`ca-...-api`) | Job: the worker, twice (`caj-...-manual`, `caj-...-sched`) |
|---|---|---|
| Azure resource | Container app | Container Apps job |
| Runs | All the time | Until its work is done, then stops |
| Started by | The platform, at deployment | A person (manual) or a schedule (every 5 minutes) |
| Reached by | An HTTPS address (ingress) | Nothing: it has no address |
| Healthy means | Its probes answer (`/healthz`, `/readyz`) | It exited with code `0` |
| When it fails | The container is restarted | The run is marked Failed and tried again once |
| Scales by | Adding replicas (1 to 3 here) | Running more executions |
| Pays for | The replicas that run | The seconds each run lasts |

## Findings

- **The same two images of the laptop demos run unchanged.** Only their settings differ:
  `SITE_NAME` for the API, `API_URL` for the worker.
- **A service and a job are two different Azure resources** made from the same kind of image.
  The choice is about how the work behaves, not about how the image is built.
- **The platform does what Compose did by hand, and more:** it pulls the image, gives the
  service an HTTPS address and a certificate, checks its health, and keeps a history of every
  job run.
- **No password is stored.** The app and the jobs pull from the registry with a managed
  identity that only has the `AcrPull` role.

## Warnings

- **Every step ran in a subscription on 2026-12-14,** with the commands as written (Azure CLI
  `containerapp` extension 1.3.0b6): the API answered on its public address, a manual job run
  succeeded and its log showed the summary, the scheduled job ran every five minutes, and a run
  started with a wrong `API_URL` ended `Failed`. The portal view and `azd down` were not run.
- **A first `azd provision` needs `infra/core/tenant-codes.json`:** see
  [Deploy to Azure](../../getting-started.md#deploy-to-azure).
- **This creates billable resources:** a container app with one replica always running, two
  jobs, a Log Analytics workspace, and the registry. Remove them after the session
  (`azd down`).
- **The API is public and has no sign-in.** It serves fixed sample data only; do not reuse this
  ingress setting for a real API.
- **The images must be in the registry first.** The container app is created only once
  `IMAGE_TAG` is set (step 2); an app cannot start from an image that is not there.
- **The first deployment may fail on the image pull** if the `AcrPull` role is not active yet;
  running `azd provision` again is then enough.

## Details

All commands: PowerShell (workstation) from the repository root, in local VS Code, not in the
dev container (demo 5, Overview).

### Steps

1. **Put the images in the registry.** Demo 3 pushes only the API image by hand; this step
   creates the registry and puts both images there.

   ```powershell
   azd provision
   ```

   ```powershell
   ./scripts/build-images.ps1 -Version 0.1.0 -CloudRegistry (azd env get-value AZURE_CONTAINER_REGISTRY_NAME)
   ```

   - Proves: the registry comes first; every runtime pulls from it.

2. **Say which version to run, preview, deploy.**

   ```powershell
   azd env set IMAGE_TAG 0.1.0
   ```

   ```powershell
   azd provision --preview
   ```

   ```powershell
   azd provision
   ```

   ```powershell
   $rg = azd env get-value AZURE_RESOURCE_GROUP; $api = azd env get-value API_URL; $apiName = azd env get-value CONTAINER_APP_NAME
   ```

   ```powershell
   $job = azd env get-value CONTAINER_APPS_JOB_MANUAL_NAME; $sched = azd env get-value CONTAINER_APPS_JOB_SCHEDULED_NAME
   ```

   - Look at: the preview adds an environment, one container app and two jobs; the names follow one
     pattern (`<type>-<tenant>-<region>-<subscription>-<environment>`), read here from the azd
     environment so that none is typed.
   - Proves: the platform is described in one Bicep file,
     `infra/modules/container-apps/main.bicep`; open it and find the app and the two jobs.

3. **Call the service.**

   ```powershell
   Invoke-RestMethod "$api/"
   ```

   ```powershell
   Invoke-RestMethod "$api/api/readings"
   ```

   - Look at: version `0.1.0`, site `container-apps`, and an `https://` address nobody
     configured.
   - Proves: ingress gives a service its address, its certificate and its load balancing.

4. **See what keeps it alive.**

   ```powershell
   az containerapp show --name $apiName --resource-group $rg --query "properties.template.containers[0].probes" --output jsonc
   ```

   ```powershell
   az containerapp replica list --name $apiName --resource-group $rg --query "[].{replica:name, state:properties.runningState}" --output table
   ```

   ```powershell
   az containerapp logs show --name $apiName --resource-group $rg --tail 20
   ```

   - Look at: the liveness and readiness probes on the endpoints of the sample app; one
     replica running; the probe calls in the log.
   - Proves: the health endpoints written in the app are what the platform uses to restart a
     container or to stop sending it requests.

5. **Run the job by hand.**

   ```powershell
   az containerapp job start --name $job --resource-group $rg
   ```

   ```powershell
   az containerapp job execution list --name $job --resource-group $rg --query "[].{run:name, status:properties.status, started:properties.startTime, ended:properties.endTime}" --output table
   ```

   ```powershell
   az containerapp job logs show --name $job --resource-group $rg --container worker
   ```

   - Look at: one execution, `Running` then `Succeeded` a few seconds later, and the worker's
     summary line in its log. Then nothing runs.
   - Proves: a job is judged by how it ends. The worker returned `0`, so the run succeeded.

6. **Let the schedule run it.**

   ```powershell
   az containerapp job execution list --name $sched --resource-group $rg --query "[].{run:name, status:properties.status, started:properties.startTime}" --output table
   ```

   - Look at: one execution every five minutes, started by nobody.
   - Proves: the same image, with a schedule instead of a person. In the Azure portal
     (Browser), the job's **Execution history** shows each run.

7. **Make a run fail.** Start the job with an address where no API answers.

   ```powershell
   az containerapp job start --name $job --resource-group $rg --image (az containerapp job show --name $job --resource-group $rg --query "properties.template.containers[0].image" --output tsv) --container-name worker --env-vars API_URL=https://localhost:9
   ```

   ```powershell
   az containerapp job execution list --name $job --resource-group $rg --query "[].{run:name, status:properties.status}" --output table
   ```

   - Look at: the new execution ends as `Failed`, after one retry.
   - Proves: the worker's non-zero exit code is the whole contract between a job and its
     platform: no health endpoint, no address.

8. **Compare the two** with the table at the top of this page, then look at them side by side
   in the Azure portal (Browser): the container app has **Ingress**, **Revisions and replicas**
   and **Scale**; the job has **Execution history** and a trigger.

9. **Clean up** when the session is over. This removes everything, the registry included.

   ```powershell
   azd down
   ```

### Talking points

- Choosing between the two: does the work wait for requests (service) or does it have a
  beginning and an end (job)? Nightly exports, data loads, migrations and queue processing
  are jobs.
- A third trigger exists: an event, such as messages waiting in a queue.
- The service scales on concurrent requests here, between 1 and 3 replicas; it can also scale
  to zero. Scaling, revisions and traffic splitting are demo 8.
- The same app runs on Kubernetes in demo 11, where these ideas have other names (Deployment,
  Service, Job, CronJob).

### References

- [Azure Container Apps overview](https://learn.microsoft.com/azure/container-apps/overview)
- [Jobs in Azure Container Apps](https://learn.microsoft.com/azure/container-apps/jobs)
- [Pull images with a managed identity](https://learn.microsoft.com/azure/container-apps/managed-identity-image-pull)
- [Health probes](https://learn.microsoft.com/azure/container-apps/health-probes)
- [Ingress](https://learn.microsoft.com/azure/container-apps/ingress-overview)
- [Log storage and monitoring options](https://learn.microsoft.com/azure/container-apps/log-options)
