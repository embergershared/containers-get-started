# Demo 11: the sample app on Azure Kubernetes Service

## Overview

| Item | Value |
|---|---|
| Concepts | Kubernetes objects (Deployment, Service, Job, CronJob), scale, self-healing, rolling update, rollback |
| Presentation section | Architecture and integration, deployment in Azure platforms, operate and maintain |
| Runs on | Azure Kubernetes Service, with the images in Azure Container Registry |
| Needs | Azure CLI, Azure Developer CLI, `kubectl` (`az aks install-cli` installs it), PowerShell 7; the registry of [demo 3](../Slide_06/03-tagging-and-registry.md) |
| Files | [infra/modules/kubernetes/main.bicep](../../../infra/modules/kubernetes/main.bicep), [infra/kubernetes/api.yaml](../../../infra/kubernetes/api.yaml), [infra/kubernetes/worker.yaml](../../../infra/kubernetes/worker.yaml), [scripts/deploy-kubernetes.ps1](../../../scripts/deploy-kubernetes.ps1) |
| Time | 25 minutes, plus about 10 minutes to create the cluster (do it before the session) |

| Need | On the laptop (demo 4) | Azure Container Apps (demo 7) | Azure Kubernetes Service (this demo) |
|---|---|---|---|
| Keep the API running | `api` service in Compose | Container app | Deployment |
| One address for it | Service name `api` | Ingress (HTTPS, public) | Service `readings-api` (inside the cluster) |
| Run the worker once | `docker compose run worker` | Manual job | Job |
| Run it on a schedule | Not covered | Scheduled job | CronJob |
| Described in | `compose.yaml` | Bicep | Kubernetes manifests (YAML) |
| You also manage | The laptop | Nothing below the app | The cluster: nodes, versions, upgrades, add-ons |

## Findings

- **The same two images run a third time, unchanged.** Laptop, Container Apps and Kubernetes
  differ in how the app is described, not in how it is built.
- **Kubernetes is the general tool; Container Apps is the prepared one.** What Container Apps
  gave for free (an HTTPS address, scaling rules, job history) is here an object to write or an
  add-on to install, and in exchange everything can be adjusted.
- **The words map one to one.** Container app and Deployment, ingress and Service, job and Job,
  scheduled job and CronJob: an architect who knows one platform can read the other.
- **Being apart has to be asked for.** Two copies on one node stop together when that node stops.
  A short rule in the manifest (`topologySpreadConstraints`) keeps the copies evenly spread.
- **The cluster pulls with its own identity.** Its nodes hold the `AcrPull` role on the
  registry; no password is stored in the cluster.

## Warnings

- **Steps 1 to 10 ran in a subscription on 2026-12-14,** with the commands as written (`kubectl`
  1.37, cluster 1.36): the cluster pulled both images from the registry with its own identity,
  the API answered through the port-forward, the job logged the summary, scaling to 4 used both
  nodes, a deleted pod was replaced within seconds, and version `0.2.0` rolled out and back.
  Step 11 (clean up) was not run.
- **The spread rule acts when a copy is placed; it never moves a running one.** After a node was
  down, or the cluster was stopped and started, both copies can be on one node. This spreads them
  again: `kubectl rollout restart deployment/readings-api --namespace readings`.
- **The port-forward ends when its pod is replaced** ("lost connection to pod"): after the
  update and after the rollback, start it again before calling the API.
- **Node sizes depend on the subscription.** The default is `Standard_D2s_v6`; when the preview
  refuses it, it lists the sizes allowed: set `nodeVmSize` in
  [infra/modules/kubernetes/main.bicep](../../../infra/modules/kubernetes/main.bicep).
