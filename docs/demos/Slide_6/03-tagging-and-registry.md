# Demo 3: tagging and registry

## Overview

| Item | Value |
|---|---|
| Concepts | Tag, digest, registry, push, Azure Container Registry |
| Presentation section | Container basics |
| Runs on | Laptop, pushing to the Azure Container Registry `acruse2s3ctrg3z` |
| Needs | Docker Engine, Azure CLI, PowerShell 7; the right to push to the registry (`AcrPush` or more) |
| Files | [src/api/Dockerfile](../../../src/api/Dockerfile) |
| Time | 10 minutes |

| Name of an image | Example | Who moves it | Use it for |
|---|---|---|---|
| Version tag | `readings-api:0.1.0` | Nobody, by convention | Talking about a release |
| Commit tag | `readings-api:c8eb81e` | Nobody: one commit, one tag | Tracing an image to its source |
| `latest` | `readings-api:latest` | Whoever pushed last | Nothing in production |
| Digest | `readings-api@sha256:8cbd96a3...` | Cannot move: it is computed from the content | Deploying exactly what was tested |

## Findings

- **A tag is a label, not a version.** One build gave one image; `0.1.0` and the commit tag
  (`81ab822` when this was run, on 2026-12-17) showed the same image id, `7d3b0154ac7b`.
- **The registry's address is part of the image name.** Pushing to Azure is tagging the image
  with `acruse2s3ctrg3z.azurecr.io/...`, then pushing that name; tagging showed the same image id
  once more.
- **The digest is the image's real identity.** Both pushes printed
  `sha256:7d3b0154ac7b...`; the second only said "Layer already exists".
- **No password.** `az acr login` answered `Login Succeeded` from the Microsoft Entra ID sign-in;
  the registry's admin user stays off.
- **A version tag can be moved by anyone who can push.** The registry already held another image
  under `readings-api:0.1.0`, the one the Kubernetes cluster of demo 11 runs; the push moved the
  tag to the new build, without a warning.

## Warnings

- **Pushing `0.1.0` moves the tag that the cluster of demo 11 runs.** Running pods keep their
  image, but a new pod (restart, scale-up, another node) can pull the new one. Lock the tag
  (`az acr repository update --image readings-api:0.1.0 --write-enabled false`) or push another
  version when the cluster must not change.
- **`az` and `docker` must be the same Docker CLI, so steps 4 and 5 type `docker.exe`.**
  `az acr login` signs in the Windows `docker.exe` it finds on the PATH. Where `docker` typed in
  PowerShell runs Docker Engine in WSL (a function calling `wsl ... docker`), that `docker` keeps
  its own logins, and its push fails with `authentication required` (seen on 2026-12-17). Both
  CLIs drive the same engine, so `docker.exe` sees the image built in step 1. Passing a token from
  `az acr login --expose-token` to the WSL `docker login` did not work. In the dev container
  (demo 5), which has the Azure CLI, or in WSL with the Azure CLI installed there, type `docker`
  instead.
- **Pushing needs a role on the registry** (`AcrPush`, or Contributor or Owner). Reading the
  tags needs `AcrPull` or Reader.

## Details

All commands: PowerShell (workstation) from the repository root, or the terminal of the dev
container (demo 5). Steps 4 and 5 type `docker.exe`, the CLI that `az acr login` signs in (see
Warnings); in the dev container, type `docker`.

1. **Build and tag.** One build, two tags: a version and the short commit.

   ```powershell
   $commit = git rev-parse --short=7 HEAD
   ```

   ```powershell
   docker build --tag readings-api:0.1.0 --tag "readings-api:$commit" src/api
   ```

   ```powershell
   docker image ls readings-api
   ```

   - Look at: two lines, `0.1.0` and the 7-character commit, with the same image id.
   - Proves: tags are names pointing at one image.

2. **Sign in to Azure.**

   ```powershell
   az login
   ```

   ```powershell
   az account show --query "{subscription:name, user:user.name}" --output table
   ```

   - Look at: the subscription that holds the registry.

3. **Sign Docker in to the registry.**

   ```powershell
   $registryName = 'acruse2s3ctrg3z'; $registry = "$registryName.azurecr.io"
   ```

   ```powershell
   az acr login --name $registryName
   ```

   - Look at: `Login Succeeded`.
   - Proves: the Windows `docker.exe` got a short-lived token from your Entra ID sign-in; no
     password was typed.

4. **Tag the image with the registry's name.**

   ```powershell
   docker.exe tag readings-api:0.1.0 "$registry/readings-api:0.1.0"; docker.exe tag readings-api:0.1.0 "$registry/readings-api:$commit"
   ```

   ```powershell
   docker.exe image ls "$registry/readings-api"
   ```

   - Look at: the same image id once more, under the registry's name.
   - Proves: the name says where the image goes; tagging copies nothing.

5. **Push.**

   ```powershell
   docker.exe push "$registry/readings-api:0.1.0"
   ```

   ```powershell
   docker.exe push "$registry/readings-api:$commit"
   ```

   ```powershell
   az acr repository show-tags --name $registryName --repository readings-api --output table
   ```

   - Look at: the first push uploads the layers and prints `0.1.0: digest: sha256:...`; the
     second says "Layer already exists" and prints the same digest. The registry lists both tags.
   - Proves: a push uploads layers once and registers tags that point at one digest.

### Talking points

- A tagging rule for teams: a version for people, the short commit for traceability, never
  deploy `latest`.
- A registry can lock a tag so nobody moves it, build images itself (ACR Tasks) and rebuild them
  when their base image is patched.
- Public base images can be pulled through the company registry (ACR artifact cache), so builds
  do not depend on Docker Hub's limits or availability.

### References

- [Azure Container Registry documentation](https://learn.microsoft.com/azure/container-registry/)
- [Push and pull an image with the Azure CLI](https://learn.microsoft.com/azure/container-registry/container-registry-get-started-docker-cli)
- [Authenticate with az acr login](https://learn.microsoft.com/azure/container-registry/container-registry-authentication)
- [Image tag best practices](https://learn.microsoft.com/azure/container-registry/container-registry-image-tag-version)
