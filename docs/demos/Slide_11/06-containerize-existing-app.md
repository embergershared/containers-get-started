# Demo 6: containerize an existing application

## Overview

| Item | Value |
|---|---|
| Concepts | Assess an app written for a server, change the few habits a container punishes, write its Dockerfile |
| Presentation section | Developer start, deployment |
| Runs on | Laptop, in local VS Code (not the dev container of demo 5) |
| Needs | Docker Engine or Podman (with Podman, type `podman` for `docker`) |
| Files | Before: [src/workorders_before](../../../src/workorders_before). After: [src/workorders_after](../../../src/workorders_after) |
| Time | 20 minutes |

| Habit | Before, as written for a server | What it does in a container | After |
|---|---|---|---|
| Settings | `settings.ini` next to the code | Baked in the image: one image per environment | Environment variables, read in `config.py` |
| Logs | `logs/app.log` | `docker logs` shows nothing; the file dies with the container | Standard output |
| Data | `data/work_orders.json` | Lost when the container is replaced; two copies disagree | A database outside the container, on a volume, behind `store.py` |
| Health | Nothing | The platform cannot tell a working copy from a broken one | `/healthz` and `/readyz` |
| Stop | Nothing | Killed after 10 seconds, requests cut | Finishes its requests, stops in about a second |
| Rights | `root` | More rights than the app needs | `app` (uid 10001), which can write to `/data` only |

## Findings

- **Putting the app in a container is the easy part.** The before app ran in one without a code
  change. It answered requests, and then lost its data at the first replacement.
- **The business code did not change.** Work orders are still listed and added the same way; what
  changed is where settings, logs and data go, and how the app starts and stops.
- **Moving the data out is the real work.** Until then the app can run as one copy only, and
  every new version starts empty. Afterwards two copies showed the same work orders.
- **The changes are useful without containers too:** the after app runs on a server as it is.

## Warnings

- **Every command ran on 2026-12-15** with Docker Engine 29.9.3. Podman was not tried.
- **Not in the dev container.** Its terminal is bash, where `Invoke-RestMethod` is `command not
  found`, and its Docker engine has none of the workstation's images or containers. Reopen the
  folder locally after demo 5.
- **The before app is wrong on purpose.** Its Dockerfile too: do not copy it.
- **A database file on a volume is enough for one machine, not for a cluster.** SQLite relies on
  file locks that network shares do not always honour. On a platform that spreads copies over
  several machines, use a managed database; only `store.py` changes.
- **Existing data is not moved here.** In a real migration, loading the old file in the new
  database is a step of its own, rehearsed on a copy.
- **The app has no sign-in,** like the other samples: it is published on the laptop only.

## Details

All commands: PowerShell (workstation) from the repository root, in local VS Code, not in the
dev container: its terminal is bash and its Docker engine is a separate one (demo 5, Overview).
After demo 5, run *Dev Containers: Reopen Folder Locally* first.

### Steps

