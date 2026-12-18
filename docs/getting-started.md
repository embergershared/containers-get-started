# Getting started

## Overview

How to run the checks and the sample app on a workstation: the API (a **service**) and the
worker (a **job**). Every command runs in PowerShell, from the repository root.

| Step | Command | Result |
|---|---|---|
| Checks | `./scripts/check.ps1` | Python environment created if needed, sources compiled, unit tests passed |
| Images | `./scripts/build-images.ps1 -Version 0.1.0` | Both images built, each tagged with the version and the commit |
| Containers | `docker compose up --build` | The API answers on <http://localhost:18473/>, the worker runs once |
| API | `python -m api` | The API answers on <http://localhost:18473/> |
| Worker | `python -m worker` | The worker reads the API once and exits `0` |
| Azure | `azd provision` | The demos' Azure resources, in their own resource group (see [Deploy to Azure](#deploy-to-azure)) |

## Findings

- **No package to install.** The sample app uses the Python standard library only, so the
  checks need no package feed.
- **Everything is set by environment variables,** as it will be in a container (see
  [Settings](#settings)).

## Warnings

- **Python 3.13** (the version in [.python-version](../.python-version)) is the tested version;
  `check.ps1` creates the Python environment with the `python` on the `PATH`.
- **One Python environment per operating system:** `.venv` on Windows, `.venv-linux` or
  `.venv-darwin` elsewhere, so a folder shared with a dev container keeps both. On Linux the
  interpreter is `./.venv-linux/bin/python` instead of `./.venv/Scripts/python.exe`. An
  environment whose Python no longer runs (made by another Linux, such as WSL, or another Python
  version) is recreated by `check.ps1`, which says so.

## Details

### Run the checks

PowerShell, from the repository root:

```powershell
./scripts/check.ps1
```

### Build the images

PowerShell, from the repository root. Needs Docker Engine or Podman (`-Engine podman`).

```powershell
./scripts/build-images.ps1 -Version 0.1.0
```

Each image gets two tags, the version and the 7-character commit hash.

### Run the sample app in containers

PowerShell, from the repository root. Starts the API on `http://localhost:18473` and runs the
worker once; `docker compose down` removes both ([clean-up.md](clean-up.md) has the rest).

```powershell
docker compose up --build
```

### Run the sample app from source

PowerShell, first terminal (the API):

```powershell
$env:PYTHONPATH = "$PWD/src"; $env:PORT = "18473"; ./.venv/Scripts/python.exe -m api
```

PowerShell, second terminal (the worker, then the API's endpoints):

```powershell
$env:PYTHONPATH = "$PWD/src"; $env:API_URL = "http://localhost:18473"; ./.venv/Scripts/python.exe -m worker
```

```powershell
Invoke-RestMethod http://localhost:18473/
```

### Deploy to Azure

Only the Azure demos (4, 6, 7, 8, 10 and 11) need this. It creates billable resources in one resource
group of its own; remove them with `azd down`, in the order [clean-up.md](clean-up.md) gives.

Run in PowerShell (workstation), from the repository folder.

1. Sign in, with the Azure CLI and the Azure Developer CLI, on the same subscription:

   ```powershell
   az login
   ```

   ```powershell
   azd auth login
   ```

2. Give your tenant its short code for resource names. The file is local and gitignored, because
   it identifies a real tenant; add one entry keyed by your tenant ID (`az account show --query tenantId`):

   ```powershell
   Copy-Item infra/core/tenant-codes.example.json infra/core/tenant-codes.json
   ```

3. Create an azd environment. Keep its name to 6 characters or fewer (container app names are
   limited to 32):

   ```powershell
   azd env new <name> --subscription <subscription-id> --location eastus2
   ```

4. Set what the names and tags need (`azd provision` does it on its own before each run, the
   preview does not), then preview and deploy:

   ```powershell
   ./scripts/set-deployment-tags.ps1
   ```

   ```powershell
   azd provision --preview
   ```

   ```powershell
   azd provision
   ```

| What | Value |
|---|---|
| Names | `<type>-<tenant-code>-<location-code>-<subscription-code>-<environment>`, built in [infra/core/naming.bicep](../infra/core/naming.bicep) |
| Tags | repository, environment, profile, `managed-by`, creation and last-update time, from [infra/core/tags.bicep](../infra/core/tags.bicep) |
| Set before each provision | `AZURE_REPOSITORY`, `AZURE_SUBSCRIPTION_CODE`, `AZURE_CREATED_ON`, `AZURE_LAST_UPDATED_ON`, by [scripts/set-deployment-tags.ps1](../scripts/set-deployment-tags.ps1) |
| Always deployed | Resource group, Log Analytics workspace, Application Insights, the pull identity, the container registry |
| `azd env set IMAGE_TAG 0.1.0` | Adds the Container Apps environment, the API and the two jobs (demo 7) |
| `azd env set DEPLOY_AKS true` | Adds the Kubernetes cluster (demo 11). While it is stopped, set this to `false` before `azd provision`: Azure refuses changes to a stopped cluster, and `false` does not delete it |
| `azd env set WINDOWS_IMAGE_TAG <tag>` | Adds an App Service plan and the API as a Windows container (demo 10) |
| `azd env set WINDOWS_LOCATION <region>` | Puts that plan in another region, when yours has no quota for it |
| `azd env set GITHUB_SUBJECT_PREFIX <prefix>` | Adds the identity the GitHub workflow deploys with (demo 9) |

The conventions and the shared modules come from
[embergershared/azd-private-starter-template](https://github.com/embergershared/azd-private-starter-template).

### Settings

| App | Variable | Default | Meaning |
|---|---|---|---|
| API | `PORT` | `8080` | Port the API listens on |
| API | `APP_VERSION` | `dev` | Version shown by `GET /` |
| API | `SITE_NAME` | `local` | Where this copy runs, shown by `GET /` |
| Worker | `API_URL` | none (required) | Base address of the API |
| Worker | `TIMEOUT_SECONDS` | `10` | How long the worker waits for the API |
| Both | `LOG_LEVEL` | `INFO` | `DEBUG`, `INFO`, `WARNING` or `ERROR` |

### API endpoints

| Endpoint | Returns |
|---|---|
| `GET /` | Service name, version, site and host name |
| `GET /api/readings` | All sample meter readings |
| `GET /healthz` | Liveness: the process is up |
| `GET /readyz` | Readiness: `200` when accepting traffic, `503` while stopping |
