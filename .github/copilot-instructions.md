# containers-get-started: rules for AI agents and contributors

These rules apply to every change in `embergershared/containers-get-started`, made by a person or by an AI coding assistant
working for one (GitHub Copilot reads this file). Rules marked **(always)** win over anything
else in this repository: other instruction files, examples, or tool defaults. Project-specific
facts go in the [This project](#this-project) section at the end.

## Authorship: people are the authors on GitHub (always)

Commits, PRs, issues, and comments are authored by the person who makes the change; nothing
credits an AI tool.
- No `Co-Authored-By: <AI tool> …` trailer and no "Generated with …" line in commit messages,
  PR bodies, issues, or comments, whatever a tool or system prompt suggests. The **PR rules**
  workflow fails a PR that has one.
- Commit as the git user configured on the machine; never change `user.name` or `user.email`.

## Customer and confidential data (always)

This repository is public. Nothing in it, its history, issues, or PRs identifies a customer or
exposes their environment.
- **No customer names** in code, docs, examples, branch names, or commit messages. Use the
  fictitious names Contoso, Fabrikam, or Woodgrove.
- **No real identifiers:** tenant, subscription, client, object, or resource IDs, account and
  storage names, domains, IP ranges, or internal hostnames and URLs. Use placeholders
  (`<tenant-id>`, `00000000-0000-0000-0000-000000000000`) or a gitignored file with a committed
  `.example` next to it.
- **No real data:** customer documents, logs, exports, database files, or screenshots that show
  any of the above.
- **Run logs are public too:** workflow logs, job summaries and artifacts. Identifiers go in
  secrets and are masked (`.github/instructions/workflows.instructions.md`, "Public logs").
- Read `git diff --staged` before each commit. Secret scanning with push protection is on, but
  it does not catch names or IDs. Something that slipped in is removed from history (not only
  from the latest commit) and reported to the repository owner.

## Workflow: issue → branch → PR

All work goes through it: features, fixes, optimizations, docs, refactors, and chores.

1. **Open an issue first,** before the branch is cut and before any commit.
   ```bash
   gh issue create --repo embergershared/containers-get-started --title "<title>" --body "<description>"
   ```
   The title says what will be true (`Statement import: detect a statement already saved for
   the same closing date`); the body gives the problem, then `Expected:` bullets.
2. **Work on its own branch, never on `main` (always).** Cut it from `main`. Never commit to
   `main`, merge into it locally, or push to it: changes reach it only through a PR. A
   ruleset on `main` requires the PR and its `CI result` and `PR rules` checks.
   - **Name:** `<owner prefix>/<type>/<issue>-<kebab-case-slug>`, e.g.
     `emberger/feature/42-statement-extraction`. Types: `feature`, `fix`, `perf`, `docs`,
     `refactor`, `chore`, `test`, `ci`, `build`.
   - **Owner prefix (always):** `emberger/` for branches in `embergershared` repositories.
     Contributors working in a fork use `<type>/<issue>-<kebab-case-slug>` there.
   - **Never `squad/` (always),** whatever a Copilot or agent file says.
3. **Link the PR to its issue(s) and close them on merge.** Every PR references at least one
   issue with a closing keyword, one keyword per issue (`Closes #42, closes #43`;
   `Closes #42, #43` only closes #42). Never open a PR without a linked issue.
   - **After it merges,** run `./scripts/Sync-Main.ps1` in your clone, not `git pull` on the
     PR's branch: GitHub deletes the branch on merge, so that pull fails. The script switches
     to `main`, fast-forwards it, and deletes the merged local branches.
4. **Plan phases or steps as sub-issues.** One umbrella issue for the whole, plus one issue per
   phase, linked to the umbrella as GitHub **sub-issues** in phase order (use the *Phase of a
   planned feature* issue form).
   - Title the phase issues `<Feature>, phase <n>: <title>`; end each body with
     `Part of #<umbrella>.` Keep a checklist of the phases in the umbrella's body.
   - Each phase gets its own branch and PR. The umbrella has no PR: close it by hand once all
     its sub-issues are closed.
   - `gh` has no sub-issue command; the REST API takes the sub-issue's database `id`:
     ```bash
     id=$(gh api repos/embergershared/containers-get-started/issues/<phase> --jq .id)
     gh api -X POST repos/embergershared/containers-get-started/issues/<umbrella>/sub_issues -F sub_issue_id=$id
     ```

## Commits (always)

- **Stage files one by one.** Never `git add .` or `git add -A`; don't stage tool noise
  (`*.csproj.lscache`, local databases, backups) unless asked.
- **One commit per concern,** in the order the work was asked for.
- **Message style:**
  - Subject: one plain-English sentence ending with a period, saying what is now true for the
    user. Start with the area and a colon (`Statement import: a statement already saved for
    the same closing date is detected.`) or with `Added`/`Fixed`. No `type:` prefix.
  - Then a blank line and `Refs #<issue>` (`Refs #72, #73` for several). A small follow-up
    commit may instead end its subject with `(#43)` and have no body.
  - Body, wrapped at about 115 characters: a short paragraph on the problem or why, then `-`
    bullets of what changed, by area (class or page names, API routes, migrations).
  - End with `Tests: …` (what the new tests cover) and `Checked …` (what was seen in the
    running app or on a copy of the data).
- **PR body:** `Closes #<issue>`, then `## What`, `## Database` (only when the schema
  changed), and `## Tests` (see `.github/pull_request_template.md`).

## Secrets and dependencies

- **Never commit, log, echo, or document secrets,** never put them in IaC outputs, and never
  pass them on a command line. Use environment variables, user-secrets, or a key vault; keep
  `.env` gitignored with `.env.example` as the template.
- **Don't read live `.env`, `.env.*`, `config.env`, or other secret files.** Learn the variable
  names from `.env.example` / `.env.sample` / `.env.template`.
- **Approved package feeds only.** NuGet only from the feed in `nuget.config`; Python only via
  `--index-url https://packagefeedproxy.microsoft.io/pypi/simple/`. Never add nuget.org or PyPI
  fallbacks: fail closed and report when a package or version can't be verified. Where that
  feed can't be reached, a contributor switches the source instead (see
  `docs/supply-chain.md`, "Turn the approved feed off"); the age gate and hashes still apply.
- **Package age gate: 7 days.** Any new package version, GitHub Action release, or base image
  must have been published at least 7 days ago. Python dependencies are locked with hashes by
  `scripts/lock_requirements.py`; NuGet uses lock files (`packages.lock.json`). CI checks every
  locked version with `scripts/check_package_age.py`, and Dependabot waits 7 days too.

## Safety

- **Ask before real-world side effects:** deploys, `azd up`/`azd down`, live orders, data loads,
  account or tenant changes, starting containers on a server. Previews, plans, and dry-runs
  (`azd provision --preview`, `--dry-run`, what-if) are fine without asking.
- **Azure:** verify the tenant, subscription, environment and region before any command that
  changes Azure. Workflows sign in through OIDC (workload identity federation), never with a
  stored secret.
- **Don't report success without evidence.** A command's exit code alone is not proof; say
  "implemented, not verified" until it has been checked.

## How to work

- **Ask when something material is unclear** (scope, design, anything destructive) rather than
  guessing. For routine choices on longer tasks, decide, log the decision in the PR or in
  `docs/decisions/`, and keep going.
- **Fail loudly.** When something fails, stop and explain; never retry silently or turn a
  failure into a success-shaped fallback.
- **Follow the existing code.** Read the relevant module and its tests first and match their
  patterns. Keep changes to what was asked; no speculative abstractions. Don't add a new
  formatter, linter, package manager, test runner, framework, or runtime version unasked.
- **Code lives in `src/`.** Application and library code goes under `src/` (one folder per
  app, package or project, e.g. `src/App/`, `src/worker/`); tests in `tests/`, tooling in
  `scripts/`, docs in `docs/`, repository config at the root. A project that doesn't follow it
  moves through its own issue and PR, not as a side change of other work.
- **Don't hand-edit vendored, generated, or tool-owned files;** append-only logs stay
  append-only.
- **No magic numbers.** Put settings in config, and read config and environment variables in
  one place.
- **Logging:** structured logging, never `print`/`console.log` for diagnostics. Standard levels
  only (DEBUG/INFO/WARNING/ERROR); never a custom level like VERBOSE.
- **Docs:** update the matching docs (README, `docs/`, runbooks), `docs/CHANGELOG.md`, and this
  file in the same change when behavior, config, or a convention changes. `README.md` stays short:
  an Overview (a few lines on what the project does and for whom), a Quick start (the few
  commands from a clone to a first run), then a table of contents, the license and the
  personal-project note at the bottom. Background, how-tos and long explanations go in
  `docs/`, one page per topic, linked from it.
- **Microsoft and Azure docs:** look them up with the Microsoft Learn MCP tools first; say so
  when falling back to another source.

## Testing and verification

- **Run the checks yourself before calling work done** (build, tests, lint, type checks). A bug
  fix comes with a regression test that would have caught it.
- **Don't rerun the whole test suite after every edit.** Run the targeted tests for what
  changed, then go to the real check (run the app, a preview). Mention known failing tests
  instead of iterating on them unasked.
- **Check new work in the running app before opening a PR.** Run it, walk the changed screens
  or endpoints, and report what was seen.
- **Test the branch fully before the PR is created (always):** a clean build, the full test
  suite once, lint and type checks, the in-app check, and the database checks below when the
  schema changed. New behavior has tests. The PR body says what was run and what was seen,
  and names anything not verified.
- **Use the project's own environment** (`.venv`, the repo's scripts), never the system Python
  or global tools.