1. **Assess: read the before app.** Open `src/workorders_before/app.py` and `settings.ini`.
   - Look at: the five habits listed at the top of the file, then where each one is in the code.
   - Proves: the assessment is a short list of questions, the [checklist](#checklist) below.

2. **Put it in a container as it is.**

   ```powershell
   docker build -t workorders-before:0.1.0 src/workorders_before
   ```

   ```powershell
   docker run -d --name before -p 127.0.0.1:8081:8081 workorders-before:0.1.0
   ```

   ```powershell
   Invoke-RestMethod http://localhost:8081/work-orders -Method Post -Body '{"title": "Replace meter"}'
   ```

   ```powershell
   Invoke-RestMethod http://localhost:8081/work-orders | ConvertTo-Json
   ```

   - Look at: it builds, it starts, the work order is there.
   - Proves: "it runs in a container" says little about whether it belongs there.

3. **Look for its logs.**

   ```powershell
   docker logs before
   ```

   ```powershell
   docker exec before cat workorders_before/logs/app.log
   ```

   - Look at: the first command shows nothing; the lines are in a file inside the container.
   - Proves: every platform collects the standard output, and nothing else by default.

4. **Replace the container,** as every new version does.

   ```powershell
   Measure-Command { docker stop before } | Select-Object TotalSeconds
   ```

   ```powershell
   docker rm before; docker run -d --name before -p 127.0.0.1:8081:8081 workorders-before:0.1.0
   ```

   ```powershell
   Invoke-RestMethod http://localhost:8081/work-orders | ConvertTo-Json
   ```

   ```powershell
   docker rm -f before
   ```

   - Look at: the stop takes 10 seconds, because the app ignores the signal and is killed; then
     the list of work orders is empty.
   - Proves: what a container writes inside itself disappears with it.

5. **Read what changed.**

   ```powershell
   git diff --no-index src/workorders_before/app.py src/workorders_after/app.py
   ```

   - Look at: the settings come from `config.py`, the data from `store.py`, two endpoints more, a
     `stop` function at the end.
   - Proves: each habit has one answer, and each answer is a few lines.

6. **Build the after app.** Open `src/workorders_after/Dockerfile`.

   ```powershell
   docker build -t workorders-after:0.1.0 src/workorders_after
   ```

   ```powershell
   docker run --rm workorders-after:0.1.0; "exit code: $LASTEXITCODE"
   ```

   - Look at: the error `DATABASE_PATH is required` and a non-zero exit code.
   - Proves: the image has no setting baked in, and the app says at start-up what is missing.

7. **Run two copies on one volume.**

   ```powershell
   docker volume create workorders-data
   ```

   ```powershell
   docker run -d --name after1 -p 127.0.0.1:8082:8080 -v workorders-data:/data -e DATABASE_PATH=/data/workorders.db -e SITE_NAME=laptop workorders-after:0.1.0
   ```

   ```powershell
   docker run -d --name after2 -p 127.0.0.1:8083:8080 -v workorders-data:/data -e DATABASE_PATH=/data/workorders.db -e SITE_NAME=laptop workorders-after:0.1.0
   ```

   ```powershell
   Invoke-RestMethod http://localhost:8082/work-orders -Method Post -Body '{"title": "Replace meter"}'
   ```

   ```powershell
   Invoke-RestMethod http://localhost:8083/work-orders | ConvertTo-Json
   ```

   - Look at: the work order added through the first copy is shown by the second.
   - Proves: the containers hold no state, so copies can be added.

8. **Check its health and its logs.**

   ```powershell
   Invoke-RestMethod http://localhost:8082/readyz
   ```

   ```powershell
   docker logs after1
   ```

   - Look at: `ready`, and the log lines that were hidden before.
   - Proves: the platform now sees what it needs, without entering the container.

9. **Replace the container again.**

   ```powershell
   Measure-Command { docker stop after1 } | Select-Object TotalSeconds
   ```

   ```powershell
   docker logs --tail 2 after1
   ```

   ```powershell
   docker rm after1; docker run -d --name after1 -p 127.0.0.1:8082:8080 -v workorders-data:/data -e DATABASE_PATH=/data/workorders.db -e SITE_NAME=laptop workorders-after:0.1.0
   ```

   ```powershell
   Invoke-RestMethod http://localhost:8082/work-orders | ConvertTo-Json
   ```

   - Look at: "Received SIGTERM, shutting down." and "Stopped.", a stop in about a second, and
     the work order is still there.
   - Proves: the container is disposable, the data is not.

10. **Clean up.** The last command deletes the demo's work orders.

    ```powershell
    docker rm -f after1 after2
    ```

    ```powershell
    docker volume rm workorders-data
    ```

### Checklist

For any existing application, in this order. A "no" is a change to plan, not a reason to stop.

| # | Question | If not |
|---|---|---|
| 1 | Does it run on Linux, on a supported runtime version? | Upgrade first, or see demo 9 for Windows containers |
| 2 | Do all settings come from environment variables? | Read them in one place, with no default for what must be chosen |
| 3 | Are passwords and keys out of the code, the files and the image? | Use a managed identity, or a secret store such as Azure Key Vault |
| 4 | Do logs go to the standard output? | Change the log handler, not every log line |
| 5 | Can the container be deleted without losing anything? | Move files, sessions and uploads to a database, a cache or a storage service |
| 6 | Can two copies run at once? | Find what is kept in memory or locked: sessions, counters, scheduled tasks |
| 7 | Does it say when it is alive, and when it is ready? | Add two endpoints; ready also checks the data |
| 8 | Does it stop by itself within a few seconds when asked? | Handle SIGTERM: stop taking requests, finish those in flight |
| 9 | Does it run without administrator rights, on a port above 1024? | Create a user in the Dockerfile |
| 10 | Is each process that runs all the time its own container? | Split: a service per container, a job for each scheduled task (demo 7) |
| 11 | Does it reach other systems by a name given as a setting? | Remove fixed addresses and host file entries |
| 12 | Is there a plan to move the existing data, rehearsed on a copy? | Write it before the first deployment |

### Talking points

- In VS Code, *Containers: Add Docker Files to Workspace* writes a first Dockerfile for an existing
  project. It does not move the settings, the logs or the data: that is the work of this demo.
- Not every application is worth the change. An app that fails questions 5 and 6 everywhere, or
  that is about to be retired, may be better left where it is.
- The changes can ship one by one on the old server; the container comes last.
- After this demo the app follows the same path as the others: registry (demo 3), platform
  (demos 7, 8 and 11), pipeline (demo 10).

### References

- [The Twelve-Factor App](https://12factor.net/)
- [Manage data in Docker: volumes](https://docs.docker.com/engine/storage/volumes/)
- [SQLite over a network](https://www.sqlite.org/useovernet.html)
- [Migrate to Azure Container Apps](https://learn.microsoft.com/azure/container-apps/migrate-overview)
- [Containerize existing Windows applications](https://learn.microsoft.com/virtualization/windowscontainers/quick-start/lift-shift-to-containers)
