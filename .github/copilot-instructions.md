# Project rules

This repository teaches the foundations of containers to an enterprise architecture audience:
a short set of demos, run in Visual Studio Code and in Azure, that support a presentation.
The demos must stay small, readable on a projector, and runnable by someone new to containers.

## Audience and naming

- The repository is public and generic. Never name a customer, its applications, its people or
  its meetings, in files, commits, issues or pull requests. Write "a large utility" at most.
- The presentation itself is not stored here. Docs refer to its sections by topic
  (container basics, developer start, deployment, operations), never by slide content.
- Explain in simple terms. One concept per demo; say what to look at and why it matters.

## Structure

| Folder | Holds |
|---|---|
| `src/api/` | The sample HTTP API (a long-running **service**) |
| `src/worker/` | The sample batch worker (a run-to-completion **job**) |
| `tests/` | Unit tests for both |
| `scripts/` | Tooling (`check.ps1`, `build-images.ps1`) |
| `docs/` | The demo map and one runbook per demo (`docs/demos/NN-topic.md`) |
| `.devcontainer/`, `.vscode/` | The workstation as a container, and the recommended extensions |
| `compose.yaml` | The whole sample app on a laptop: API and worker |
| `infra/`, `azure.yaml` | Azure resources (Bicep, Azure Developer CLI); each Azure demo adds its module |

- One sample app for every demo. A new demo reuses `src/api` and `src/worker`; it adds a second
  app only when the concept needs one (the "existing app to migrate" demo).
- Each demo has a runbook with the four opening headers (Overview, Findings, Warnings, Details),
  then numbered steps: the command, what to look at, what it proves.

## Sample app

- **Python standard library only.** No third-party packages, so image builds need no package
  feed. Adding a dependency needs its own issue.
- Settings come from environment variables, read in one place per app (`config.py`), with
  defaults as named constants. No secrets in code, images, or Bicep outputs.
- The apps follow the habits the demos teach: stateless, configured by environment, logs to
  stdout with the standard `logging` levels (never `print`), health and readiness endpoints,
  clean shutdown on SIGTERM, a non-zero exit code when a job fails.
- **Grouped requests.** When an API takes several entities in one request, use that one request;
  never loop a single-entity call over a list. The worker reads all readings in one call.

## Containers

- Runbooks say "Docker Engine or Podman", never a specific desktop product.
- Images are tagged with a version and the 7-character commit hash (`scripts/build-images.ps1`);
  never rely on `latest`. Every commit hash a person reads is the short one; the full hash goes
  only in the image label `org.opencontainers.image.revision`.
- Small, supported base images; run as a non-root user; one process per container.
- Each app's `Dockerfile` and `.dockerignore` sit in its folder, which is the build context
  (`docker build src/api`). The image carries the code and its version; every other setting is
  given at run time.
- Files are checked out with LF line endings (`.gitattributes`), so a Linux container reads them
  the same from any workstation; only `*.ps1` keeps CRLF.
- Linux containers are the default. Windows containers appear only in the Linux vs Windows demo.

## Azure

- Infrastructure is Bicep, deployed with the Azure Developer CLI. Validate with
  `azd provision --preview`; a real deployment is a deliberate step by the repository owner.
- Managed identity for registry pulls and service-to-service access; no admin keys or passwords.
- Check Microsoft Learn before stating what an Azure service supports, and link the page.

## Checks

Run before every pull request (PowerShell):

```powershell
./scripts/check.ps1
```

It creates the Python environment if needed (`.venv` on Windows, `.venv-linux` or `.venv-darwin`
elsewhere, so a folder shared with a dev container keeps both), compiles the sources and runs the
unit tests. Then run the apps
(see the README) and the runbook steps the change touches, and say in the pull request what was
run and what was seen.

## Workflow

- Every change starts with an issue, lives on its own branch, and reaches `main` through a pull
  request that closes the issue. Each demo is one issue, one branch, one pull request.
- Stage files one by one. One commit per concern.
- Update the README table, the demo map and this file in the same change when a demo, a
  setting or a convention changes.
