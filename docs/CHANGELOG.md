# Changelog

What changed for users of containers-get-started, newest first. Each merged PR adds its line under
**Unreleased** (with its issue number); a release moves them under a dated version.
Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## Unreleased

### Changed
- Demos: numbered as on slide 15: CI/CD for containers is now demo 9 (`09-cicd.md`) and Linux and Windows containers demo 10 (`10-linux-and-windows.md`), marked optional; the README, the demo map (its concept-to-demo table included), the other runbooks, the workflow and the Bicep comments follow (#69).
- Demos: demo 5 opens with when to use local VS Code or the dev container (Microsoft Learn's guidance and what differs) and ends by reopening the folder locally; every other demo (1 to 4, 6 to 11) runs in local VS Code only, since the dev container's terminal is bash and its Docker engine a separate one (#67).
- Demos: the runbooks of demos 1 to 4 moved from `docs/demos/Slide_6/` to `docs/demos/Slide_06/`, so the slide folders sort in slide order; the links point to the new folder (#63).
- Demos: the runbooks of demos 7 to 11 (Azure) moved to `docs/demos/Slide_15/`; the README, the demo map, the CI/CD page and the workflow comment point to the new paths (#60).
- Demos: numbered as in the deck: containerize an existing application is now demo 6, and service and job, orchestration, Linux and Windows are demos 7, 8 and 9 (`07-`, `08-`, `09-` runbooks); the runbooks of demos 5 and 6 moved to `docs/demos/Slide_11/`, and every link and "demo N" mention follows (#57).
- Demos: the runbooks of demos 1 to 4 (container basics) moved to `docs/demos/Slide_6/`; the README, the demo map and the runbooks that link to them point to the new paths (#55).
- Demo 3: the tag and push steps type `docker.exe`, the Docker CLI that `az acr login` signs in, so the push no longer fails with `authentication required` where `docker` in PowerShell is Docker Engine in WSL (#52).
- Demo 3 was run in Azure: the runbook says what was seen, warns that pushing `0.1.0` moves the tag the demo 11 cluster runs, and says to type `docker.exe` where `docker` in PowerShell is Docker Engine in WSL (#49).
- Demo 3: the runbook builds and tags the API image, signs in with `az login` and `az acr login`, and pushes it to the Azure container registry `acruse2s3ctrg3z`, all from the command line; the local registry and the azd, build-in-the-registry, lock and roles steps are removed (#47).
- Demos: on the laptop the API is published on `localhost:18473` instead of 8080, so it no longer clashes with another program (#46).
- Demos: the laptop demos start with image and container (1), Dockerfile (2), tagging and registry (3) and Compose (4); the VS Code workstation comes fifth (#45).

### Fixed
- Checks: `check.ps1` recreates a Python environment whose Python no longer runs, such as a `.venv-linux` made in WSL and then used in the dev container, instead of failing with `Program 'python' failed to run` (#65).
- Demo 5: the dev container uses Docker CE instead of Moby, whose packages are unavailable on Debian Trixie (#43).

### Security
- The API and worker images no longer contain the tools that manage users (`passwd`, `login`, `login.defs`, `adduser`), needed only while the image is built and flagged by the scan (#37).
- The API and worker images include Debian's security fixes that the Python image does not have yet, as published on a date set in the Dockerfiles (#12).
- The API and worker images no longer contain `pip`, which the app never used and which carried known flaws (#12).

### Added
- Docs: `docs/clean-up.md` lists what each demo leaves on the laptop, in GitHub and in Azure, and the commands that remove it, in the order to follow (#71).
- The dev container installs uv from a hash-locked list, and `.github/mcp.json` declares the markitdown MCP server, so Copilot CLI can use it in the container (#59).
- The dev container has the Azure CLI, so demo 3's `az login`, `az acr login` and push run in it (#51).
- Demo 11: the copies of the API are spread evenly over the nodes of the cluster, by a rule in `infra/kubernetes/api.yaml` that the runbook explains (#41).
- Demo 10 was run in Azure from end to end, rollback included; its runbook gives the timings and what to expect (#39).
- Demo 10, CI/CD for containers: a workflow builds, tests and scans the images on every PR; on `main` it can push those same images, deploy them without traffic and promote them, signing in to Azure without a password (off until `CONTAINERS_DEPLOY_ENABLED` is `true`); and its runbook (#12).
- Demo 8, Linux and Windows containers: the API on a Windows base image (`Dockerfile.windows`), run on App Service when `WINDOWS_IMAGE_TAG` is set (off by default, billable), and a runbook that compares the two and says where each runs in Azure (#10).
- Demo 7, orchestration: a runbook that scales the deployed API with load and to zero, restarts it, rolls out a version, splits the traffic and rolls back (#9).
- Demo 9, containerize an existing application: a small work orders app before and after its settings, logs, data, health and stop are made ready for containers, its runbook, and a 12-question checklist to reuse (#11).
- CI runs the unit tests on every PR and push to `main` (job *Python unit tests (standard library)*), so `CI result` fails when a test fails (#29).
- Naming: the container registry prefix is `acr` instead of `cr`, as in the starter template. A registry can't be renamed: an existing deployment gets a new registry on its next `azd provision`; copy the images with `az acr import`, then delete the old registry by hand (#31).
- The Azure resources follow `embergershared/azd-private-starter-template`: its naming (`<type>-<tenant-code>-<location-code>-<subscription-code>-<environment>`), common tags and modules for the registry, the Container Apps environment, the managed identity and monitoring, in one resource group of their own. Demos 4, 6 and 11 were deployed and checked in a subscription; `docs/getting-started.md` has a "Deploy to Azure" section (#27).
- Demo 11, the sample app on Azure Kubernetes Service: a cluster in Bicep (off by default, pulling from the registry with its identity), manifests for a Deployment, a Service, a Job and a CronJob, `scripts/deploy-kubernetes.ps1`, and a runbook that scales, heals, rolls out and rolls back. (#22).
- Demo 6, service and job on Azure Container Apps: the API as a container app (HTTPS ingress, probes, 1 to 3 replicas) and the worker as a manual and a scheduled job, in Bicep, pulling from the registry with a managed identity; and its runbook. (#8).
- Demo 4 shows Azure Container Registry: sign in without a password, push, build in the registry (`scripts/build-images.ps1 -CloudRegistry`), list tags and digests, lock a release tag, see who can pull. (#21).
- Demo 5, Compose: `compose.yaml` starts the API and runs the worker once the API is healthy, and its runbook (#7).
- Demo 4, tagging and registry: `scripts/build-images.ps1` tags each image with a version and the short commit hash, the runbook pushes to a local registry and pulls by digest, and Bicep defines an Azure container registry (not deployed yet) (#6).
- Demo 3, Dockerfile: a Dockerfile for the API and one for the worker (small base image, non-root user, cached layers), and its runbook (#5).
- Demo 2, image and container: a runbook that pulls a public image, runs it, looks inside and removes it (#4).
- Demo 1, a ready workstation in VS Code: a dev container with Python, a container engine and PowerShell, the recommended extensions, and its runbook; the checks keep one Python environment per operating system. Implemented, not verified in VS Code (#3).
- Repository brought in line with [embergershared/repo-template](https://github.com/embergershared/repo-template): shared rules, CI, PR rules, issue forms and docs; workflows named after the project (#14).
