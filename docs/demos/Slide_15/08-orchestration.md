# Demo 8: orchestration

## Overview

| Item | Value |
|---|---|
| Concepts | What a platform does for a container: scale with load and to zero, restart, roll out, split traffic, roll back |
| Presentation section | Container basics, operations |
| Runs on | Azure Container Apps, on the API deployed by [demo 7](07-service-and-job.md) |
| Needs | Demo 7 deployed; Azure CLI with the `containerapp` extension, Azure Developer CLI, PowerShell 7 |
| Files | [infra/modules/container-apps/main.bicep](../../../infra/modules/container-apps/main.bicep) (`scale` and `probes`) |
| Time | 25 minutes |

| Behaviour | What you do | What the platform does |
|---|---|---|
| Scale out | Send more than 20 requests a second per copy | Adds replicas, up to 3 |
| Heal | Stop the process inside the container | Starts the container again |
| Roll out | Give it a new image | Creates a new revision next to the old one |
| Split traffic | Say 80 and 20 | Sends that share of the requests to each revision |
| Roll back | Say 100 and 0 | Sends everything to the old revision, which never left |
| Scale to zero | Allow 0 replicas | Stops the last one when nobody calls, starts one at the next call |

## Findings

- **You state what you want; the platform keeps it true.** No step of this demo starts, places or
  restarts a container by hand.
- **A revision is a version that can be gone back to.** It freezes an image and its settings, so a
  rollback is a change of traffic, not a new deployment.
- **The app makes it possible.** It is stateless, so copies can be added; it has health
  endpoints, so the platform knows when a copy is ready; it stops cleanly, so copies can be
  removed (demo 6 shows an app that has none of these).

## Warnings

- **Every step ran on the deployed API on 2026-12-15,** except the build of step 1: `0.2.0` was already
  in the registry. Steps 2, 3 and 9 were corrected from what was
  seen; the load of step 2 ran for one minute, then for two.
- **The first call after zero takes half a minute or more:** 46 and 32 seconds on 2026-12-15, then 0.2
  seconds for the next one. Say so before you make the call.
- **The steps change the deployed app by hand.** Step 10 puts it back as Bicep describes it.
- **More replicas cost more** while they run. The load of step 2 lasts two minutes.
- **The platform waits 5 minutes before it removes replicas,** so that a short pause in the load
  does not stop and start containers. Plan a break, or talk over it.
- **Send load to your own demo app only.**

## Details

All commands: PowerShell (workstation) from the repository root, in local VS Code, not in the
dev container (demo 5, Overview).

### Steps

1. **Read the names and the starting point.** The images `0.1.0` and `0.2.0` must be in the
   registry; the last command builds the second one if it is missing.

   ```powershell
   $rg = azd env get-value AZURE_RESOURCE_GROUP; $api = azd env get-value API_URL; $apiName = azd env get-value CONTAINER_APP_NAME; $registry = azd env get-value AZURE_CONTAINER_REGISTRY_ENDPOINT
   ```

   ```powershell
   az containerapp show --name $apiName --resource-group $rg --query "{image:properties.template.containers[0].image, min:properties.template.scale.minReplicas, max:properties.template.scale.maxReplicas, rule:properties.template.scale.rules[0].http.metadata}" --output jsonc
   ```

   ```powershell
   ./scripts/build-images.ps1 -Version 0.2.0 -CloudRegistry (azd env get-value AZURE_CONTAINER_REGISTRY_NAME)
   ```

   - Look at: version `0.1.0`, from 1 to 3 replicas, one more for every 20 concurrent requests.
   - Proves: the wish is written down; nothing says when or where to start a copy.

2. **Scale out: send load.** 40 callers at once, for two minutes: a new
   replica needs up to a minute before it answers.

   ```powershell
   $end = (Get-Date).AddSeconds(120); 1..40 | ForEach-Object -ThrottleLimit 40 -Parallel { while ((Get-Date) -lt $using:end) { (Invoke-RestMethod "$using:api/").host } } | Group-Object -NoElement | Sort-Object Count -Descending
   ```

   ```powershell
   az containerapp replica list --name $apiName --resource-group $rg --query "[].{replica:name, state:properties.runningState, created:properties.createdTime}" --output table
   ```

   - Look at: three host names answered; the replica list shows three, two of them new.
   - Proves: more load, more copies, and the requests are spread over them. The same image
     and settings ran in all three.

3. **Heal: stop the process inside a container.** This sends the stop signal to the main process of
   one replica, using the Python that is in the image. The command has no space inside its last part,
   because `az containerapp exec` cuts it at each space, quotes or not.

   ```powershell
   az containerapp exec --name $apiName --resource-group $rg --command "python -c __import__('os').kill(1,15)"
   ```

   ```powershell
   az containerapp replica list --name $apiName --resource-group $rg --query "[].{replica:name, state:properties.runningState, restarts:properties.containers[0].restartCount}" --output table
   ```

   ```powershell
   Invoke-RestMethod "$api/"
   ```

   - Look at: within about 15 seconds one replica goes from `NotRunning` to `Running` and counts a
     restart (repeat the second command), and the API answers all along.
   - Proves: the platform compares what runs with what was asked, and repairs the difference.

