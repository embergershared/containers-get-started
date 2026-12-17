# Demo 1: a ready workstation in Visual Studio Code

## Overview

| Item | Value |
|---|---|
| Concept | The developer workstation is itself a container: same tools for everyone |
| Presentation section | Developer start |
| Runs on | Laptop (or GitHub Codespaces) |
| Needs | VS Code, the Dev Containers extension, Docker Engine or Podman |
| Files | [.devcontainer/devcontainer.json](../../.devcontainer/devcontainer.json), [.vscode/extensions.json](../../.vscode/extensions.json) |
| Time | 5 minutes (the first start downloads the image) |

## Findings

- **One file describes the workstation.** `devcontainer.json` names the image, the tools added
  to it and the editor extensions. It lives in Git next to the code, so a new developer gets
  the team's setup by opening the folder.
- **Nothing is installed on the laptop** beyond VS Code and a container engine. Python,
  PowerShell and the container tools all come from the image.
- **It is the first container of the session.** The audience uses a container before learning
  the vocabulary, which makes the next demos concrete.

## Warnings

- **Not verified in the VS Code UI.** The image build and both installed features were
  checked with the Dev Containers CLI and a local container. Open it once before a session.
- **On Windows with Docker Engine inside WSL**, open the checkout from a WSL window before
  selecting *Dev Containers: Reopen in Container*. Use *WSL: Connect to WSL*, then open the
  checkout under `/mnt/...` or a clone inside WSL. In a regular Windows window, the Linux
  Docker daemon rejects the `D:\...` bind mount; the `/mnt/...` mount was tested locally.
- **The first start takes a few minutes** (image download and feature install). Do it before
  the session, not in front of the audience.
- **Container engine inside a container** needs a privileged dev container. That is fine on a
  laptop and in Codespaces; a locked-down shared host may refuse it.
- **Docker-in-Docker uses Docker CE** because the feature's default Moby packages are not
  available on the Python image's Debian Trixie base.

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
   - If `.venv-linux` was created by a different Linux Python and no longer runs, rename it
     to an unused backup name and rerun the checks to recreate it.
   - Proves: the project builds the same for everyone.

5. **Run the API.** VS Code terminal (inside the dev container):

   ```bash
   python -m api
   ```

   Then open `http://localhost:8080/` in the laptop's browser.
   - Look at: the `host` value in the answer is the container's name, not the laptop's.
   - Proves: the port is forwarded from the container; the app runs in it.

6. **Read the file.** Open `.devcontainer/devcontainer.json`.
   - Look at: `image` (the base), `features` (tools added), `extensions`, `forwardPorts`.
   - Proves: the whole workstation is about twenty lines of text.

### Talking points

- The same file works in GitHub Codespaces, where the container runs in the cloud.
- The Container Tools extension (left bar) lists images and containers; demos 2 and 3 use it
  next to the command line.
- A dev container is for developing; the image that ships to production is a different,
  smaller one (demo 3).

### References

- [Developing inside a Container](https://code.visualstudio.com/docs/devcontainers/containers)
- [Container Tools for VS Code](https://code.visualstudio.com/docs/containers/overview)
