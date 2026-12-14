# containers-get-started

Documentation and demos to get started with the foundational concepts of containerized
applications and operations. The demos run in Visual Studio Code and in Azure, and support a
presentation given to enterprise architecture teams.

## Overview

| Part | What it is | Where | Status |
|---|---|---|---|
| Sample API | A small HTTP API: a long-running **service** | [src/api](src/api) | Ready |
| Sample worker | A batch task that reads the API and exits: a **job** | [src/worker](src/worker) | Ready |
| Checks | Compile and unit tests, one command | [scripts/check.ps1](scripts/check.ps1) | Ready |
| Demo 1 | A ready workstation in VS Code | [Runbook](docs/demos/01-workstation-vscode.md) | Implemented, not verified in VS Code |
| Demo 2 | Image and container | [Runbook](docs/demos/02-image-and-container.md) | Ready |
| Demo 3 | Dockerfile | [Runbook](docs/demos/03-dockerfile.md) | Ready |
| Demo 4 | Tagging and registry | [Runbook](docs/demos/04-tagging-and-registry.md) | Ready on the laptop; Azure steps not verified |
| Demo 5 | Compose | [Runbook](docs/demos/05-compose.md) | Ready |
| Demos 6 to 10 | Service and job, orchestration, Linux and Windows, migration, CI/CD | [Demo map](docs/demo-map.md) | Planned |

## Findings

- **One small app carries every demo.** The API and the worker show the two shapes of
  containerized work: a service that keeps answering, and a job that runs to completion.
- **The app has no dependencies.** It uses the Python standard library only, so builds are
  fast and need no package feed.
- **The app already behaves like a container app.** Settings from environment variables, logs
  to stdout, health and readiness endpoints, clean shutdown, exit codes that mean something.

## Warnings

- **Not every demo is written yet.** Each demo arrives through its own issue and pull request;
  the table above shows which are ready.
- **This is teaching material, not a production template.** The API serves fixed sample data
  and has no authentication.

## Details

- [Demo map](docs/demo-map.md): every concept, the demo that shows it, and its issue.
- [Project rules](.github/copilot-instructions.md): structure and conventions.

### Run the checks

PowerShell, from the repository root. Needs Python 3.12 or later.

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

On Linux and macOS the checks create `.venv-linux` or `.venv-darwin` instead (one environment
per operating system, so a folder shared with a dev container keeps both); the interpreter is
then `./.venv-linux/bin/python`.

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
