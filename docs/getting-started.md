# Getting started

## Overview

How to run the checks and the sample app on a workstation: the API (a **service**) and the
worker (a **job**). Every command runs in PowerShell, from the repository root.

| Step | Command | Result |
|---|---|---|
| Checks | `./scripts/check.ps1` | Python environment created if needed, sources compiled, unit tests passed |
| Images | `./scripts/build-images.ps1 -Version 0.1.0` | Both images built, each tagged with the version and the commit |
| Containers | `docker compose up --build` | The API answers on <http://localhost:8080/>, the worker runs once |
| API | `python -m api` | The API answers on <http://localhost:8080/> |
| Worker | `python -m worker` | The worker reads the API once and exits `0` |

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
  interpreter is `./.venv-linux/bin/python` instead of `./.venv/Scripts/python.exe`.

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

PowerShell, from the repository root. Starts the API on `http://localhost:8080` and runs the
worker once; `docker compose down` removes both.

```powershell
docker compose up --build
```

### Run the sample app from source

PowerShell, first terminal (the API):

```powershell
$env:PYTHONPATH = "$PWD/src"; ./.venv/Scripts/python.exe -m api
```

PowerShell, second terminal (the worker, then the API's endpoints):

```powershell
$env:PYTHONPATH = "$PWD/src"; $env:API_URL = "http://localhost:8080"; ./.venv/Scripts/python.exe -m worker
```

```powershell
Invoke-RestMethod http://localhost:8080/
```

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
