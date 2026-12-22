# Facilitator: GitLab set-up before session 4

The layout: **one project per group** directly under the programme's group, **its own Azure credentials on each project**, and **one shared runner** for the whole programme.

Participants are **Developers** on their own project. Developers cannot add CI/CD variables, change runner settings or change branch protection, so everything on this page is done once by the group Owner (the facilitator) before the session. Participants then only push.

Check every step with the facilitators' reference project first (`pwc-fde-programme/reference-app`): if its pipeline passes, the groups' will too.

## 1. Projects and members

| Item | Setting |
| --- | --- |
| Group | `pwc-fde-programme`, Private. Facilitators and coordinator: **Maintainer** on the group |
| Projects | One per group, directly under the group, Private, created empty: **untick** "Initialize repository with a README". Name: `Group <G> - <case name>`; path: `group-<g>-<case-slug>`; description: one line on the case's use case. Keep the case names and descriptions in GitLab only, not in this public repository |
| Participants | **Developer** on their own project only (project → Manage → Members → Invite), never on the group, so groups cannot see each other's projects |

Members can be added any time before the group's first push.

## 2. Let the group push to `main`

The pipeline deploys only from `main`, and the Azure variables are *protected*: GitLab passes them only to jobs on a protected branch. So `main` stays protected, but Developers may push to it.

In each project: Settings → Repository → **Protected branches** → `main`:

| Setting | Value |
| --- | --- |
| Allowed to merge | Developers + Maintainers |
| Allowed to push and merge | Developers + Maintainers |
| Allowed to force push | Off |

If the group's default branch protection is "Fully protected", the project starts with `main` pushable by Maintainers only: change it as above.

## 3. CI/CD variables, on each project

Each project gets its own Azure credentials: the service principal from the vLabs access page of the person who runs `azure-up` for that group (the driver), because the pipeline deploys into the subscription where `azure-up` created the group's model and search.

Project → Settings → CI/CD → **Variables** → Add variable. Environments: **All (default)** for every variable; a variable scoped to another environment does not reach the deploy job.

| Key | Value, from the driver's vLabs access page | Protect | Mask |
| --- | --- | --- | --- |
| `AZURE_CLIENT_ID` | `clientId` | ✓ | |
| `AZURE_TENANT_ID` | `eaTenantId` | ✓ | |
| `AZURE_SUBSCRIPTION_ID` | `eaSubscriptionGuid` | ✓ | |
| `AZURE_CLIENT_SECRET` | `secretKey` | ✓ | ✓ |
| `GROUP` | the group's letter, `a` … `e` | | |

`GROUP` overrides the `GROUP: "a"` default in `.gitlab-ci.yml`, so participants never edit it. If the group changes its driver, replace the four Azure values with the new driver's.

Never put these values in a file, a chat or a screenshot. If a secret is exposed, ask vLabs to rotate it and update the variable.

## 4. The runner: gitlab.stackroute.in's standard runner

All jobs run on the instance's standard (shared) runners, managed by StackRoute. Nothing runs on a facilitator's or participant's laptop.

1. `pwc-fde-programme` → Settings → CI/CD → **Runners**: turn on **Enable instance runners for this group**. All five projects and `reference-app` inherit it; check that no project has turned it off. One shared runner serves the whole programme.
2. Under Build → **Runners** (on the group), at least one instance runner shows **online**. Note its **tags** and **executor**.
3. Confirm with StackRoute, once:
   - the executor is **Docker**, and jobs may use the public images `python:3.12-slim` and `mcr.microsoft.com/azure-cli:latest` (some runners only allow listed images);
   - the runners have outbound HTTPS to `management.azure.com`, `login.microsoftonline.com`, `*.azurecr.io`, `*.azurecontainerapps.io`, `*.openai.azure.com`, `*.search.windows.net`, `pypi.org`, `files.pythonhosted.org`, `mcr.microsoft.com` and Docker Hub;
   - whether they run untagged jobs. If they need a tag, set it in the starter's `.gitlab-ci.yml` (`default: tags: [<tag>]`) before groups copy it.

No Docker-in-Docker is needed: the image is built in Azure, not on the runner.

If you registered a temporary runner on your own laptop to try `reference-app`, delete it (reference-app → Settings → CI/CD → Runners) and run the reference pipeline once more on the standard runner: that run is the real proof for the groups.

## 5. Check, per group, before the session

- [ ] The group's project exists, empty, named `Group <G> - <case name>` with its one-line description
- [ ] Participants listed as Developer on their group's project; each can sign in and has a personal access token with `write_repository`
- [ ] `main` protected, push allowed for Developers + Maintainers
- [ ] The four Azure variables (from that group's driver) and `GROUP` set on the project
- [ ] Instance runners enabled, and one shows **online** under the project's Settings → CI/CD → Runners
- [ ] `reference-app` pipeline passed today **on the standard runner**, after `azure-up`

## What happens on a push

```
participant laptop            gitlab.stackroute.in                    Azure (rg-fde-group-<g>)
git push  ───────────────►  pipeline on main
                            test    pytest
                            deploy  runner signs in as the service principal
                                    finds the model and search azure-up made ───► reads names and keys
                                    builds the image, runs the app        ───► registry, Container App
                            smoke   /health and smoke.json            ───► live URL
```
