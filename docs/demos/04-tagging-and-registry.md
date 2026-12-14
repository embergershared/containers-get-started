# Demo 4: tagging and registry

## Overview

| Item | Value |
|---|---|
| Concepts | Tag, digest, registry, push and pull, Azure Container Registry |
| Presentation section | Container basics |
| Runs on | Laptop (steps 1 to 7), Azure Container Registry (steps 8 to 14) |
| Needs | Docker Engine or Podman, PowerShell 7; for Azure: Azure CLI, Azure Developer CLI |
| Files | [scripts/build-images.ps1](../../scripts/build-images.ps1), [infra/main.bicep](../../infra/main.bicep), [infra/modules/container-registry/main.bicep](../../infra/modules/container-registry/main.bicep), [azure.yaml](../../azure.yaml) |
| Time | 25 minutes |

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

- **The Azure steps (8 to 13) ran in a subscription on 2026-12-14:** push from the laptop, build
  in the registry, list, lock (the push of another image under the locked tag was refused) and
  roles. Step 14 (the portal) was not walked.
- **A first `azd provision` needs `infra/core/tenant-codes.json`,** a local file that gives your
  tenant its short code for resource names: see
  [Deploy to Azure](../getting-started.md#deploy-to-azure).
- **Building in the registry needs ACR Tasks,** which some subscription types (free and some
  sponsored ones) do not allow. Step 9 then stays the way to get the images there.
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

### Steps in Azure Container Registry

The registry name and address are read from the azd environment, so no name is typed.

8. **Preview, then create the registry.**

   ```powershell
   azd auth login
   ```

   On a new azd environment, set what the names and tags need first (`azd provision` does it
   on its own, the preview does not):

   ```powershell
   ./scripts/set-deployment-tags.ps1
   ```

   ```powershell
   azd provision --preview
   ```

   ```powershell
   azd provision
   ```

   ```powershell
   $registryName = azd env get-value AZURE_CONTAINER_REGISTRY_NAME; $registry = azd env get-value AZURE_CONTAINER_REGISTRY_ENDPOINT
   ```

   - Look at: the preview lists one resource group, the container registry, the identity the
     runtimes will pull with, and monitoring (a Log Analytics workspace and Application Insights).
   - Proves: the registry is defined as code (`infra/modules/container-registry/main.bicep`, about thirty
     lines), with the admin password switched off.

9. **Sign in and push from the laptop.** No password: the sign-in uses your Microsoft Entra ID
   account.

   ```powershell
   az acr login --name $registryName
   ```

   ```powershell
   ./scripts/build-images.ps1 -Version 0.1.0 -Registry $registry -Push
   ```

   - Proves: only the address changed between the laptop registry and Azure.

10. **Build in the registry.** The folder is uploaded and the image is built in Azure.

    ```powershell
    ./scripts/build-images.ps1 -Version 0.1.1 -CloudRegistry $registryName
    ```

    - Look at: no `docker` command runs; the script calls `az acr build` once per app.
    - Proves: a workstation or a pipeline needs no container engine to produce an image. The
      same Dockerfile and the same two tags are used.

11. **List what the registry holds.**

    ```powershell
    az acr repository list --name $registryName --output table
    ```

    ```powershell
    az acr repository show-tags --name $registryName --repository readings-api --output table
    ```

    ```powershell
    az acr manifest list-metadata --registry $registryName --name readings-api --query "[].{digest:digest, tags:tags}" --output jsonc
    ```

    - Look at: two repositories; for `readings-api`, each digest with the tags that point at it
      (a version and a commit share one digest).
    - Proves: the registry stores the same things as the laptop one: repositories, tags,
      digests.

12. **Lock a release.** A locked tag cannot be overwritten or deleted.

    ```powershell
    az acr repository update --name $registryName --image readings-api:0.1.0 --write-enabled false
    ```

    Try to put another image under that tag (here the worker's), then put things back:

    ```powershell
    docker tag readings-worker:0.1.0 "$registry/readings-api:0.1.0"; docker push "$registry/readings-api:0.1.0"
    ```

    ```powershell
    docker tag readings-api:0.1.0 "$registry/readings-api:0.1.0"
    ```

    ```powershell
    az acr repository update --name $registryName --image readings-api:0.1.0 --write-enabled true
    ```

    - Look at: the push is refused while the tag is locked; the last command unlocks it.
    - Proves: "nobody moves a version tag" can be enforced by the registry, not only agreed on.

13. **See who can pull.**

    ```powershell
    az role assignment list --scope (az acr show --name $registryName --query id --output tsv) --include-inherited --query "[].{role:roleDefinitionName, type:principalType, scope:scope}" --output table
    ```

    - Look at: roles, not passwords. People have rights inherited from the subscription or the
      resource group; one `AcrPull` belongs to the identity the container apps of demo 6 pull
      with, created with the registry. Demo 11 adds the identity of the Kubernetes cluster.
    - Proves: every runtime pulls with its own identity and only the right to pull.

14. **Look at it in the Azure portal** (Browser): the registry, then **Repositories**, a tag, its
    digest and its layers; **Access control (IAM)** for the roles.

### Talking points

- A tagging rule for teams: a version for people, the short commit for traceability, never
  deploy `latest`.
- The registry can rebuild images when their base image is patched (ACR Tasks).
- Public base images can be pulled through the company registry (ACR artifact cache), so
  builds do not depend on Docker Hub's limits or availability.

### References

- [Azure Container Registry documentation](https://learn.microsoft.com/azure/container-registry/)
- [Build in the registry with ACR Tasks](https://learn.microsoft.com/azure/container-registry/container-registry-tasks-overview#quick-tasks)
- [Lock an image](https://learn.microsoft.com/azure/container-registry/container-registry-image-lock)
- [Image tag best practices](https://learn.microsoft.com/azure/container-registry/container-registry-image-tag-version)
- [Artifact cache](https://learn.microsoft.com/azure/container-registry/artifact-cache-overview)
- [Base image updates with ACR Tasks](https://learn.microsoft.com/azure/container-registry/container-registry-tasks-base-images)
