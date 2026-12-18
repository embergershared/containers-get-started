# Clean up

## Overview

Everything the demos leave behind, and where to remove it. Do only the rows of the demos you
ran. Every command runs in PowerShell (workstation), from the repository root, in local VS Code.

| Demo | Leaves behind | Where | Billed | Remove it |
|---|---|---|---|---|
| 1, 2 | Containers `demo-web` and `api`, network `demo-net`, images | Laptop | No | [Laptop](#1-laptop) |
| 3 | Images on the laptop and in the registry, a registry sign-in | Laptop, Azure | Registry | [Laptop](#1-laptop), [everything in Azure](#4-everything-in-azure) |
| 4 | The app's containers, network and images | Laptop | No | [Laptop](#1-laptop) |
| 5 | The dev container, its images and volumes | Laptop | No | [Dev container](#dev-container-demo-5) |
| 6 | Containers `before`, `after1`, `after2`, the volume `workorders-data`, images | Laptop | No | [Laptop](#1-laptop) |
| 7, 8 | Container app, two jobs, logs, registry | Azure | Yes | [Everything in Azure](#4-everything-in-azure) |
| 9 | One variable, secrets and two environments; an identity | GitHub, Azure | No | [GitHub](#2-github-demo-9), then [everything in Azure](#4-everything-in-azure) |
| 10 | Windows app and its plan | Azure | Yes, while the plan exists | [One demo only](#3-one-azure-demo-only) |
| 11 | Kubernetes cluster; its entry in the `kubectl` configuration | Azure, laptop | Yes, while the cluster exists | [One demo only](#3-one-azure-demo-only) |

## Findings

- **`azd down` removes everything in Azure, and nothing else.** The GitHub settings, the images on the
  laptop and the `kubectl` entry stay until you remove them.
- **The order matters.** Switch the pipeline off before you delete what it deploys to, and read
  the resource names before `azd down`.
- **The two expensive demos can go on their own.** The Windows plan (10) and the cluster (11) can be
  deleted right after the session, while the rest stays for the next one.

## Warnings

- **Not run yet:** `azd down`, `az aks delete`, the three `kubectl config` deletions, and the deletion of
  the GitHub secrets and environments. The demo 10 commands ran in a subscription on 2026-12-15.
- **Deleting cannot be undone.** `docker volume rm workorders-data` deletes the work orders of demo 6;
  `azd down` deletes the registry with every image in it.
- **Check the subscription and the azd environment first** ([step 4](#4-everything-in-azure) shows how).
- **No `docker system prune` here, on purpose.** It also removes what other projects left on the
  laptop. The commands below name what the demos created.
- **The logs stay recoverable for 14 days.** Azure keeps a deleted Log Analytics workspace that long;
  provisioning again with the same names in that time brings it back with its data
  ([Microsoft Learn](https://learn.microsoft.com/azure/azure-monitor/logs/delete-workspace)).

## Details

### 1. Laptop

1. **Stop the Compose app** (demo 4).

   ```powershell
   docker compose down
   ```

2. **Look at the demos' other containers** (demos 1, 2 and 6). The filter matches part of a name: check that
   each one is from a demo, `api` above all, which is a common name.

   ```powershell
   docker ps -a --filter name=demo-web --filter name=api --filter name=before --filter name=after --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}'
   ```

3. **Remove them.** A name that does not exist is skipped.

   ```powershell
   docker rm -f demo-web api before after1 after2
   ```

   ```powershell
   docker network rm -f demo-net
   ```

4. **Delete the work orders** of demo 6.

   ```powershell
   docker volume rm -f workorders-data
   ```

5. **List the demos' images,** then remove them. The list includes the names that start with a registry.

   ```powershell
   $images = docker image ls --filter 'reference=readings-*' --filter 'reference=*/readings-*' --filter 'reference=workorders-*' --format '{{.Repository}}:{{.Tag}}'; $images
   ```

   ```powershell
   if ($images) { docker image rm $images }
   ```

   The base image `python:3.13-slim` stays: other projects may use it. To remove it too:

   ```powershell
   docker image rm python:3.13-slim
   ```

6. **Sign Docker out of the registry** (demo 3). It is `docker.exe`, the CLI that `az acr login` signed in.

   ```powershell
   docker.exe logout (azd env get-value AZURE_CONTAINER_REGISTRY_ENDPOINT)
   ```

#### Dev container (demo 5)

1. In VS Code, go back to the local folder (F1, *Dev Containers: Reopen Folder Locally*).
2. List the dev containers, then the volumes of this one. Note the volume whose name starts with
   `dind-var-lib-docker-`: it holds the images of the dev container's own Docker engine.

   ```powershell
   docker ps -a --filter label=devcontainer.local_folder --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}'
   ```

   ```powershell
   docker inspect <container-name> --format '{{range .Mounts}}{{.Name}} {{end}}'
   ```

3. Remove the container, then that volume. Leave the volume named `vscode`: every dev container
   shares it.

   ```powershell
   docker rm -f <container-name>
   ```

   ```powershell
   docker volume rm <dind-volume-name>
   ```

4. Remove the images VS Code built for it.

   ```powershell
   $images = docker image ls --filter 'reference=vsc-containers-get-started-*' --format '{{.Repository}}:{{.Tag}}'; $images
   ```

   ```powershell
   if ($images) { docker image rm $images }
   ```

### 2. GitHub (demo 9)

1. **Switch the deployment off.** Do this before deleting anything in Azure: while it is on, every
   merge to `main` deploys, and fails once the resources are gone.

   ```powershell
   $repo = gh repo view --json nameWithOwner --jq .nameWithOwner
   ```

   ```powershell
   gh variable set CONTAINERS_DEPLOY_ENABLED --body false --repo $repo
   ```

2. **Delete the secrets and the environments,** only when the demo will not run again: its setup
   creates them. `gh` deletes one secret at a time
   ([manual](https://cli.github.com/manual/gh_secret_delete)), and the API one environment at a time
   ([reference](https://docs.github.com/rest/deployments/environments#delete-an-environment)).

   ```powershell
   foreach ($name in 'AZURE_CLIENT_ID', 'AZURE_TENANT_ID', 'AZURE_SUBSCRIPTION_ID', 'AZURE_RESOURCE_GROUP', 'AZURE_CONTAINER_REGISTRY_NAME', 'CONTAINER_APP_NAME', 'CONTAINER_APPS_JOB_MANUAL_NAME', 'CONTAINER_APPS_JOB_SCHEDULED_NAME') { gh secret delete $name --repo $repo }
   ```

   ```powershell
   foreach ($name in 'staging', 'production') { gh api -X DELETE "repos/$repo/environments/$name" }
   ```

### 3. One Azure demo only

Keeps the registry and the container apps. `azd provision` creates what is asked for but does not
delete what no longer is, so each resource is deleted by name, then switched off in the azd
environment.

**Windows app and its plan (demo 10)**

```powershell
$rg = azd env get-value AZURE_RESOURCE_GROUP
```

```powershell
az webapp delete --name (azd env get-value WINDOWS_APP_NAME) --resource-group $rg --keep-empty-plan
```

```powershell
az appservice plan delete --name (azd env get-value WINDOWS_PLAN_NAME) --resource-group $rg --yes
```

```powershell
azd env set WINDOWS_IMAGE_TAG ''
```

**Kubernetes cluster (demo 11).** Its nodes, disks and load balancer go with it
([Microsoft Learn](https://learn.microsoft.com/azure/aks/delete-cluster)).

```powershell
$rg = azd env get-value AZURE_RESOURCE_GROUP; $cluster = azd env get-value AZURE_AKS_CLUSTER_NAME
```

```powershell
az aks delete --resource-group $rg --name $cluster --yes
```

```powershell
azd env set DEPLOY_AKS false
```

Then remove the cluster from the laptop's `kubectl` configuration:

```powershell
kubectl config delete-context $cluster; kubectl config delete-cluster $cluster; kubectl config delete-user "clusterUser_${rg}_$cluster"
```

### 4. Everything in Azure

1. **Switch the pipeline off first,** if demo 9 was set up: [GitHub](#2-github-demo-9), step 1.

2. **Check where you are.** The subscription and the default azd environment must be the demos'.

   ```powershell
   az account show --query "{subscription:name, user:user.name}" --output table
   ```

   ```powershell
   azd env list
   ```

3. **Keep the names,** to check the result and to clean the `kubectl` configuration afterwards.

   ```powershell
   $rg = azd env get-value AZURE_RESOURCE_GROUP; $cluster = azd env get-value AZURE_AKS_CLUSTER_NAME
   ```

4. **Remove the resources.** `azd` asks for confirmation first.

   ```powershell
   azd down
   ```

5. **Check that the resource group is gone.** The answer must be `false`.

   ```powershell
   az group exists --name $rg
   ```

6. **If demo 11 ran,** remove the cluster from the `kubectl` configuration: the last command of
   [One Azure demo only](#3-one-azure-demo-only).

7. **Choose what happens to the azd environment,** which is a local folder.
   - To run the demos again later, switch the optional parts off. Otherwise the next `azd provision`
     tries to start the apps from images that were deleted with the registry.

     ```powershell
     azd env set IMAGE_TAG= WINDOWS_IMAGE_TAG= GITHUB_SUBJECT_PREFIX= DEPLOY_AKS=false
     ```

   - To forget it, delete its local files (`azd env list` gives the name):

     ```powershell
     azd env remove <name>
     ```

   `infra/core/tenant-codes.json` stays in both cases: the next deployment needs it.
