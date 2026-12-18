# Demo 10: CI/CD for containers

## Overview

| Item | Value |
|---|---|
| Concepts | Build once; tag with the commit; test the image, not only the code; scan; promote the same image; sign in without a password |
| Presentation section | Deployment, operations |
| Runs on | GitHub Actions, then Azure Container Registry and Azure Container Apps |
| Needs | [Demo 7](07-service-and-job.md) deployed; GitHub CLI, Azure CLI, Azure Developer CLI, PowerShell 7; admin rights on the GitHub repository |
| Files | [.github/workflows/containers.yml](../../../.github/workflows/containers.yml), [scripts/test-images.sh](../../../scripts/test-images.sh), [scripts/deploy-images.sh](../../../scripts/deploy-images.sh), [infra/modules/pipeline-identity/main.bicep](../../../infra/modules/pipeline-identity/main.bicep) |
| Time | 20 minutes, plus the setup before the session |

| Job | When | What it does | Azure |
|---|---|---|---|
| Build, test and scan the images | Every pull request, and `main` | Tests the code, builds each image once, runs both as containers, scans them | No |
| Push, and deploy without traffic | `main`, once switched on | Pushes the tested images, deploys a revision that gets no traffic, calls it | `staging` |
| Give the traffic to the new revision | After the job above | Moves the traffic, calls the public address, updates the two jobs | `production` |

| What is specific to containers | In this pipeline |
|---|---|
| The image is what gets deployed, so it is what gets tested | `test-images.sh` runs the images: version, user, the worker against the API, a clean stop |
| It is built once | The deploy job pushes the files the first job saved; nothing is built again |
| Its tag says where it comes from | The short commit hash, in the tag and in the version the API reports |
| It carries an operating system | The scan looks at the packages of the base image too, not only at the code |
| It has no settings inside | The same image goes to every environment |

## Findings

- **Promotion moves traffic, not files.** What production runs is the image that was tested,
  scanned and tried, not a rebuild that should be the same.
- **A version can be live for the team before it is live for everyone.** A revision without
  traffic has its own address.
- **No password is stored.** GitHub proves which repository and environment a job runs for, and
  Azure exchanges that proof for a short-lived token.
- **The pipeline can do little.** Its identity pushes to one registry and updates the apps of
  one resource group. It cannot create infrastructure or give rights.

## Warnings

- **The whole pipeline ran on 2026-12-16,** from the merge to the new version in production in under
  4 minutes, then the rollback of step 6. Not tried: the approval by a person (step 5). After
  step 7, `azd provision` was only previewed: it keeps the new tag.
- **The previous revision keeps running after a promotion,** ready for a rollback: two copies of the
  API are billed instead of one, until the next `azd provision` goes back to one revision.
- **A rollback moves the API only.** The two jobs stay on the new tag; redeploy or update them if the
  fault is in the worker.
- **Deployment is off by default:** the two deploy jobs are skipped until the repository variable
  `CONTAINERS_DEPLOY_ENABLED` is `true`. Once on, every merge to `main` deploys.
- **`staging` is a revision of the same app, not a second environment.** It shares the app's
  settings with production. A real system usually has a separate environment too.
- **`azd provision` puts back the tag in `IMAGE_TAG`,** and one revision at a time. Set
  `IMAGE_TAG` to the deployed tag first (step 7).
- **A scan can fail with no change in the code:** a flaw was published since the last run. Only
  serious flaws that have a fix stop the build; rebuild on the updated base image.
- **The first scan failed, for good reasons** (2026-12-15): five flaws came with `pip`, which the app
  never uses, so both Dockerfiles now remove it. Nine were in Debian packages of the base
  image, fixed by Debian but not yet in `python:3.13-slim`: both Dockerfiles now add Debian's fixes.
- **Those fixes are taken as of a date,** `DEBIAN_SNAPSHOT` in both Dockerfiles, from Debian's archive
  (`snapshot.debian.org`): each build gets the same ones, and none younger than the 7 days this
  repository asks for. When the scan names a newer fix, set a date that has it and is 7 days old.
- **A fix can be too recent for that rule.** On 2026-12-16 the scan named a flaw in `passwd`, fixed by
  Debian hours before. The images need that package only to create the `app` user, so both
  Dockerfiles now remove it afterwards, with `login`, `login.defs` and `adduser`. What is not in the
  image needs no fix; a package the app does need would have to wait, or get an exception.
- **This workflow is not a required check.** The ruleset requires `CI result`, which belongs to
  another workflow: a red container build is visible on the pull request, but does not block it.

## Details

All commands: PowerShell (workstation) from the repository root, in local VS Code, not in the
dev container (demo 5, Overview).

### Setup, once, before the session

1. **Create the identity.** Read how GitHub names the repository in its tokens, never compose it:
   new repositories have their number in that name.

   ```powershell
   $repo = gh repo view --json nameWithOwner --jq .nameWithOwner
   ```

   ```powershell
   azd env set GITHUB_SUBJECT_PREFIX (gh api "repos/$repo/actions/oidc/customization/sub" --jq .sub_claim_prefix)
   ```

   ```powershell
   azd provision --preview
   ```

   ```powershell
   azd provision
   ```

   - Look at: the preview does not list the identity and its roles; they are created all the same.
     `azd env get-value PIPELINE_CLIENT_ID` gives a value once they are.

