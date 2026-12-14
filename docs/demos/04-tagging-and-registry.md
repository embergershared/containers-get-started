# Demo 4: tagging and registry

## Overview

| Item | Value |
|---|---|
| Concepts | Tag, digest, registry, push and pull |
| Presentation section | Container basics |
| Runs on | Laptop (steps 1 to 7), Azure (steps 8 to 10) |
| Needs | Docker Engine or Podman, PowerShell 7; for Azure: Azure CLI, Azure Developer CLI |
| Files | [scripts/build-images.ps1](../../scripts/build-images.ps1), [infra/main.bicep](../../infra/main.bicep), [infra/modules/registry.bicep](../../infra/modules/registry.bicep), [azure.yaml](../../azure.yaml) |
| Time | 15 minutes |

| Name of an image | Example | Who moves it | Use it for |
|---|---|---|---|
| Version tag | `readings-api:0.1.0` | Nobody, by convention | Talking about a release |
| Commit tag | `readings-api:c8eb81e` | Nobody: one commit, one tag | Tracing an image to its source |
| `latest` | `readings-api:latest` | Whoever pushed last | Nothing in production |
| Digest | `readings-api@sha256:8cbd96a3...` | Cannot move: it is computed from the content | Deploying exactly what was tested |

## Findings

- **A tag is a label, not a version.** One build produced one image with two tags (`0.1.0`
  and the commit `c8eb81e`); all four names listed locally showed the same image id.
- **The digest is the image's real identity.** The push printed it; pulling by that digest
  returned the same image after every local tag had been removed.
- **`latest` is only a tag someone moved.** It does not mean "newest"; nothing updates it
  unless a push does.
- **The image knows where it came from.** Its labels carry the version and the full commit
  hash, read with `docker image inspect`.
- **A registry is a plain service.** A local one, started as a container, was enough to push,
  list and pull. Azure Container Registry adds sign-in with Microsoft Entra ID, scanning,
  replication and private networking.

## Warnings

- **The Azure steps (8 to 10) are not verified.** The Bicep compiles without warnings; the
  registry has not been deployed and nothing has been pushed to it. They are checked when the
  subscription for the demos is chosen.
- **The local registry is for the demo only:** no sign-in, no TLS, and its content is gone
  when its container stops.
- **Step 8 creates a billable resource** (a Basic registry). Remove it with `azd down` after
  the session.

## Details

All commands: PowerShell (workstation) from the repository root.

### Steps on the laptop

1. **Build with two tags.**

   ```powershell
   ./scripts/build-images.ps1 -Version 0.1.0
   ```

   ```powershell
   docker image ls readings-api
   ```

   - Look at: two lines, `0.1.0` and a 7-character commit, with the same image id.
   - Proves: tags are names pointing at one image. The script is a short wrapper around
     `docker build --tag ... --tag ...`; open it.

2. **Ask the image where it comes from.**

   ```powershell
   docker image inspect readings-api:0.1.0 --format "{{json .Config.Labels}}"
   ```

   - Look at: `org.opencontainers.image.version` and `...revision` (the full commit hash).
   - Proves: an image found running anywhere can be traced back to its source.

3. **Start a registry.**

   ```powershell
   docker run -d --rm --name registry -p 127.0.0.1:5001:5000 registry:3
   ```

   - Proves: a registry is a service that stores images; this one is itself a container.

4. **Push.** The registry's address is part of the image name.

   ```powershell
   ./scripts/build-images.ps1 -Version 0.1.0 -Registry localhost:5001 -Push
   ```

   ```powershell
   Invoke-RestMethod http://localhost:5001/v2/readings-api/tags/list
   ```

   - Look at: the registry lists the tags `0.1.0` and the commit.
   - Proves: "push" uploads the layers and registers the tags under a repository.

5. **Find the digest.**

   ```powershell
   docker push localhost:5001/readings-api:0.1.0
   ```

   - Look at: "Layer already exists" (nothing is uploaded twice), then
     `0.1.0: digest: sha256:...`. Copy the digest.
   - Proves: the registry identifies the image by a hash of its content.

6. **Move `latest`.**

   ```powershell
   docker tag readings-api:0.1.0 localhost:5001/readings-api:latest
   ```

   ```powershell
   docker push localhost:5001/readings-api:latest
   ```

   - Look at: the tag list now has `latest`, pointing at the same digest.
   - Proves: `latest` is an ordinary tag that a person or a pipeline moved. Two servers
     pulling `latest` on different days can run different code.

7. **Pull by digest.** Replace the digest with the one copied in step 5.

   ```powershell
   docker pull localhost:5001/readings-api@sha256:<digest>
   ```

   ```powershell
   docker stop registry
   ```

   - Look at: the pull needs no tag.
   - Proves: a digest always returns the same image. Deploying by digest, or by a tag
     nobody moves, is what makes a release repeatable.

### Steps in Azure (not verified yet)

8. **Preview, then create the registry.**

   ```powershell
   azd auth login
   ```

   ```powershell
   azd provision --preview
   ```

   ```powershell
   azd provision
   ```

   - Look at: the preview lists one resource group and one container registry.
   - Proves: the registry is defined as code (`infra/modules/registry.bicep`, about thirty
     lines), with the admin password switched off.

9. **Sign in and push.** No password: the sign-in uses your Microsoft Entra ID account.

   ```powershell
   $registry = azd env get-value AZURE_CONTAINER_REGISTRY_ENDPOINT
   ```

   ```powershell
   az acr login --name (azd env get-value AZURE_CONTAINER_REGISTRY_NAME)
   ```

   ```powershell
   ./scripts/build-images.ps1 -Version 0.1.0 -Registry $registry -Push
   ```

   - Proves: only the address changed between the laptop registry and Azure.

10. **List what the registry holds.**

    ```powershell
    az acr repository show-tags --name (azd env get-value AZURE_CONTAINER_REGISTRY_NAME) --repository readings-api --output table
    ```

    - Look at: the same two tags, now available to any Azure runtime allowed to pull.

### Talking points

- A tagging rule for teams: a version for people, the short commit for traceability, never
  deploy `latest`.
- The registry can lock a tag so it cannot be overwritten, and can rebuild images when their
  base image is patched (ACR Tasks).
- Public base images can be pulled through the company registry (ACR artifact cache), so
  builds do not depend on Docker Hub's limits or availability.

### References

- [Azure Container Registry documentation](https://learn.microsoft.com/azure/container-registry/)
- [Image tag best practices](https://learn.microsoft.com/azure/container-registry/container-registry-image-tag-version)
- [Artifact cache](https://learn.microsoft.com/azure/container-registry/artifact-cache-overview)
- [Base image updates with ACR Tasks](https://learn.microsoft.com/azure/container-registry/container-registry-tasks-base-images)
