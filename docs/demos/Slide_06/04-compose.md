# Demo 4: Compose

## Overview

| Item | Value |
|---|---|
| Concepts | A multi-container app described in one file; service names, settings, health, start order |
| Presentation section | Container basics, developer start |
| Runs on | Laptop |
| Needs | Docker Engine with the Compose plugin, or Podman with `podman compose` |
| Files | [compose.yaml](../../../compose.yaml) |
| Time | 10 minutes |

| Service | Kind | Image | After `docker compose up` |
|---|---|---|---|
| `api` | Service: keeps running | `readings-api:dev` | Up (healthy), on `http://localhost:18473` |
| `worker` | Job: runs once | `readings-worker:dev` | Exited (0) after logging its summary |

## Findings

- **One file, one command.** `compose.yaml` replaces the `docker network`, `docker build` and
  `docker run` commands of demo 2; `docker compose up --build` started the whole app.
- **Services find each other by name.** The worker's only setting is `API_URL=http://api:8080`;
  `api` is the service's name in the file, made a host name by Compose.
- **Start order follows health, not time.** The worker started only after the API's
  `/readyz` answered: the output shows `api Healthy` before `worker Started`.
- **The two shapes are already visible.** After `up`, the API is "Up (healthy)" and the worker
  is "Exited (0)": a service and a job, before any cloud platform is involved.

## Warnings

- **Compose is for a laptop or a single server.** It does not spread containers over several
  machines, replace failed ones, or roll out versions; that is the orchestrator's work
  (demos 7 and 8).
- **Port 18473 must be free** on the laptop. Stop the API of demo 2 first.
- **Podman was not tried.** The file uses only standard Compose settings, but it was run with
  Docker Engine 29.9.3 and Compose 5.7.0 only.

## Details

All commands: PowerShell (workstation) from the repository root, in local VS Code, not in the
dev container (demo 5, Overview).

### Steps

1. **Read the file.** Open `compose.yaml`.
   - Look at: two services; for each, how to build it, its settings, and for the API its
     port and health check; `depends_on` on the worker.
   - Proves: the app's shape is described, not typed command by command.

2. **Start everything.**

   ```powershell
   docker compose up --build
   ```

   - Look at: both images are built; the API starts and becomes "Healthy"; then the worker
     starts, logs "Summary: 5 meters, 54.0 kWh in total" and exits with code 0. The API keeps
     logging. Leave it running and open a second terminal.
   - Proves: one command builds and runs the app, in the right order.

3. **Look at the state.**

   ```powershell
   docker compose ps -a
   ```

   - Look at: `api` is "Up (healthy)"; `worker` is "Exited (0)".
   - Proves: a service stays, a job ends, and the exit code tells whether it worked.

4. **Call the API.**

   ```powershell
   Invoke-RestMethod http://localhost:18473/
   ```

   - Look at: `site` is `compose`, the setting written in the file.
   - Proves: the file carries the environment's settings; the image is unchanged.

5. **Run the job again.**

   ```powershell
   docker compose run --rm worker
   ```

   - Look at: a new container, the same summary, then it is gone.
   - Proves: a job is run on demand (or on a schedule, in demo 7), each time in a fresh
     container.

6. **Break it on purpose.** Stop the API, then run the job.

   ```powershell
   docker compose stop api
   ```

   ```powershell
   docker compose run --rm --no-deps worker; "exit code: $LASTEXITCODE"
   ```

   - Look at: "Job failed", then `exit code: 1`.
   - Proves: the job reports failure through its exit code, which is what a platform
     watches to retry or alert.

7. **Remove everything.**

   ```powershell
   docker compose down
   ```

   - Look at: the containers and the network are removed; the images stay.
   - Proves: the app leaves nothing behind on the laptop.

### Talking points

- Set `$env:APP_VERSION = "0.1.0"` before `up` to build and name the images with a version
  instead of `dev`.
- A real app adds its dependencies as services in the same file: a database, a cache, a
  message queue, each from a public image. A developer gets the whole system with one command.
- In VS Code, right-click `compose.yaml` and choose *Compose Up* (Container Tools).

### References

- [Compose file reference](https://docs.docker.com/reference/compose-file/)
- [Use Docker Compose, VS Code tutorial](https://learn.microsoft.com/visualstudio/docker/tutorials/tutorial-multi-container-app-mysql)