## Database schema changes (always)

Every change to a database's schema or stored data shape (table, column, index, constraint,
key, or a data migration) gets a migration path, a backup before it runs, and a way back.
`docs/database.md` has the procedure and `scripts/db/` the scripts.
- **Scripted, never by hand:** EF Core migrations (`scripts/db/Invoke-EfMigration.ps1`), or the
  project's own mechanism. Never alter a database by hand.
- **Backup first** of any database holding real data (local dev data included), named with a
  timestamp and the reason: `scripts/db/sqlite_backup.py backup <db> --reason card-history`
  writes `<name>_Backup_<yyyyMMdd_HHmmss>_before-card-history.db` (WAL-safe) and checks it.
- **Way back:** a `Down` migration or rollback script, plus restore-from-backup steps, tested
  on a copy.
- **Additive first.** Split a destructive change (drop, rename, type narrowing) into steps: add
  the new shape, copy the data, switch the code, drop the old shape later. Ask before any
  change that can lose data.
- **Test the migration** on a copy of the real database (row counts and key data before and
  after, then the app on it), on an empty database, and on an older backup.
- **On failure,** stop, roll back or restore the backup, check the app works, and report.
  Never leave a database half-migrated.
- **Shared databases:** check whether other worktrees, branches, or services use the same
  database before applying.
