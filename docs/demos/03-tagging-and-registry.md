# Demo 3: tagging and registry

## Overview

| Item | Value |
|---|---|
| Concepts | Tag, digest, registry, push, Azure Container Registry |
| Presentation section | Container basics |
| Runs on | Laptop, pushing to the Azure Container Registry `acruse2s3ctrg3z` |
| Needs | Docker Engine, Azure CLI, PowerShell 7; the right to push to the registry (`AcrPush` or more) |
| Files | [src/api/Dockerfile](../../src/api/Dockerfile) |
| Time | 10 minutes |

| Name of an image | Example | Who moves it | Use it for |
|---|---|---|---|
| Version tag | `readings-api:0.1.0` | Nobody, by convention | Talking about a release |
| Commit tag | `readings-api:c8eb81e` | Nobody: one commit, one tag | Tracing an image to its source |
| `latest` | `readings-api:latest` | Whoever pushed last | Nothing in production |
| Digest | `readings-api@sha256:8cbd96a3...` | Cannot move: it is computed from the content | Deploying exactly what was tested |

## Findings

- **A tag is a label, not a version.** One build gives one image; the version tag and the
  commit tag show the same image id.
- **The registry's address is part of the image name.** Pushing to Azure is tagging the image
  with `acruse2s3ctrg3z.azurecr.io/...`, then pushing that name.
- **The digest is the image's real identity.** The push prints it; it does not change when tags
  are added or moved.
- **No password.** `az acr login` signs Docker in with your Microsoft Entra ID account; the
  registry's admin user stays off.

## Warnings

- **Not yet run in this form.** The steps were rewritten on 2026-12-17 to push to
  `acruse2s3ctrg3z` by hand; run them once before the session.
- **Run `az` and `docker` in the same shell environment.** `az acr login` signs in the `docker`
  CLI it finds on the PATH. On this workstation, `docker` typed in PowerShell is Docker Engine in
  WSL, while `az` on Windows signs in the Windows `docker.exe`: a push refused with
  `unauthorized` means the two did not share the sign-in. Run the demo in the dev container
  (demo 5) or in WSL, where both are the same CLI.
- **Pushing needs a role on the registry** (`AcrPush`, or Contributor or Owner). Reading the
  tags needs `AcrPull` or Reader.

## Details

All commands: PowerShell (workstation) from the repository root, or the terminal of the dev
container (demo 5).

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
   - Proves: Docker got a short-lived token from your Entra ID sign-in; no password was typed.

4. **Tag the image with the registry's name.**

   ```powershell
   docker tag readings-api:0.1.0 "$registry/readings-api:0.1.0"; docker tag readings-api:0.1.0 "$registry/readings-api:$commit"
   ```

   ```powershell
   docker image ls "$registry/readings-api"
   ```

   - Look at: the same image id once more, under the registry's name.
   - Proves: the name says where the image goes; tagging copies nothing.

5. **Push.**

   ```powershell
   docker push "$registry/readings-api:0.1.0"
   ```

   ```powershell
   docker push "$registry/readings-api:$commit"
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