- **A first `azd provision` needs `infra/core/tenant-codes.json`:** see
  [Deploy to Azure](../../getting-started.md#deploy-to-azure).
- **The cluster is billable while it exists:** two virtual machines, their disks and a load
  balancer. It is off by default (`DEPLOY_AKS`); delete it after the session (step 11).
- **This is a teaching cluster, not a production one.** Its API server is public and sign-in
  uses a cluster certificate. A production cluster signs people in with Microsoft Entra ID,
  is private, and has network policies and an upgrade plan.
- **The node size may not be available** in every region or subscription; `nodeVmSize` in
  `infra/modules/kubernetes/main.bicep` can be changed.

## Details

All commands: PowerShell (workstation) from the repository root, in local VS Code, not in the
dev container (demo 5, Overview).

### Steps

1. **Create the cluster** (before the session). The images of version `0.1.0` must be in the
   registry (demo 7, step 1).

   ```powershell
   azd env set DEPLOY_AKS true
   ```

   ```powershell
   azd provision --preview
   ```

   ```powershell
   azd provision
   ```

   - Look at: the preview adds one Kubernetes cluster and one role assignment.
   - Proves: the cluster is one short Bicep file, `infra/modules/kubernetes/main.bicep`; its nodes
     get the right to pull from the registry.

2. **Connect `kubectl` to the cluster.**

   ```powershell
   $rg = azd env get-value AZURE_RESOURCE_GROUP; $registry = azd env get-value AZURE_CONTAINER_REGISTRY_ENDPOINT
   ```

   ```powershell
   az aks get-credentials --resource-group $rg --name (azd env get-value AZURE_AKS_CLUSTER_NAME)
   ```

   ```powershell
   kubectl get nodes
   ```

   - Look at: two nodes, `Ready`.
   - Proves: a cluster is a set of machines behind one API; from here on every command talks
     to that API.

3. **Read the manifests.** Open `infra/kubernetes/api.yaml` and `infra/kubernetes/worker.yaml`.
   - Look at: four objects. The Deployment asks for 2 copies and carries the image, the
     settings, the probes, the limits and the rule that spreads the copies; the Service gives them one name; the Job and the
     CronJob run the worker.
   - Proves: Kubernetes is told what should exist, not what to do. Compare with `compose.yaml`.

4. **Deploy.**

   ```powershell
   ./scripts/deploy-kubernetes.ps1 -Registry $registry -Version 0.1.0
   ```

   ```powershell
   kubectl get deployments,pods,services,jobs,cronjobs --namespace readings --output wide
   ```

   - Look at: two `readings-api` pods `Running`, spread over the nodes; one worker pod
     `Completed`.
   - Proves: the service and the job of the earlier demos, as Kubernetes objects.

5. **Call the API.** It has no public address: open a tunnel from the laptop. First terminal:

   ```powershell
   kubectl port-forward service/readings-api 18473:8080 --namespace readings
   ```

   Second terminal:

   ```powershell
   Invoke-RestMethod http://localhost:18473/
   ```

   - Look at: version `0.1.0`, site `kubernetes`, and the name of a pod as host.
   - Proves: a Service is reachable inside the cluster only, until an ingress or a load
     balancer is added on purpose. Stop the tunnel with Ctrl+C when the demo ends.

6. **Read the job.**

   ```powershell
   kubectl logs job/readings-worker --namespace readings
   ```

   ```powershell
   kubectl get jobs --namespace readings
   ```

   - Look at: the summary line of the worker, and `1/1` completions. Every five minutes the
     CronJob adds a new Job to the list.
   - Proves: the worker found the API at `http://readings-api:8080`, the Service's name, as it
     did with Compose.

7. **Scale.**

   ```powershell
   kubectl scale deployment/readings-api --replicas 4 --namespace readings
   ```

   ```powershell
   kubectl get pods --namespace readings --selector app=readings-api --output wide
   ```

   - Look at: four pods within seconds, two on each node.
   - Proves: scaling is changing a number; the Service spreads requests over all of them, and
     the rule in the manifest spreads the pods over the nodes.

8. **Break one and watch it come back.** Delete a pod, using a name from the list above.

   ```powershell
   kubectl delete pod <pod-name> --namespace readings
   ```

   ```powershell
   kubectl get pods --namespace readings --selector app=readings-api
   ```

   - Look at: still four pods, one of them a few seconds old.
   - Proves: the orchestrator keeps the number that was asked for. Nobody restarted anything.

9. **Roll out a new version.** Build `0.2.0` in the registry, then change the image.

   ```powershell
   ./scripts/build-images.ps1 -Version 0.2.0 -CloudRegistry (azd env get-value AZURE_CONTAINER_REGISTRY_NAME)
   ```

   ```powershell
   kubectl set image deployment/readings-api api="$registry/readings-api:0.2.0" --namespace readings
   ```

   ```powershell
   kubectl rollout status deployment/readings-api --namespace readings
   ```

   - Look at: pods are replaced a few at a time. Start the port-forward of step 5 again (it
     ended with its pod): `GET /` now answers version `0.2.0`.
   - Proves: a rolling update. A new pod receives requests only once its readiness probe
     answers, so the API never stops.

10. **Roll back.**

    ```powershell
    kubectl rollout undo deployment/readings-api --namespace readings
    ```

    ```powershell
    kubectl rollout history deployment/readings-api --namespace readings
    ```

    - Look at: start the port-forward again; version `0.1.0` answers.
    - Proves: the previous version is one command away, because images are never changed, only
      replaced.

11. **Clean up** when the session is over. Delete the cluster only, and keep it off:

    ```powershell
    az aks delete --resource-group $rg --name (azd env get-value AZURE_AKS_CLUSTER_NAME) --yes
    ```

    ```powershell
    azd env set DEPLOY_AKS false
    ```

    Or remove everything, the registry and the container apps included:

    ```powershell
    azd down
    ```

### Talking points

- Choosing between the two platforms: Container Apps when the team wants to run containers
  without running a cluster; Kubernetes Service when it needs the Kubernetes API itself
  (operators, custom controllers, a service mesh, fine control of nodes and network), or
  already has Kubernetes skills and tooling.
- What this demo leaves out and a real cluster needs: ingress with TLS, autoscaling of pods and
  nodes, namespaces and quotas per team, network policies, secrets from a key vault, and
  deployment from a pipeline or with GitOps instead of `kubectl` on a laptop.
- AKS Automatic sets many of these up with recommended defaults.

### References

- [Azure Kubernetes Service documentation](https://learn.microsoft.com/azure/aks/)
- [Core Kubernetes concepts for AKS](https://learn.microsoft.com/azure/aks/core-aks-concepts)
- [Authenticate with Azure Container Registry from AKS](https://learn.microsoft.com/azure/aks/cluster-container-registry-integration)
- [Pod topology spread constraints, in the AKS reliability best practices](https://learn.microsoft.com/azure/aks/best-practices-app-cluster-reliability#pod-topology-spread-constraints)
- [Compare Container Apps with other Azure container options](https://learn.microsoft.com/azure/container-apps/compare-options)
- [What is AKS Automatic?](https://learn.microsoft.com/azure/aks/intro-aks-automatic)