2. **Create the two GitHub environments,** open to `main` only.

   ```powershell
   foreach ($name in 'staging', 'production') { gh api -X PUT "repos/$repo/environments/$name" -F 'deployment_branch_policy[protected_branches]=false' -F 'deployment_branch_policy[custom_branch_policies]=true' --silent; gh api -X POST "repos/$repo/environments/$name/deployment-branch-policies" -f name=main --silent }
   ```

   To have a person approve each promotion: **Settings → Environments → production → Required
   reviewers** (browser).

3. **Store the identifiers as secrets.** None is a password, but the run logs are public and
   GitHub hides secrets there. Each value goes through the pipe, not on a command line.

   ```powershell
   azd env get-value PIPELINE_CLIENT_ID | gh secret set AZURE_CLIENT_ID --repo $repo
   ```

   ```powershell
   az account show --subscription (azd env get-value AZURE_SUBSCRIPTION_ID) --query tenantId --output tsv | gh secret set AZURE_TENANT_ID --repo $repo
   ```

   ```powershell
   foreach ($name in 'AZURE_SUBSCRIPTION_ID', 'AZURE_RESOURCE_GROUP', 'AZURE_CONTAINER_REGISTRY_NAME', 'CONTAINER_APP_NAME', 'CONTAINER_APPS_JOB_MANUAL_NAME', 'CONTAINER_APPS_JOB_SCHEDULED_NAME') { azd env get-value $name | gh secret set $name --repo $repo }
   ```

4. **Switch the deployment on.**

   ```powershell
   gh variable set CONTAINERS_DEPLOY_ENABLED --body true --repo $repo
   ```

### Steps

1. **Read the workflow.** Open `.github/workflows/containers.yml`.

   - Look at: one job builds; the two others have no `docker build`. Only they may ask for an
     Azure token (`id-token: write`).
   - Proves: build once, then promote.

2. **Run the image tests on the laptop,** in a Linux shell (WSL).

   ```powershell
   pwsh scripts/build-images.ps1 -Version 0.1.0
   ```

   ```powershell
   wsl -d Ubuntu-24.04 -- bash scripts/test-images.sh 0.1.0
   ```

   - Look at: `Both images work: version 0.1.0, user app, clean stop.`
   - Proves: the pipeline has no magic; the same script runs anywhere Docker does.

3. **Open a pull request** that changes a line of `src/api`, and open its checks.

   ```powershell
   gh pr checks --watch
   ```

   - Look at: the images are built, tested and scanned; the two deploy jobs are skipped.
   - Proves: a proposal is tested as a container, with no access to Azure.

4. **Merge it, and follow the run.**

   ```powershell
   gh run list --workflow containers.yml --branch main --limit 1
   ```

   - Look at: `Deployed a revision of ... without traffic.` then `Version ... answers.`
   - Proves: the new version runs in Azure, and users still get the old one. With no reviewer set,
     the promotion follows at once: on 2026-12-16 the public address changed 28 seconds
     after the new version first answered.

5. **Promote.** Approve the `production` job if reviewers are set, then call the public address.

   ```powershell
   Invoke-RestMethod "$(azd env get-value API_URL)/"
   ```

   - Look at: the version is the short hash of the merged commit.
   - Proves: from the running app back to the exact source, with no guess.

6. **Roll back.** The previous revision is still there: give it the traffic again.

   ```powershell
   $app = azd env get-value CONTAINER_APP_NAME; $rg = azd env get-value AZURE_RESOURCE_GROUP
   ```

   ```powershell
   az containerapp revision list --name $app --resource-group $rg --query "[].{name:name, traffic:properties.trafficWeight, created:properties.createdTime}" --output table
   ```

   ```powershell
   az containerapp ingress traffic set --name $app --resource-group $rg --revision-weight "<previous>=100" "<current>=0"
   ```

   - Look at: the public address answers with the previous version within seconds (0.4 second after
     the command ended, on 2026-12-16). Swap the two weights to return to the new version.
   - Proves: nothing is rebuilt to go back.

7. **Keep the infrastructure in step.** Before the next `azd provision`, tell it which tag runs.

   ```powershell
   azd env set IMAGE_TAG (Invoke-RestMethod "$(azd env get-value API_URL)/").version
   ```

### Switch it off

```powershell
gh variable set CONTAINERS_DEPLOY_ENABLED --body false --repo $repo
```

### Talking points

- The pipeline starts from the same Dockerfile as the laptop: "works on my machine" becomes "the
  same image everywhere".
- A scan on each build is not enough: images that are not rebuilt age. Plan a regular rebuild.
- With a second environment, the same tag is deployed there first; the rule stays the same.

### References

- [Deploy to Azure Container Apps with GitHub Actions](https://learn.microsoft.com/azure/container-apps/github-actions)
- [Sign in to Azure from GitHub Actions with OpenID Connect](https://learn.microsoft.com/azure/developer/github/connect-from-azure-openid-connect)
- [Immutable subjects in GitHub's tokens](https://learn.microsoft.com/entra/workload-id/workload-identities-github-immutable-subjects)
- [Traffic splitting in Azure Container Apps](https://learn.microsoft.com/azure/container-apps/traffic-splitting)
