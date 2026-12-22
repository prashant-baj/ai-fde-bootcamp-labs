# Session 4 Azure labs

Session 4 finishes what session 3 started, then adds retrieval. Three pieces of hands-on work, in this order:

| # | Work | When | Time |
| --- | --- | --- | --- |
| 0 | **Your tool, your data, your code rule**: [session 3, lab 1, parts D and E](../../session-03-prompting-tools-and-a-first-deployed-endpoint/azure-lab/lab-1-local.md#part-d-your-tool-your-mock-data-your-code-rule-20-min), if your group has not finished them | Workshop 1 | 20 min |
| 1 | [**An Azure DevOps pipeline for the app you already have**](lab-1-pipeline.md): your app in the group's repository; tests on every pull request, a lead approves, every merge deployed and smoke tested | In the session | 20 min (a lead fills in the variable group during workshop 1; the deploy runs in the background) |
| 2 | [**Ground the answers in the client's documents**](lab-2-retrieval.md): ingest, index, cite, and retrieval as a second tool; shipped by the same pipeline | In the session, plus golden questions over the break | 55 min |

**Facilitators:** the organizations, projects, leads and agents: [facilitator-azure-devops-setup.md](facilitator-azure-devops-setup.md). Start the agents at the start of every session.

## What is going on, lab by lab

| | Where it runs | Who signs in to Azure | What you end with |
| --- | --- | --- | --- |
| **Start of session: `azure-up`** | Your laptop | You, the lab user (`az login`) | The model (`chat`, `embed`), search and Document Intelligence in `rg-fde-group-<g>`, with fresh names; `.env` written for local runs |
| **Workshop 1** | Your laptop | You, keyless, through `.env` | Your own tool, mock data and code rule, tested locally |
| **Lab 1: Azure DevOps pipeline** | An agent, started by a pull request (tests only) or a merge to `main` (test, deploy, smoke) | The pipeline's **service principal**: the driver's values in the variable group `azure-lab`, entered by a lead | The app in Container Apps at a public URL; a pull request with a failing test cannot reach `main` |
| **Lab 2: retrieval** | Ingestion on your laptop; the app via the same pipeline | You for ingestion (keyless search); the service principal for the deploy | Your documents indexed; `/ask` with citations; `search_documents` as a second tool; shipped by a pull request |

Two identities, on purpose: **you** create and use the AI services from your laptop; **the pipeline** deploys the app with its own identity, so a deploy never depends on anyone's personal sign-in.

Your code lives in your group's Azure DevOps project, in your group's own organization: the link comes with your invitation. Changes reach `main` only through pull requests that a group lead approves. `.env` and `logs/` never leave your laptop. Names follow the pattern from session 3:


| Thing | Name |
| --- | --- |
| Resource group | `rg-fde-group-<g>` |
| Model resource (one per person) | `aoai-fde-group-<g>-<initials>-<run>`, deployments `chat` and `embed` |
| Search service (one per person) | `srch-fde-group-<g>-<initials>-<run>`, index `group-<g>-index` |
| Document Intelligence (one per person) | `docint-fde-group-<g>-<initials>-<run>` |
| Container App (one per group) | `app-fde-group-<g>` |

`<run>` is four fresh characters chosen by `azure-up` each time it creates a resource. The lab subscription is cleared between sessions, and a name never used before cannot be cached anywhere as "does not exist". You never type these names: `azure-up` writes them into `.env`.

**Every session starts the same way:** `.\scripts\azure-up.ps1 -Group a -Initials pb` (add `-Ingest` from session 5 on). See the [run sheet](starter/README.md).

## Architecture after session 4

![Architecture after session 4](../architecture/session-04.png)

## The starter

[`starter/`](starter/) holds the files you copy into your project. **[`starter/README.md`](starter/README.md) is the step-by-step run sheet for both parts**: setup checks, the pipeline, testing the live app, and the app with retrieval. Nothing in the starter replaces your session 3 code except the `Dockerfile` and `.dockerignore` (lab 2).

| Script | Does |
| --- | --- |
| `azure-pipelines.yml` | Lab 1: the pipeline: `Test` on every pull request and on `main`; `Deploy` and `Smoke` on `main`. Already in your group's repository |
| `scripts/ci-deploy.sh`, `scripts/smoke.py` | The pipeline's deploy and smoke stages |
| `scripts/pipeline.ps1` / `.sh` | The same three stages from a laptop, when Azure DevOps or the agents are not available |
| `scripts/azure-up.ps1` / `.sh` | **Start of every session**: model with `chat` and `embed`, search (keyless), Document Intelligence; waits for DNS; writes `.env`; checks the model. `-Ingest` rebuilds the index |
| `smoke.example.json` | The requests the pipeline checks on the live app |
| `.gitattributes`, `.gitignore`, `.dockerignore` | Unix line endings for the Linux agents; `.env`, `.venv` and `logs/` kept out of Git; `context/` kept out of the image |
| `context/` | Empty folder for your project context: discovery files from sessions 1 and 2, and the judgement log (lab 1, step 2) |

[`pipelines/`](pipelines/) holds the same pipeline for GitLab CI/CD, for comparison.

## Keep it safe

- `.env` holds the model and search keys for the lab accounts. It is never committed, pasted into chat or screenshotted.
- In Azure the keys live only as Container App secrets. The pipeline sets them; nobody types them.
- The pipeline's Azure credentials live only in the variable group `azure-lab`, the secret locked: it can be replaced but never read back.
- Support: your programme coordinator.
