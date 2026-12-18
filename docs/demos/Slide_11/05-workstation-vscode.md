# Demo 5: a ready workstation in Visual Studio Code

## Overview

| Item | Value |
|---|---|
| Concept | The developer workstation is itself a container: same tools for everyone |
| Presentation section | Developer start |
| Runs on | Laptop (or GitHub Codespaces) |
| Needs | VS Code, the Dev Containers extension, Docker Engine or Podman |
| Files | [.devcontainer/devcontainer.json](../../../.devcontainer/devcontainer.json), [.vscode/extensions.json](../../../.vscode/extensions.json) |
| Time | 5 minutes (the first start downloads the image) |

**Local VS Code or the dev container?** Microsoft doesn't pick one for all cases. In its docs,
local VS Code is the normal default. Dev containers are what it recommends when you need the
same environment for everyone: the same tools, versions and extensions, whatever is installed
on each person's machine ([Set up Dev Containers on Windows](https://learn.microsoft.com/windows/dev-environment/docker/dev-containers),
[Configure your local environment](https://learn.microsoft.com/azure/developer/python/configure-python-web-app-local-environment#working-with-visual-studio-code)).
This demo shows the dev container, then goes back to local VS Code: **demos 6 to 11 run in
local VS Code only**, in PowerShell.

| | Local VS Code (demos 6 to 11) | Dev container (this demo) |
|---|---|---|
| Terminal | PowerShell | bash (`pwsh` starts PowerShell) |
| Container engine | Docker Engine in WSL, or Podman | Its own Docker, inside the dev container |
| Images and containers | The workstation's | A separate set: neither side sees the other's |
| `localhost` in the terminal | The workstation | The dev container; the browser reaches only the forwarded ports |

## Findings

- **One file describes the workstation.** `devcontainer.json` names the image, the tools added
  to it and the editor extensions. It lives in Git next to the code, so a new developer gets
  the team's setup by opening the folder.
- **Nothing is installed on the laptop** beyond VS Code and a container engine. Python,
  PowerShell, the Azure CLI and the container tools all come from the image.
- **It is the first container of the session.** The audience uses a container before learning
  the vocabulary, which makes the next demos concrete.

## Warnings

- **Steps 4 to 6 not yet run in the VS Code UI.** VS Code opened the dev container (with
  Docker Engine in WSL and the settings below) and step 3 showed Debian 13, Python, PowerShell
  and the nested Docker server. Run the whole demo once before a session.
- **On Windows with Docker Engine inside WSL**, VS Code runs `docker` on
  Windows by default and passes the checkout as `D:\...`. The Linux engine refuses that bind
  mount (`invalid mount path ... must be absolute`) and *Reopen in Container* stops with exit
  code 1. Set the Dev Containers extension to run its commands in WSL, once, in the **user**
  settings (it ignores these two settings in a workspace's `.vscode/settings.json`):

  ```json
  "dev.containers.executeInWSL": true,
  "dev.containers.executeInWSLDistro": "Ubuntu-24.04"
  ```

  Use the name of the distro that runs Docker (`wsl -l -v`). The extension then mounts the
  checkout as `/mnt/d/...`; this was checked from a regular Windows window of VS Code.
- **The first start takes a few minutes** (image download and feature install). Do it before
  the session, not in front of the audience.
- **Container engine inside a container** needs a privileged dev container. That is fine on a
  laptop and in Codespaces; a locked-down shared host may refuse it.
- **Docker-in-Docker uses Docker CE** because the feature's default Moby packages are not
  available on the Python image's Debian Trixie base.
- **The container installs uv from the approved Python feed** (`postCreateCommand`), so Copilot
  CLI can run the markitdown MCP server of [.github/mcp.json](../../../.github/mcp.json). Where
  that feed can't be reached, the install fails: switch the source as
  [Turn the approved feed off](../../supply-chain.md#turn-the-approved-feed-off) says. Copilot CLI
  loads the server once you trust the folder at its first start.

## Details

### Steps

1. **Open the folder in VS Code.** VS Code offers the recommended extensions; accept them.
   - Look at: `.vscode/extensions.json`.
   - Proves: the editor setup travels with the repository.

2. **Reopen in the container.** Command Palette (F1), then *Dev Containers: Reopen in Container*.
   - Look at: the bottom-left corner turns to "Dev Container: containers-get-started".
   - Proves: the editor now runs its terminal, tools and extensions inside a container.

3. **Show where you are.** VS Code terminal (inside the dev container):

   ```bash
   cat /etc/os-release | head -2 && python --version && pwsh --version && docker info --format '{{.ServerVersion}}'
   ```

   - Look at: the Linux distribution and the Python, PowerShell and Docker server versions.
   - Proves: the workstation has its own tools and its nested Docker engine is running.

4. **Run the checks.** VS Code terminal (inside the dev container):

   ```bash
   pwsh ./scripts/check.ps1
   ```

   - Look at: `All checks passed.`
   - If `.venv-linux` was made by another Linux Python (WSL, for example), the script says
     `Recreating .venv-linux` and makes it again with the container's Python.
   - Proves: the project builds the same for everyone.

5. **Run the API.** VS Code terminal (inside the dev container):

   ```bash
   python -m api
   ```

   Then open `http://localhost:8080/` in the laptop's browser.
   - Look at: the `host` value in the answer is the container's name, not the laptop's.
   - Proves: the port is forwarded from the container; the app runs in it.

6. **Read the file.** Open `.devcontainer/devcontainer.json`.
   - Look at: `image` (the base), `features` (tools added), `postCreateCommand` (a tool from
     a locked list), `extensions`, `forwardPorts`.
   - Proves: the whole workstation is about twenty lines of text.

7. **Go back to local VS Code.** Stop the API (Ctrl+C), then Command Palette (F1),
   *Dev Containers: Reopen Folder Locally*.
   - Look at: the bottom-left corner no longer says "Dev Container"; a new terminal opens
     PowerShell.
   - Proves: the dev container is one way to open the same folder. Demo 6 and the following
     ones run in local VS Code, with the workstation's PowerShell and container engine.

### Talking points

- The same file works in GitHub Codespaces, where the container runs in the cloud.
- The Container Tools extension (left bar) lists images and containers; demos 1 and 2 use it
  next to the command line.
- A dev container is for developing; the image that ships to production is a different,
  smaller one (demo 2).

### References

- [Developing inside a Container](https://code.visualstudio.com/docs/devcontainers/containers)
- [Container Tools for VS Code](https://code.visualstudio.com/docs/containers/overview)