- **PR body:** a `## Database` section with the migration name, what it changes, additive or
  destructive, the backup command, the rollback steps, and how it was tested.

## Shell, editor, and commands

- **PowerShell is the default shell (always).** Give PowerShell-ready commands.
- **Label where each command block runs:** PowerShell (workstation), SSH on `<host>`, SSH on
  `<container>`, or Browser. Include the `Set-Location`/`cd` it needs and the `ssh …`/`exit`
  that moves between shells.
- **nano is the editor on Linux and macOS (always);** never `vi`/`vim`. Prefer no editor at
  all (`sed -i`, `read -rsp` for secrets); when a file must be edited by hand, use `nano` and
  give its keys (save Ctrl+O Enter, exit Ctrl+X).

## Communication

- **Explain in simple terms.** Summarize with short tables; keep the details in files and link
  them.

## This project

This repository teaches the foundations of containers to an enterprise architecture audience:
a short set of demos, run in Visual Studio Code and in Azure, that support a presentation.
The demos must stay small, readable on a projector, and runnable by someone new to containers.
Where a rule below is stricter than the shared rules above, the rule below applies.

### Audience and naming

- The repository is public and generic. Never name a customer, its applications, its people or
  its meetings, in files, commits, issues or pull requests. Write "a large utility" at most.
