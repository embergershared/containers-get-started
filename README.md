# containers-get-started

## Overview

Documentation and demos to get started with the foundational concepts of containerized
applications and operations. The demos run in Visual Studio Code and in Azure, and support a
presentation given to enterprise architecture teams.

| Part | What it is | Where | Status |
|---|---|---|---|
| Sample API | A small HTTP API: a long-running **service** | [src/api](src/api) | Ready |
| Sample worker | A batch task that reads the API and exits: a **job** | [src/worker](src/worker) | Ready |
| Work orders app | The app of demo 6, **before** and **after** it is made ready for containers | [before](src/workorders_before), [after](src/workorders_after) | Ready |
| Checks | Compile and unit tests, one command | [scripts/check.ps1](scripts/check.ps1) | Ready |
| Demo 1 | Image and container | [Runbook](docs/demos/Slide_06/01-image-and-container.md) | Ready |
| Demo 2 | Dockerfile | [Runbook](docs/demos/Slide_06/02-dockerfile.md) | Ready |
| Demo 3 | Tagging and registry: build, tag and push to Azure Container Registry | [Runbook](docs/demos/Slide_06/03-tagging-and-registry.md) | Ready on the laptop and in Azure |
| Demo 4 | Compose | [Runbook](docs/demos/Slide_06/04-compose.md) | Ready |
| Demo 5 | A ready workstation in VS Code | [Runbook](docs/demos/Slide_11/05-workstation-vscode.md) | Container tested; VS Code UI not verified |
| Demo 6 | Containerize an existing application | [Runbook](docs/demos/Slide_11/06-containerize-existing-app.md) | Ready |
| Demo 7 | Service and job on Azure Container Apps | [Runbook](docs/demos/Slide_15/07-service-and-job.md) | Ready |
| Demo 8 | Orchestration | [Runbook](docs/demos/Slide_15/08-orchestration.md) | Ready |
| Demo 9 | CI/CD for containers | [Runbook](docs/demos/Slide_15/09-cicd.md) | Ready |
| Demo 10 | Linux and Windows containers (optional) | [Runbook](docs/demos/Slide_15/10-linux-and-windows.md) | Ready |
| Demo 11 | The sample app on Azure Kubernetes Service | [Runbook](docs/demos/Slide_15/11-kubernetes-aks.md) | Ready |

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

### Quick start

PowerShell, from the repository root (Python 3.13): run the checks, then start the API.

```powershell
./scripts/check.ps1
```

```powershell
$env:PYTHONPATH = "$PWD/src"; $env:PORT = "18473"; ./.venv/Scripts/python.exe -m api
```

Then open <http://localhost:18473/>. Running the worker, the settings and the endpoints are in
[docs/getting-started.md](docs/getting-started.md).

### Contents

**Use it**

| Page | What it covers |
|---|---|
| [docs/getting-started.md](docs/getting-started.md) | **Start here:** run the checks and the sample app, settings, endpoints |
| [docs/demo-map.md](docs/demo-map.md) | Every concept, the demo that shows it, and its issue |
| [docs/clean-up.md](docs/clean-up.md) | Remove what the demos leave on the laptop, in GitHub and in Azure |
| [docs/SUPPORT.md](docs/SUPPORT.md) | Questions, bugs, and what support to expect |
| [docs/CHANGELOG.md](docs/CHANGELOG.md) | Changes |

**Contribute**

Every change starts with an issue, gets its own `<type>/<issue>-<slug>` branch, and reaches
`main` only through a PR that closes the issue.

| Page | What it covers |
|---|---|
| [docs/CONTRIBUTING.md](docs/CONTRIBUTING.md), [docs/CODE_OF_CONDUCT.md](docs/CODE_OF_CONDUCT.md) | How to contribute |
| [.github/copilot-instructions.md](.github/copilot-instructions.md) | The full rules, for people and AI coding assistants |
| [docs/ci-cd.md](docs/ci-cd.md) | CI/CD workflows, public logs, ruleset, security settings, repository variables |
| [docs/supply-chain.md](docs/supply-chain.md) | Package feeds, age gate, lock files |
| [docs/database.md](docs/database.md) | Database migrations, backups, rollback |
| [docs/decisions/](docs/decisions/) | Decision records |
| [docs/SECURITY.md](docs/SECURITY.md) | Reporting a vulnerability |

## License

[MIT](LICENSE)

> [!NOTE]
> This is a personal project, shared as is to help others. It is not an official Microsoft
> product and is not supported by Microsoft. Review and test it before using any part of it
> in your environment. See [docs/SUPPORT.md](docs/SUPPORT.md).
