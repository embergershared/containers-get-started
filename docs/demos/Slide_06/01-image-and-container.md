# Demo 1: image and container

## Overview

| Item | Value |
|---|---|
| Concepts | Image, container, layers, isolated process on a shared kernel |
| Presentation section | Container basics |
| Runs on | Laptop |
| Needs | Docker Engine or Podman (with Podman, type `podman` for `docker`) |
| Files | None: the demo uses a public image, `python:3.13-slim` |
| Time | 10 minutes |

## Findings

- **An image is a file package; a container is a process started from it.** One image, any
  number of containers, each with its own copy of the filesystem.
- **A container is not a virtual machine.** It reports the host's kernel version
  (`6.18.64.2-microsoft-standard-WSL2` inside and outside when this was run), and the host
  sees the container's program as one ordinary process.
- **Containers are disposable.** A file written in a container is gone when the container is
  removed; a new container starts from the image again.
- **An image is a stack of layers.** `python:3.13-slim` is 178 MB in four layers: the Debian
  base (87.7 MB), system packages (4.93 MB), Python (40.5 MB) and a small one for links.

## Warnings

- **Sizes, versions and the digest change** when the image is updated upstream. Those written
  here were seen on 2026-12-14; say "about" on stage.
- **The image comes from Docker Hub,** which limits anonymous downloads. Pull it before the
  session.
- **`ps` is not in the slim image.** That is a point to make (small images carry no extra
  tools), not a problem: step 7 looks at the process from the host instead.

## Details

All commands: PowerShell (workstation), in local VS Code, not in the dev container (demo 5,
Overview).

### Steps

1. **Check the client and the engine.**

   ```powershell
   docker version
   ```

   - Look at: two blocks. `Client` is the `docker` command on the laptop (`windows/amd64`);
     `Server` is the engine that runs the containers (`linux/amd64`, Docker Engine in WSL here).
     Both were 29.9.3 when this was run. `docker --version` shows only the client line.
   - Proves: `docker` is a client that sends requests to an engine; the two can be on
     different machines and operating systems.

2. **Get an image.**

   ```powershell
   docker pull python:3.13-slim
   ```

   ```powershell
   docker image inspect python:3.13-slim
   ```

   - Look at: the download arrives in several pieces (layers); the image is about 178 MB.
   - Proves: an image is a versioned package you download once.

3. **Run a container from it.**

   ```powershell
   docker run --rm python:3.13-slim python -c "print('Hello from a container')"
   ```

   - Look at: it prints and returns in about a second. No Python is needed on the laptop.
   - Proves: a container starts like a process, not like a machine. `--rm` removes it at exit.

4. **Look at its filesystem and its kernel.**

   ```powershell
   docker run --rm python:3.13-slim head -1 /etc/os-release
   ```

   ```powershell
   docker run --rm python:3.13-slim uname -r
   ```

   - Look at: the files say Debian 13; the kernel is the host's (on Windows, the WSL kernel).
   - Proves: the image brings the files, the host lends the kernel. That is the difference
     from a virtual machine, which boots its own.

5. **Run a long-running container.**

   ```powershell
   docker run -d --rm --name demo-web -p 127.0.0.1:8081:8000 python:3.13-slim python -m http.server 8000
   ```

   ```powershell
   docker ps
   ```

   Then open `http://localhost:8081/` in a browser.
   - Look at: `-d` returns at once; `docker ps` shows the container "Up" and the port mapping
     `127.0.0.1:8081->8000/tcp`.
   - Proves: the container has its own network; a port is reachable only when published.

6. **Read its logs.**

   ```powershell
   docker logs demo-web
   ```

   - Look at: the request made by the browser.
   - Proves: the platform collects what the process writes to its output. No log file.

7. **Step inside, and look from outside.**

   ```powershell
   docker exec demo-web touch /tmp/note.txt
   ```

   ```powershell
   docker exec demo-web ls /tmp
   ```

   ```powershell
   docker top demo-web
   ```

   - Look at: `note.txt` exists in the container; `docker top` shows one process,
     `python -m http.server 8000`, with a host process id.
   - Proves: the container is one isolated process on the host.

8. **Stop it, and start a new one.**

   ```powershell
   docker stop demo-web
   ```

   ```powershell
   docker run --rm python:3.13-slim ls /tmp
   ```

   - Look at: the second command lists nothing. `note.txt` went with the first container.
   - Proves: containers are disposable; anything worth keeping lives outside (a database,
     storage, a volume).

9. **Look at the layers.**

   ```powershell
   docker image history python:3.13-slim
   ```

   ```powershell
   docker image inspect python:3.13-slim --format "{{.Os}}/{{.Architecture}} {{index .RepoDigests 0}}"
   ```

   - Look at: each line of the history is one build instruction and its size; the inspect
     shows `linux/amd64` and a `sha256:` digest.
   - Proves: an image is built in layers by a recipe (demo 2), targets one OS and CPU type
     (demo 10), and has an exact identity beyond its tag (demo 3).

### Talking points

- The Container Tools view in VS Code shows the same images and containers; right-click gives
  logs, a shell and stop.
- Many containers from one image share the image's layers on disk; each adds only a thin
  writable layer.

### References

- [Containers and images, VS Code tutorial](https://learn.microsoft.com/visualstudio/docker/tutorials/docker-tutorial)