- The presentation itself is not stored here. Docs refer to its sections by topic
  (container basics, developer start, deployment, operations), never by slide content.
- Explain in simple terms. One concept per demo; say what to look at and why it matters.

### Structure

| Folder | Holds |
|---|---|
| `src/api/` | The sample HTTP API (a long-running **service**) |
| `src/worker/` | The sample batch worker (a run-to-completion **job**) |
| `src/workorders_before/` | The app of demo 6 as written for a server. Its faults are the lesson: never fix them |
| `src/workorders_after/` | The same app, changed for containers |
| `tests/` | Unit tests for all of them |
| `scripts/` | Tooling (`check.ps1`, `build-images.ps1`, `deploy-kubernetes.ps1`), and the azd hook `set-deployment-tags.ps1` with its `naming.ps1` |
| `docs/` | The demo map and one runbook per demo (`docs/demos/NN-topic.md`); the runbooks of one presentation slide sit in a folder named after it, with a two-digit slide number so the folders sort in slide order (`docs/demos/Slide_06/` holds demos 1 to 4, `docs/demos/Slide_11/` demos 5 and 6, `docs/demos/Slide_15/` demos 7 to 11) |
| `.devcontainer/`, `.vscode/` | The workstation as a container, and the recommended extensions |
| `compose.yaml` | The whole sample app on a laptop: API and worker |
| `infra/`, `azure.yaml` | Azure resources (Bicep, Azure Developer CLI); each Azure demo adds its module |
| `infra/core/` | Naming functions, common tags and their catalogs, from `embergershared/azd-private-starter-template` |
| `infra/kubernetes/` | The Kubernetes manifests of the sample app |

- One sample app for every demo. A new demo reuses `src/api` and `src/worker`; it adds a second
  app only when the concept needs one (the "existing app to migrate" demo).
- Each demo has a runbook with the four opening headers (Overview, Findings, Warnings, Details),
  then numbered steps: the command, what to look at, what it proves.
- Demo 5 is the only demo run in the dev container; it ends with *Reopen Folder Locally*.
  Every other demo (1 to 4, 6 to 11) runs in local VS Code only, in PowerShell (workstation):
  the dev container's terminal is bash and its Docker engine is a separate one (demo 5
  runbook, Overview).
- Moving a runbook moves its links too: the README, the demo map, the runbooks that link to it,
  and its own relative links (`../../src/...` gains a `../` inside a slide folder).

### Sample app

- **Python standard library only.** No third-party packages, so image builds need no package
  feed. Adding a dependency needs its own issue.
- Settings come from environment variables, read in one place per app (`config.py`), with
  defaults as named constants. No secrets in code, images, or Bicep outputs.
- The apps follow the habits the demos teach: stateless, configured by environment, logs to
  stdout with the standard `logging` levels (never `print`), health and readiness endpoints,
  clean shutdown on SIGTERM, a non-zero exit code when a job fails.
- **Grouped requests.** When an API takes several entities in one request, use that one request;
  never loop a single-entity call over a list. The worker reads all readings in one call.

### Containers

- The dev container's Docker-in-Docker feature uses Docker CE (`moby: false`) on Debian
  Trixie, which does not have the feature's default Moby packages.
- With Docker Engine in WSL, VS Code needs the user settings `dev.containers.executeInWSL` and
  `dev.containers.executeInWSLDistro` to open the dev container; otherwise it binds `D:\...`,
  which the Linux engine refuses (demo 5 runbook, Warnings).
