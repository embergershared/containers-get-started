# Demo 10: Linux and Windows containers

## Overview

| Item | Value |
|---|---|
| Concepts | The base image brings an operating system; the host must match it; when a Windows container is the right choice |
| Presentation section | Deployment |
| Runs on | Azure: the Linux image on Container Apps (demo 7), the Windows image on App Service |
| Needs | The registry of [demo 3](../Slide_06/03-tagging-and-registry.md), [demo 7](07-service-and-job.md) deployed; Azure CLI, Azure Developer CLI, PowerShell 7 |
| Files | [src/api/Dockerfile](../../../src/api/Dockerfile), [src/api/Dockerfile.windows](../../../src/api/Dockerfile.windows), [infra/modules/windows-container/main.bicep](../../../infra/modules/windows-container/main.bicep) |
| Time | 20 minutes, plus the Windows build and deployment before the session |

| The same API | Linux | Windows |
|---|---|---|
| Base image | `python:3.13-slim` (Debian) | `python:3.13-windowsservercore-ltsc2022` |
| Size in the registry (compressed) | 43 MB | 2.3 GB, nearly all of it the base image |
| Restart until ready (measured 2026-12-15) | 0.4 seconds, on a laptop | 27 and 36 seconds, on App Service P1v3 |
| Runs as | `app`, created in the Dockerfile | `ContainerUser`, built in the base image |
| Must match the host | Any recent Linux, same processor type | The Windows Server version too |
| On this laptop's Linux engine | Yes | No |

Where each can run in Azure, from Microsoft Learn (2026-12-15):

