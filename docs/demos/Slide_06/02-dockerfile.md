# Demo 2: Dockerfile

## Overview

| Item | Value |
|---|---|
| Concepts | Dockerfile, build, layers and the build cache, base image, non-root user, runtime settings |
| Presentation section | Container basics |
| Runs on | Laptop |
| Needs | Docker Engine or Podman (with Podman, type `podman` for `docker`) |
| Files | [src/api/Dockerfile](../../../src/api/Dockerfile), [src/worker/Dockerfile](../../../src/worker/Dockerfile), a `.dockerignore` next to each |
| Time | 15 minutes |

| Image | Size | Base | Runs as | Starts with |
|---|---|---|---|---|
| `readings-api:0.1.0` | 218 MB | `python:3.13-slim` | `app` (uid 10001) | `python -m api`, listens on 8080 |
| `readings-worker:0.1.0` | 218 MB | `python:3.13-slim` | `app` (uid 10001) | `python -m worker`, runs once and exits |

## Findings

- **A Dockerfile is a short text recipe.** Seven steps for the API: base image, security
  fixes, user, Python settings, code, version stamp, start command. It lives in Git next to the code it packages.
- **Order makes builds fast.** What changes least comes first. After a one-line code change,
  the user and folder layers were reused from the cache and only the copy of the code was
  rebuilt.
- **The app adds almost nothing to the base.** The code layer is 28.7 kB on a 218 MB image;
  the base image choice decides the size, and its patching decides the security.
- **What the app does not use is removed:** `pip`, and the tools that manage users once `app`
  exists. Less in the image means fewer flaws to fix (demo 10 scans for them).
- **One image, any environment.** The image carries the code and its version; the port, the
  site name and the API address are given when the container starts.
- **The app honours the stop signal.** `docker stop` returned in 1.0 second with the log
  lines "Received SIGTERM, shutting down." and "Stopped."

## Warnings

- **The base image comes from Docker Hub,** which limits anonymous downloads. In an
  enterprise, pull it through the company registry (demo 3 names the options).
- **Sizes are those seen on 2026-12-15** and move with the base image. About 40 MB come from the
  security fixes: a replaced file stays in the layer below. They go once the base image has them.
- **No health check in the Dockerfile on purpose.** Orchestrators ignore the Dockerfile's
  `HEALTHCHECK` and use their own probes on `/healthz` and `/readyz` (demos 4 and 7).

## Details

All commands: PowerShell (workstation) from the repository root, in local VS Code, not in the
dev container (demo 5, Overview).

### Steps

1. **Read the recipe.** Open `src/api/Dockerfile`.
   - Look at: the seven numbered comments; `FROM` (the base), `COPY` (the code), `USER`, `CMD`.
   - Proves: everything the app needs to run is written down and versioned.

2. **Build the image.**

   ```powershell
   docker build -t readings-api:0.1.0 --build-arg APP_VERSION=0.1.0 src/api
   ```

   - Look at: one output step per instruction; the last line names the image and its tag.
   - Proves: the build turns the folder `src/api` and the recipe into an image.

3. **Build it again.** Same command.
   - Look at: every step says `CACHED`; it takes about a second.
   - Proves: unchanged layers are not rebuilt.

4. **Change one line of code and build a new version.** Edit a `kwh` value in
   `src/api/data.py`, then:

   ```powershell
   docker build -t readings-api:0.1.1 --build-arg APP_VERSION=0.1.1 src/api
   ```

   - Look at: `RUN useradd` and `WORKDIR` are `CACHED`; `COPY . api/` runs again.
   - Proves: only the changed layer and those after it are rebuilt, and later only they
     travel to the registry. Undo the edit afterwards (`git checkout -- src/api/data.py`).

5. **Run the API with its settings.**

   ```powershell
   docker network create demo-net
   ```

   ```powershell
   docker run -d --rm --name api --network demo-net -p 127.0.0.1:18473:8080 -e SITE_NAME=laptop readings-api:0.1.0
   ```

   ```powershell
   Invoke-RestMethod http://localhost:18473/
   ```

   - Look at: `version` is `0.1.0` (from the build), `site` is `laptop` (from `-e`), `host`
     is the container's id.
   - Proves: the version belongs to the image; the settings belong to where it runs. The app
     listens on 8080 inside the container; `-p` publishes it on port 18473 of the laptop, so
     it does not clash with another program already using 8080 (VS Code's port forwarding
     often does).

6. **Check who runs the app.**

   ```powershell
   docker exec api id -un
   ```

   - Look at: `app`, not `root`.
   - Proves: the process has no administrator rights inside the container.

7. **Build and run the worker.**

   ```powershell
   docker build -t readings-worker:0.1.0 src/worker
   ```

   ```powershell
   docker run --rm --network demo-net -e API_URL=http://api:8080 readings-worker:0.1.0; "exit code: $LASTEXITCODE"
   ```

   - Look at: the summary line (5 meters, 54.0 kWh), then `exit code: 0`. Run it again
     without `-e API_URL=...`: an error line and `exit code: 1`.
   - Proves: a job is a container that ends, and its exit code is its result. It found the
     API by the container's name, `api`, on the shared network.

8. **Stop the API and watch it shut down.**

   ```powershell
   docker logs -f api
   ```

   In a second terminal:

   ```powershell
   docker stop api
   ```

   ```powershell
   docker network rm demo-net
   ```

   - Look at: the log ends with "Received SIGTERM, shutting down." then "Stopped."; the stop
     returns in about a second.
   - Proves: the app finishes its work when the platform asks it to stop. An app that ignores
     the signal is killed after 10 seconds.

9. **Look at what was built.**

   ```powershell
   docker image history readings-api:0.1.0
   ```

   - Look at: our instructions on top (the code is 28.7 kB), the base image's layers below.
   - Proves: an app image is a thin slice on a shared base.

### Talking points

- `.dockerignore` keeps files out of the image, as `.gitignore` does for Git.
- In VS Code, *Containers: Add Docker Files to Workspace* scaffolds a Dockerfile for an
  existing project; demo 6 uses it.
- A compiled language adds one idea, the multi-stage build: one stage with the SDK builds
  the app, a second small stage only runs it. The sample app has nothing to compile.

### References

- [Dockerfile reference](https://docs.docker.com/reference/dockerfile/)
- [Create a container app with VS Code](https://learn.microsoft.com/visualstudio/docker/tutorials/docker-tutorial)
