# Facilitator: Azure DevOps for the groups

What has to be in place before lab 1, and what to run at the start of every session. Participants only need their lab sign-in.

## Layout

| Piece | One per | Why |
| --- | --- | --- |
| Azure DevOps **organization** | group | Each organization has its own free self-hosted parallel job and its own free Basic users, so groups never queue behind each other, and a group sees only its own work |
| **Project**, repository, pipeline, variable group `azure-lab` | group (inside its organization) | The group's code, its pipeline and the Azure values it deploys with |
| **Agents** | organization, all in one resource group in one Azure subscription | A Container Apps job: a fresh container per pipeline job, scaled to zero between runs, no Azure identity of its own |
| **Group leads** | two per group | Project Administrators: fill in `azure-lab`, approve pull requests, permit resources |

The pipeline deploys into the **driver's** lab subscription with the driver's service principal, so nothing a group runs touches another group's subscription or the agents' subscription.

## 1. Organizations (once, in the browser)

Azure DevOps cannot create organizations from a script. For each group, at `https://aex.dev.azure.com/me`, signed in with the owner account: **Create new organization**, then in it:

- Organization settings → **Microsoft Entra**: connected to the lab directory, so lab sign-ins work.
- Organization settings → Policies → **Allow public projects**: off.
- Optional: request the free Microsoft-hosted parallel job, to have a fallback for the agents.

Do not put the case names in the organization names: use a group letter.

## 2. Projects, repositories, pipelines, leads (script, once)

The setup script (kept with the facilitator's materials, outside this repository, because it holds the case names) does, per group:

| Step | Result |
| --- | --- |
| Project | `Group <G> - <case>`, private, with a one-line description of the case |
| Repository | Seeded with the starter app: the Meridian session 3 app plus the pipeline files from [`starter/`](starter/), with a README and its architecture |
| Branch policies on `main` | Pull request required; one approval, not the author's; a lead (Project Administrators) required; the `Test` stage must pass; no force push |
| Variable group `azure-lab` | `GROUP` set; the leads fill in the driver's `AZURE_*` values in lab 1, step 0 |
| Pipeline | From `azure-pipelines.yml`, on the agent pool `Default` |
| Members | Lab sign-ins from the participant list: leads as Project Administrators, everyone else as Contributors, Basic access |

Re-running it fills in only what is missing: add members as their lab sign-ins come in.

## 3. Agents (start of every session)

The lab subscription is cleared between sessions, and the agents live in one, so they come back at the start of each session with one script (also outside this repository). It signs in to the agents' subscription, rebuilds the agent image if the registry is gone, and for every organization registers a placeholder agent in `Default` and an on-demand agent job. About 10 minutes with a rebuild, 1 to 2 minutes per organization without.

The script asks once for a personal access token (all accessible organizations, scope **Agent Pools: Read & manage**, valid until the programme ends) and keeps it encrypted for the facilitator's Windows user.

Check: in each organization, Organization settings → **Agent pools → Default → Agents** lists `placeholder` (offline). Queue any pipeline: an agent appears within about 30 seconds.

## 4. Before lab 1, each session

- [ ] Agents started (step 3), no failures in its summary
- [ ] Every participant can open their organization with their lab sign-in
- [ ] Each group knows its two leads and today's driver
- [ ] Drivers have run `azure-up`

```
driver's laptop --git push branch--> Azure DevOps: pull request --Tests on an agent--> lead approves --> Complete
                                                       main: Test -> Deploy -> Smoke   (agents in the agents' subscription)
                                                                    |
                                                                    +--> driver's lab subscription: registry, Container App
```