| Service | Linux | Windows |
|---|---|---|
| [Container Apps](https://learn.microsoft.com/azure/container-apps/containers#limitations) | Yes | No |
| [App Service](https://learn.microsoft.com/azure/app-service/configure-custom-container#supported-parent-images) | Yes | Yes: Windows Server 2019 and 2022 images, not 2025; Premium v3 plan, from size P1v3 |
| [Kubernetes Service](https://learn.microsoft.com/azure/aks/windows-best-practices) | Yes | Yes, on Windows nodes (2022, 2025) next to the Linux nodes a cluster always has |
| [Container Instances](https://learn.microsoft.com/azure/container-instances/container-instances-overview#linux-and-windows-containers) | Yes | Yes, one container per group; the [documented base images](https://learn.microsoft.com/azure/container-instances/container-instances-faq) stop at Windows Server 2019 |

## Findings

- **The code is the same; the base image decides the rest.** Not a line of `src/api` changed
  between the two images: only the Dockerfile did.
- **A container has no operating system of its own to boot.** It uses the host's kernel, so a
  Linux image needs a Linux host and a Windows image a Windows host, of a matching version.
- **The Windows image is about 50 times larger.** That is storage, time to pull, and time to
  start on a new machine.
- **Fewer platforms take it,** and in larger, more expensive sizes.
- **So Linux is the default, and Windows is for applications that need Windows:** .NET Framework,
  IIS modules, COM components, Windows-only libraries.

## Warnings

- **Steps 2 to 7 ran in a subscription on 2026-12-15,** with the Windows plan in West US 3. The timing
  commands of step 6 were corrected, then run again.
- **Prepare it at least half an hour ahead.** The build took 11 minutes and the deployment 3; the
  address then answered `202` for more than 2 minutes while the image was pulled and started.
- **The plan is billed as long as it exists,** used or not, and it is a Premium size. Create it for the
  session, and remove it right after (last step).
- **Many subscriptions have no quota for this plan size in some regions.** The preview then
  says `InternalSubscriptionIsOverQuotaForSku`: choose another region for this plan only (step 3), or
  ask for quota in the Azure portal.
- **The preview lists fewer resources once the Windows container is on:** Azure cannot analyse
  parts of the template before they are deployed. Missing from the list does not mean deleted.
- **The API is public and has no sign-in,** as in demo 7.

## Details

All commands: PowerShell (workstation) from the repository root, in local VS Code, not in the
dev container (demo 5, Overview).

### Steps

1. **Compare the two recipes.**

   ```powershell
   git diff --no-index src/api/Dockerfile src/api/Dockerfile.windows
   ```

   - Look at: the `FROM` line, the path `C:/app`, the user. The code and the start command are the same.
   - Proves: the choice of operating system is one line, with consequences.

2. **Build the Windows image in the registry** (before the session). It cannot be built on a Linux engine.

   ```powershell
   $registry = azd env get-value AZURE_CONTAINER_REGISTRY_NAME; $commit = git rev-parse HEAD; $shortHash = $commit.Substring(0, 7)
   ```

   ```powershell
   az acr build --registry $registry --platform windows --file src/api/Dockerfile.windows --image readings-api:0.1.0-windows-ltsc2022 --image "readings-api:$shortHash-windows-ltsc2022" --build-arg APP_VERSION=0.1.0 --build-arg GIT_COMMIT=$commit src/api
   ```

   - Look at: the tag names the Windows version, because the host must match it.
   - Proves: the registry stores both kinds, and can build both.

3. **Deploy it** (before the session).

   ```powershell
   azd env set WINDOWS_IMAGE_TAG 0.1.0-windows-ltsc2022
   ```

   Only if the preview reports no quota in your region, give the plan another one:

   ```powershell
   azd env set WINDOWS_LOCATION westus3
   ```

   ```powershell
   azd provision --preview
   ```

   ```powershell
   azd provision
   ```

   - Look at: `infra/modules/windows-container/main.bicep`: a plan of size P1v3 and a web app.
   - Proves: Container Apps cannot run this image, so the platform follows from the base image.

4. **Compare the sizes.**

   ```powershell
   az acr manifest list-metadata --registry $registry --name readings-api --query "[?tags].{tag:tags[0], os:os, bytes:imageSize}" --output table
   ```

   - Look at: tens of megabytes for `linux`, thousands for `windows`.
   - Proves: the app is the same few kilobytes in both; everything else is the base.

5. **Call both.**

   ```powershell
   Invoke-RestMethod "$(azd env get-value API_URL)/"
   ```

   ```powershell
   Invoke-RestMethod "$(azd env get-value WINDOWS_API_URL)/"
   ```

   - Look at: the same version and the same answer; the site is `container-apps`, then
     `app-service-windows`.
   - Proves: a caller cannot tell which operating system answers.

6. **Compare the start.** Restart the Windows app and count the seconds until it is ready.

   ```powershell
   $rg = azd env get-value AZURE_RESOURCE_GROUP; $url = azd env get-value WINDOWS_API_URL
   ```

   ```powershell
   az webapp stop --name (azd env get-value WINDOWS_APP_NAME) --resource-group $rg
   ```

   ```powershell
   az webapp start --name (azd env get-value WINDOWS_APP_NAME) --resource-group $rg; Measure-Command { do { Start-Sleep 1; $r = $null; $r = Invoke-WebRequest "$url/readyz" -SkipHttpErrorCheck -ErrorAction SilentlyContinue } until ($r.StatusCode -eq 200) } | Select-Object TotalSeconds
   ```

   Then the Linux image on the laptop:

   ```powershell
   docker run -d --rm --name api -p 127.0.0.1:18473:8080 readings-api:0.1.0; Measure-Command { do { Start-Sleep -Milliseconds 100; $r = $null; $r = Invoke-WebRequest http://localhost:18473/readyz -SkipHttpErrorCheck -ErrorAction SilentlyContinue } until ($r.StatusCode -eq 200) } | Select-Object TotalSeconds; docker stop api
   ```

   - Look at: the order of magnitude, not the exact figures: these are two different platforms. A
     connection error or two while the container starts is normal.
   - Proves: what a platform must wait for when it adds or replaces a copy.

7. **Remove the Windows app and its plan** right after the session. `azd provision` creates what is
   asked for, but does not delete what no longer is.

   ```powershell
   az webapp delete --name (azd env get-value WINDOWS_APP_NAME) --resource-group $rg --keep-empty-plan
   ```

   ```powershell
   az appservice plan delete --name (azd env get-value WINDOWS_PLAN_NAME) --resource-group $rg --yes
   ```

   ```powershell
   azd env set WINDOWS_IMAGE_TAG ''
   ```

### When is a Windows container the right choice?

| The application | Choose |
|---|---|
| Is new, or runs on a runtime that exists on Linux (.NET, Java, Python, Node.js) | Linux |
| Uses .NET Framework and can be moved to current .NET with a reasonable effort | Linux, after the move |
| Uses .NET Framework, IIS modules, COM or Windows-only libraries, and cannot change now | Windows |
| Needs a graphical desktop | Neither: containers have none |
| Is going to be retired soon | Probably neither: leave it where it is |

### Talking points

- Windows containers are a real answer for an application that must leave its server without
  being rewritten: it gains a repeatable build, a registry and a rollback.
- They are patched by rebuilding on the new base image each month, like Linux ones, with much more
  to download.
- On Kubernetes, both kinds live in one cluster, on different nodes.

### References

- [Windows container base images](https://learn.microsoft.com/virtualization/windowscontainers/manage-containers/container-base-images)
- [Windows container version compatibility](https://learn.microsoft.com/virtualization/windowscontainers/deploy-containers/version-compatibility)
- [Containerize existing Windows applications](https://learn.microsoft.com/virtualization/windowscontainers/quick-start/lift-shift-to-containers)
- [Migrate .NET and Windows applications to AKS](https://learn.microsoft.com/azure/aks/migrate-legacy-dotnet-to-aks)
- [Image platforms in Azure Container Registry tasks](https://learn.microsoft.com/azure/container-registry/container-registry-tasks-overview)
