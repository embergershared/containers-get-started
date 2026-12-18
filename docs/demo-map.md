# Demo map

## Overview

Each concept of the presentation has one demo. All demos reuse the same sample app, but
demo 6, which needs an older one to change.

| # | Demo | Concepts | Presentation section | Runs on | Issue | Status |
|---|---|---|---|---|---|---|
| 1 | [Image and container](demos/Slide_06/01-image-and-container.md) | Image, container, layers, isolated process | Container basics | Laptop | [#4](https://github.com/embergershared/containers-get-started/issues/4) | Ready |
| 2 | [Dockerfile](demos/Slide_06/02-dockerfile.md) | Dockerfile, build cache, base image, non-root | Container basics | Laptop | [#5](https://github.com/embergershared/containers-get-started/issues/5) | Ready |
| 3 | [Tagging and registry](demos/Slide_06/03-tagging-and-registry.md) | Tags, digests, build and tag, push to Azure Container Registry from the command line | Container basics | Laptop, Azure | [#6](https://github.com/embergershared/containers-get-started/issues/6), [#21](https://github.com/embergershared/containers-get-started/issues/21), [#47](https://github.com/embergershared/containers-get-started/issues/47), [#49](https://github.com/embergershared/containers-get-started/issues/49) | Ready |
| 4 | [Compose](demos/Slide_06/04-compose.md) | Multi-container app on a laptop | Container basics | Laptop | [#7](https://github.com/embergershared/containers-get-started/issues/7) | Ready |
| 5 | [A ready workstation in VS Code](demos/Slide_11/05-workstation-vscode.md) | Dev Container, Container Tools | Developer start | Laptop | [#3](https://github.com/embergershared/containers-get-started/issues/3) | Container tested; VS Code UI not verified |
| 6 | [Containerize an existing app](demos/Slide_11/06-containerize-existing-app.md) | Settings, logs, data, health and stop; a reusable checklist | Developer start, deployment | Laptop | [#11](https://github.com/embergershared/containers-get-started/issues/11) | Ready |
| 7 | [Service and job on Azure Container Apps](demos/Slide_15/07-service-and-job.md) | Service vs job, ingress, probes, schedules, managed identity | Architecture, deployment | Azure | [#8](https://github.com/embergershared/containers-get-started/issues/8) | Ready |
| 8 | [Orchestration](demos/Slide_15/08-orchestration.md) | Scale, heal, revisions, traffic split, rollback | Container basics, operations | Azure | [#9](https://github.com/embergershared/containers-get-started/issues/9) | Ready |
| 9 | [CI/CD for containers](demos/Slide_15/09-cicd.md) | Build once, tag, scan, push, deploy, promote | Deployment, operations | GitHub, Azure | [#12](https://github.com/embergershared/containers-get-started/issues/12) | Ready |
| 10 | [Linux and Windows containers (optional)](demos/Slide_15/10-linux-and-windows.md) | Base OS choice, where each runs | Deployment | Azure | [#10](https://github.com/embergershared/containers-get-started/issues/10) | Ready |
| 11 | [The sample app on Azure Kubernetes Service](demos/Slide_15/11-kubernetes-aks.md) | Deployment, Service, Job, CronJob, scale, self-healing, rolling update, rollback | Architecture, deployment, operations | Azure | [#22](https://github.com/embergershared/containers-get-started/issues/22) | Ready |

## Findings

- **One app is enough.** An API (a service that keeps answering) and a worker (a job that runs
  and exits) cover every concept; the audience learns the app once.
- **The laptop comes first.** Demos 1 to 6 need only VS Code and a container engine, so the
  vocabulary is in place before any cloud resource appears.
- **When containers are a good fit** is answered across the demos rather than in one: portable
  and repeatable (1 to 3), several parts that run together (4), scaling and healing (7, 8, 11), an
  existing app that must move without a rewrite (6).

## Warnings

- **Windows containers are cloud-only here.** A Linux container engine cannot run them, so
  demo 10 builds and runs its Windows image in Azure. That demo lists which Azure
  services run Windows containers.
- **Azure demos create billable resources.** Preview first (`azd provision --preview`), deploy
  on purpose, and remove the resources after the session ([clean-up.md](clean-up.md)).
- **Demo 11 is numbered last but fits after demo 8:** it shows the same app on Kubernetes once
  Container Apps has been seen.
- **Status is "Planned" until a demo's pull request merges.**

## Details

- The sample app: [src/api](../src/api) and [src/worker](../src/worker) (demo 6:
  [src/workorders_before](../src/workorders_before), [src/workorders_after](../src/workorders_after)); how to run it is in
  [getting-started.md](getting-started.md).
- Runbooks: one per demo in [docs/demos](demos), added by each demo's pull request.
- The plan as issues: [umbrella #2](https://github.com/embergershared/containers-get-started/issues/2).

### Concept to demo

| Concept | Demo |
|---|---|
| Image | 1, 2 |
| Container | 1 |
| Dockerfile | 2 |
| Compose | 4 |
| Registry | 3 |
| Azure Container Registry | 3, then used by 7 and 11 |
| Azure Container Apps | 7, 8 |
| Azure Kubernetes Service | 11 |
| Tagging | 3, 9 |
| Orchestration | 7, 8, 11 |
| Service vs job | 7 |
| Linux vs Windows containers | 10 |
| Developing with containers | 2, 4, 5 |
| Migrating an existing app | 6 |
| CI/CD specifics | 9 |