4. **Roll out, without sending traffic to it.** Keep several revisions active, give all the
   traffic to the current one, then create the new one.

   ```powershell
   $old = az containerapp revision list --name $apiName --resource-group $rg --query "[?properties.active].name | [0]" --output tsv; $old
   ```

   ```powershell
   az containerapp revision set-mode --name $apiName --resource-group $rg --mode multiple
   ```

   ```powershell
   az containerapp ingress traffic set --name $apiName --resource-group $rg --revision-weight "$old=100"
   ```

   ```powershell
   $suffix = "v2-$(Get-Date -Format MMddHHmm)"; $new = "$apiName--$suffix"
   ```

   ```powershell
   az containerapp update --name $apiName --resource-group $rg --image "$registry/readings-api:0.2.0" --revision-suffix $suffix --query "properties.latestRevisionName"
   ```

   ```powershell
   (Invoke-RestMethod "$api/").version
   ```

   - Look at: the new revision exists, and the public address still answers `0.1.0`.
   - Proves: deploying a version and giving it to users are two separate decisions.

5. **Try the new version at its own address.**

   ```powershell
   az containerapp revision label add --name $apiName --resource-group $rg --revision $new --label next --yes
   ```

   ```powershell
   Invoke-RestMethod ($api -replace '^https://([^.]+)\.', 'https://$1---next.')
   ```

   - Look at: version `0.2.0`, at an address only the team knows.
   - Proves: the new version is tested on the real platform before any user sees it.

6. **Split the traffic: 80 and 20.**

   ```powershell
   az containerapp ingress traffic set --name $apiName --resource-group $rg --revision-weight "$old=80" "$new=20"
   ```

   ```powershell
   1..100 | ForEach-Object { (Invoke-RestMethod "$api/").version } | Group-Object -NoElement
   ```

   - Look at: about 80 answers from `0.1.0` and 20 from `0.2.0`.
   - Proves: a new version can meet a small share of the users first.

7. **Finish the rollout.**

   ```powershell
   az containerapp ingress traffic set --name $apiName --resource-group $rg --revision-weight "$old=0" "$new=100"
   ```

   ```powershell
   1..20 | ForEach-Object { (Invoke-RestMethod "$api/").version } | Group-Object -NoElement
   ```

   - Look at: only `0.2.0` answers.

8. **Roll back.**

   ```powershell
   az containerapp ingress traffic set --name $apiName --resource-group $rg --revision-weight "$old=100" "$new=0"
   ```

   ```powershell
   1..20 | ForEach-Object { (Invoke-RestMethod "$api/").version } | Group-Object -NoElement
   ```

   - Look at: only `0.1.0` answers, seconds later. Nothing was built or deployed.
   - Proves: going back is as easy as going forward, as long as the old revision is kept.

9. **Scale to zero.** Go back to one revision at a time, allow no replica at all, then call
   nothing for about six minutes.

   ```powershell
   az containerapp revision set-mode --name $apiName --resource-group $rg --mode single
   ```

   ```powershell
   az containerapp update --name $apiName --resource-group $rg --image "$registry/readings-api:0.1.0" --min-replicas 0 --query "properties.latestRevisionName"
   ```

   ```powershell
   az containerapp revision list --name $apiName --resource-group $rg --query "[?properties.active].{revision:name, state:properties.runningState}" --output table
   ```

   ```powershell
   Measure-Command { Invoke-RestMethod "$api/" } | Select-Object TotalSeconds
   ```

   ```powershell
   Measure-Command { Invoke-RestMethod "$api/" } | Select-Object TotalSeconds
   ```

   - Look at: the state is `ScaledToZero` once the wait is over. The first call takes half a minute
     or more, until a container is started and ready; the second is quick. The scheduled job of demo 7 calls the API
     every five minutes: stop it first, or the API never reaches zero (see below).
   - Proves: nothing runs, nothing is billed, and the app still answers, for the price of a slow
     first call.

10. **Put everything back as Bicep describes it.**

    ```powershell
    azd provision
    ```

    - Look at: one revision mode, version `0.1.0`, from 1 to 3 replicas.
    - Proves: the files in Git stay the reference; what was typed during the demo is undone.

### Keep the scheduled job quiet for step 9

Before the wait, give the job a schedule that does not fall during the demo (here, the first of January).
`azd provision` puts the five minutes back.

```powershell
az containerapp job update --name (azd env get-value CONTAINER_APPS_JOB_SCHEDULED_NAME) --resource-group $rg --cron-expression "0 0 1 1 *"
```

### Talking points

- Compose (demo 4) starts containers and stops there. Everything on this page is what an
  orchestrator adds.
- Scaling rules can follow something else than requests: messages waiting in a queue, processor
  use, a schedule.
- Keep at least one replica for an API people wait for; go to zero for internal tools, test
  environments and work that can wait half a minute.
- A database change must work with both versions, because both run during a rollout.
- Demo 11 shows the same ideas on Kubernetes, with its own words: ReplicaSet, rolling update,
  `rollout undo`. Demo 10 does steps 4 to 7 from a pipeline.

### References

- [Scaling rules](https://learn.microsoft.com/azure/container-apps/scale-app)
- [Revisions](https://learn.microsoft.com/azure/container-apps/revisions)
- [Traffic splitting](https://learn.microsoft.com/azure/container-apps/traffic-splitting)
- [Blue-green deployment](https://learn.microsoft.com/azure/container-apps/blue-green-deployment)
- [Health probes](https://learn.microsoft.com/azure/container-apps/health-probes)