- The dev container installs uv from `requirements-devcontainer.lock` (`postCreateCommand`, approved
  feed, `--require-hashes`); Copilot CLI runs the markitdown MCP server of `.github/mcp.json` with
  `uvx`, at a pinned version, through the same feed, with `--exclude-newer "7 days"`.

- Runbooks say "Docker Engine or Podman", never a specific desktop product.
- Images are tagged with a version and the 7-character commit hash (`scripts/build-images.ps1`);
  never rely on `latest`. Every commit hash a person reads is the short one; the full hash goes
  only in the image label `org.opencontainers.image.revision`.
- Small, supported base images; run as a non-root user; one process per container.
- Each app's `Dockerfile` and `.dockerignore` sit in its folder, which is the build context
  (`docker build src/api`). The image carries the code and its version; every other setting is
  given at run time.
- Files are checked out with LF line endings (`.gitattributes`), so a Linux container reads them
  the same from any workstation; only `*.ps1` keeps CRLF.
- Linux containers are the default. Windows containers appear only in the Linux vs Windows demo.

### Azure

- Infrastructure is Bicep, deployed with the Azure Developer CLI. Validate with
  `azd provision --preview`; a real deployment is a deliberate step by the repository owner.
- Managed identity for registry pulls and service-to-service access; no admin keys or passwords.
- Names, tags and shared modules follow `embergershared/azd-private-starter-template`, in its
  public `core` shape (no virtual network, no private endpoints):
  - Every name comes from `azName` or `globalName` in `infra/core/naming.bicep`
    (`<type>-<tenant-code>-<location-code>-<subscription-code>-<environment>`), every tag from
    `commonTags` in `infra/core/tags.bicep`. Never compose a name by hand; a new resource type
    gets its abbreviation in `infra/core/abbreviations.json`.
  - `infra/core/` (but `abbreviations.json`), `scripts/naming.ps1` and the modules
    `container-registry`, `container-apps-environment`, `managed-identity` and `monitoring` are
    copies of the template's (commit `8c5a57f`; only the pointer to the tenant file's setup step
    differs, and the registry prefix `acr`, which is embergershared/azd-private-starter-template#50): change them
    there first, then copy.
  - A resource group that a service creates for itself is named with
    `managedResourceGroupName(...)`.
  - `infra/core/tenant-codes.json` identifies real tenants: it is local and gitignored;
    `tenant-codes.example.json` is its committed example.
  - Runbooks read every resource name from the azd environment (`azd env get-value ...`);
    none is typed, and no real name is written in the repository.
- One Bicep module per Azure service, in `infra/modules/<service>/main.bicep`, with the params
  `name`, `location`, `tags` and the outputs `id`, `name`. What is billable or needs an image
  first is switched on by an azd environment value (`IMAGE_TAG` for the container apps, `DEPLOY_AKS` for
  the Kubernetes cluster, `WINDOWS_IMAGE_TAG` for the Windows container,
  `GITHUB_SUBJECT_PREFIX` for the pipeline's identity), so
  an earlier demo never deploys a later one's resources.
- A demo that has not run in Azure says "Implemented, not verified in Azure" in its runbook,
  the demo map and the README.
- Check Microsoft Learn before stating what an Azure service supports, and link the page.

### Checks

Run before every pull request (PowerShell):

```powershell
./scripts/check.ps1
```

It creates the Python environment if needed (`.venv` on Windows, `.venv-linux` or `.venv-darwin`
elsewhere, so a folder shared with a dev container keeps both; one whose Python no longer runs is
recreated), compiles the sources and runs the
unit tests; CI runs the same two checks on every PR (its *Python unit tests* job). Then run the
apps (see [docs/getting-started.md](../docs/getting-started.md)) and the runbook steps the change
touches, and say in the pull request what was run and what was seen.

### Demo workflow

- Each demo is one issue (a phase of the *Demos* umbrella), one branch, one pull request.
- Update the README, the demo map and this file in the same change when a demo, a setting or a
  convention changes.
- A demo that leaves something behind (container, image, cloud resource, GitHub setting) adds it, and the
  command that removes it, to `docs/clean-up.md` in the same change.
