# Session 4 starter: run both parts

Windows PowerShell, from your group's **project folder** (the session 3 app). macOS and Linux: the same steps with the `.sh` scripts, `source .venv/bin/activate` and `/` in paths.

| Part | What runs | Guide with the why |
| --- | --- | --- |
| 1. The pipeline | Your session 3 app in your group's Azure DevOps repository; every pull request is tested and approved by a lead, and every merge is deployed to Azure Container Apps and checked at its URL | [lab 1](../lab-1-pipeline.md) |
| 2. The app with retrieval | The same app with `/ask`, the `search_documents` tool and your index; then shipped by the pipeline | [lab 2](../lab-2-retrieval.md) |

Throughout, replace `a` with your group letter and `pb` with your initials.

**Work in your project folder, never in this starter folder.** The copy commands copy *from* here *into* your project. If `Copy-Item` says *"Cannot overwrite the item ... with itself"*, you are in the starter folder: `cd` to your project folder.

Set once per terminal, so the copy commands below work:

```powershell
cd <your project folder>
$S4 = "<path to the labs repo>\session-04-rag-architecture-ingestion-and-indexing\azure-lab\starter"
```

---

## Start of every session: azure-up (each person, 5 to 8 min)

The lab subscription is cleared between sessions, so every session starts by bringing your Azure resources back. One script does it all: resource group, model with `chat` and `embed`, search, Document Intelligence, `.env`, and a model check. Start it while the session opens; it needs no attention until it says `READY`.

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
pytest -q                                   # must be green before anything else

Copy-Item "$S4\scripts\azure-up.ps1", "$S4\scripts\azure-up.sh" .\scripts\     # once; it stays in your project
az config set core.enable_broker_on_windows=false   # sign in through the browser, not the Windows account broker (once per laptop)
az login                                    # approve in Microsoft Authenticator
.\scripts\azure-up.ps1 -Group a -Initials pb
```

Expected ending:

```
==== 5/5 Waiting for the names, then writing .env
waiting for aoai-fde-group-a-pb-k3x9.openai.azure.com in public DNS  ok
...
PASS  Your model works. ...
READY in 6.2 min.
  model   https://aoai-fde-group-a-pb-k3x9.openai.azure.com/  (chat, embed)
  search  https://srch-fde-group-a-pb-k3x9.search.windows.net  (index: group-a-index)
```

**Why the odd names.** Each new resource gets four fresh characters (`k3x9`). A name nobody has used before cannot be cached anywhere as "does not exist", so there is no DNS waiting and no administrator command. You never type these names: `azure-up` writes them into `.env`, and the pipeline reads them from there. Run it again at any time: it keeps what exists and only creates what is missing.

**Keyless.** Your lab user signs in to the model and to search with `az login`; `.env` holds no key for either. Only Document Intelligence still has a key in `.env`.

**From session 5 on**, add `-Ingest` to rebuild your index from `data/docs` in the same run: `.\scripts\azure-up.ps1 -Group a -Initials pb -Ingest`.

The `az config` line makes `az login` open the browser instead of the Windows account pop-up, which can pick the wrong account and fails on the lab's MFA prompt. It is saved in your Azure CLI settings: once per laptop, and it changes nothing in Azure.

| If | Do |
| --- | --- |
| `pytest` fails | Fix it now. The pipeline refuses to deploy with a failing test. |
| `AADSTS50076` (MFA) | `az logout`, then run the `az login --tenant ... --scope ... --claims-challenge ...` command printed in the error. |
| `Not signed in` | `az login` first. |
| `CERTIFICATE_VERIFY_FAILED ... self-signed certificate` (in `az`, `pip` or the app) | Your company network re-signs HTTPS traffic. Run session 1's `readiness\0-fix-certificates.ps1` once, open a new terminal, try again ([details](../../../session-01-customer-discovery-and-problem-framing/azure-lab/README.md#company-network-certificate_verify_failed)). |
| `Search service not created ... only one Free search service` | Tell your programme coordinator. Do not use `-SearchSku basic` yourself: it costs money. |
| `not in public DNS after 4 minutes` | Run `azure-up` again: it keeps what was created and waits again. |
| `The model did not answer` | Read the `FAIL` line above it. A brand-new deployment can take a few minutes: run `azure-up` again. |
| `getaddrinfo failed` later, in the app | Run `azure-up` again. The retrieval code also has a fallback that asks public DNS for Azure names, so lab 2 keeps working. |

---

## Part 1: the pipeline in Azure DevOps

The facilitator has set up your group's organization, project, repository (it holds the starter app, already wired to the pipeline), pipeline and agents. The full guide, with the why: [lab 1](../lab-1-pipeline.md).

### 0. A lead fills in the variable group (3 min)

Project → **Pipelines → Library → `azure-lab`**: `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID` and `AZURE_CLIENT_SECRET` (**locked**) from the **driver's** vLabs access page. `GROUP` is already set. **Save.** Same person as ran `azure-up`.

### 1. Clone the starter app and run it (the driver, 4 min)

Project → **Repos → Files → Clone** → copy the HTTPS address. Next to your project folder:

```powershell
git clone <the HTTPS address> group-repo          # sign in with your lab login ("Use another account")
cd group-repo
Copy-Item "<your project folder>\.env" .
python -m venv .venv; .\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
pytest -q                                          # the starter app, as it is
```

From now on `group-repo` is your project folder: set `$S4` again if you open a new terminal.

### 2. Try the pipeline on the starter app (a lead, 2 min, then 5 to 10 min of pipeline)

Project → **Pipelines → Pipelines** → your pipeline → **Run pipeline** → `main` → **Run**. If it asks for permission: **View → Permit**. `Test` → `Deploy` → `Smoke`; the `Deploy` log ends with `Deployed: https://...`. Carry on with step 3 while it runs. Red at `Deploy`: fix step 0 or `azure-up` now, before you change anything.

### 3. Make it yours (the driver, 3 min)

```powershell
robocopy "<your project folder>" . /E /XD .git .venv logs __pycache__ .pytest_cache `
  /XF .gitignore .dockerignore .gitattributes azure-pipelines.yml deployed-url.txt .env
pytest -q                                          # now your app
```

Delete starter files your app does not use.

| File (already in the repository) | Does |
| --- | --- |
| `azure-pipelines.yml` | The pipeline: `Test` on every pull request and on `main`; `Deploy` and `Smoke` on `main` |
| `scripts/ci-deploy.sh` | The deploy stage: signs in as the pipeline's service principal, finds what `azure-up` created, builds and deploys |
| `scripts/smoke.py` | The smoke stage: `/health` and every request in `smoke.json` |
| `.gitattributes` | Keeps Unix line endings on scripts: the agents are Linux |
| `.gitignore` | Keeps `.env`, `.venv`, `logs/` and `deployed-url.txt` out of Git |
| `.dockerignore` | Keeps `.env`, tests, scripts and `context/` out of the app's image |

### 4. Bring your project context in (3 min)

```powershell
Copy-Item "<where they are>\discovery\*" .\context\discovery\
Copy-Item "<where they are>\judgement-log.md" .\context\
```

Check: `context\discovery\` holds `questions.md`, `evidence-log.md`, `problem-statement.md`, `issue-tree.md`, `task-scorecard.md` and `brief.md`; `context\judgement-log.md` exists. From now on, judgement-log lines go into `context\judgement-log.md`.

### 5. Write your three smoke requests (5 min)

Edit `smoke.json`: one ordinary request, one that your code rule sends to a person, one broken request. Use your own customer ids, wording and field names.

```json
[
  {"name": "ordinary request", "path": "/triage",
   "body": {"customer_id": "<your mock customer>", "email_text": "<a typical message>"},
   "expect": 200, "contains": "\"category\""},
  {"name": "code rule sends it to a person", "path": "/triage",
   "body": {"customer_id": "<your mock customer>", "email_text": "<a message your rule must catch>"},
   "expect": 200, "contains": "\"needs_human\":true"},
  {"name": "broken request is refused", "path": "/triage",
   "body": {"customer_id": "", "email_text": "hello"},
   "expect": 422}
]
```

Check them against your local app first, so a failure later is about Azure, not your requests:

```powershell
uvicorn app.main:app --reload                       # terminal 1
python scripts\smoke.py http://127.0.0.1:8000       # terminal 2: expect SMOKE PASSED
```

### 6. Branch, push, pull request (the driver, then a lead; 4 min, then a few minutes of pipeline)

```powershell
git switch -c lab1-our-app
git add .
git status                           # check: no .env, .venv, logs or deployed-url.txt
git commit -m "Session 4, lab 1: our app, project context and smoke requests"
git push -u origin lab1-our-app
```

**Repos → Pull requests → New pull request** into `main` → **Create**. The **Tests** check runs; a **lead** other than the author clicks **Approve**; then **Complete**. The merge runs `Test` → `Deploy` → `Smoke` on `main`, now with your app. The `Smoke` stage ends:

```
GET /health: ok, prompt v1
PASS  ordinary request  /triage: got 200, ...
PASS  code rule sends it to a person  /triage: got 200, ...
PASS  broken request is refused  /triage: got 422, ...
SMOKE PASSED
```

Everyone else: after the merge, `git clone` the repository too, and work in branches.

### 7. Test the live app (3 min)

The last line of the `Deploy` stage's log is `Deployed: https://...`.

```powershell
$url = "<the URL from the Deploy log>"
python scripts\try.py --url $url --customer <id> --email "<the ordinary message>"
az containerapp logs show -n app-fde-group-a -g rg-fde-group-a --tail 20
```

- The `try.py` answer should match your local run in category and `needs_human`. The wording of the draft may differ.
- The log shows your request arriving.
- Send your URL to another group and call theirs.

**In the Azure portal** (signed in as the driver), open `rg-fde-group-a`: Container App `app-fde-group-a` → **Revisions and replicas** (one revision per deploy, named after your commit) and **Log stream**; the container registry → **Repositories** for the image.

### 8. Watch it refuse (3 min)

```powershell
git switch main; git pull
git switch -c break-a-test
# change an expected value in one test, then:
git commit -am "Break a test on purpose"
git push -u origin break-a-test
```

Open a pull request into `main`. Expected: **Tests** goes red and **Complete** stays unavailable; nothing reaches `main`; the live app keeps running. **Abandon** the pull request.

**Part 1 done when:** `azure-lab` filled in, the starter app deployed by the pipeline, your app and context on `main` through an approved pull request, a green `Test` → `Deploy` → `Smoke` run, the live app answered `try.py`, and a pull request that could not be completed.

**Without the pipeline** (the agents run only while the facilitator's lab is active). The same checks from your laptop, with your own lab sign-in:

```powershell
pytest -q                                           # the Test stage
uvicorn app.main:app --reload                       # terminal 1
python scripts\smoke.py http://127.0.0.1:8000       # terminal 2: the Smoke stage, against your local app
.\scripts\pipeline.ps1 -Group a                    # or all three stages, deploying as you into your lab
```

Changes still reach `main` through a branch and a pull request.

---

## Part 2: the app with retrieval

### 1. Check the retrieval services (1 min)

`azure-up` created them at the start of the session. Confirm `.env` has them:

```powershell
Select-String -Path .env -Pattern 'AZURE_SEARCH_ENDPOINT|EMBEDDING_DEPLOYMENT|DOCUMENT_INTELLIGENCE_ENDPOINT'
```

Three lines with values: carry on. Missing: run `.\scripts\azure-up.ps1 -Group a -Initials pb` again.

### 2. Add the starter files (3 min)

```powershell
Copy-Item -Recurse "$S4\retrieval", "$S4\eval" .
Copy-Item "$S4\app\rag.py", "$S4\app\rag_api.py", "$S4\app\search_tool.py" .\app\
Copy-Item "$S4\tests\test_retrieval.py", "$S4\tests\test_search_tool.py" .\tests\
Copy-Item -Recurse "$S4\data\docs" .\data\
Copy-Item "$S4\data\access-groups.json" .\data\
Copy-Item "$S4\Dockerfile", "$S4\.dockerignore" .            # replaces yours: the image now needs retrieval/
Copy-Item "$S4\prompts\v2-search-section.md" .\prompts\
```

Add these three lines to your `requirements.txt`, then install:

```
azure-search-documents>=11.5
azure-ai-documentintelligence>=1.0
pypdf>=4.0
```

```powershell
pip install -r requirements.txt
```

### 3. Build the index (Meridian samples first, then yours)

```powershell
python -m retrieval.ingest --source data/docs --dry-run      # read the chunks it prints
python -m retrieval.ingest --source data/docs --recreate     # embeds and uploads
```

Expected: the number of chunks and documents, then a JSON summary with the embedding tokens. Note the tokens for your Economics line.

Then replace the samples with your case documents and `data/docs/metadata.json`, and run both commands again.

### 3b. Open what you built, in the Azure portal (8 min)

[lab 2, step 5](../lab-2-retrieval.md#step-5-open-what-you-built-in-the-azure-portal-8-min) has the questions to answer. In short, at [portal.azure.com](https://portal.azure.com) with your lab login:

1. **Resource groups → `rg-fde-group-a`**: the model, search and Document Intelligence that `azure-up` created.
2. **`srch-...` → Indexes → `group-a-index`**: Documents, Storage size, Vector index size; the **Fields** tab (`content_vector`, 512 dimensions; which fields are filterable); **Vector profiles** (HNSW).
3. **Search explorer → View → JSON view**:
   `{"search": "*", "count": true, "select": "source_document,section,version,access_group", "top": 20}`, then
   `{"search": "late delivery credit", "filter": "access_group eq 'all-agents'", "select": "source_document,section,access_group", "top": 3}`, then
   `{"search": "late delivery credit", "select": "section,content_vector", "top": 1}`.
4. **`aoai-...` → Monitoring → Metrics** → *Processed Inference Tokens*, split by deployment: the `embed` line is your ingestion.

Optional, afterwards, to check what you saw: `python -m retrieval.inspect_index` (and `--chunk MSA-Acme-2025.md 2`).

### 4. Connect retrieval to the app

**a. `/ask`.** In `app/main.py`, after `app = FastAPI(...)`, add:

```python
from app.rag_api import router as rag_router
app.include_router(rag_router)
```

**b. The tool.** In `app/tools.py`:

```python
from .search_tool import SEARCH_TOOL, search_documents      # with the other imports
TOOL_DEFINITIONS.append(SEARCH_TOOL)                         # after TOOL_DEFINITIONS = [...]
```

and in `run_tool`, before the last `return`:

```python
    if name == "search_documents":
        return search_documents(str(args.get("query", "")), caller_customer_id)
```

**c. Your case.**
- `data/access-groups.json`: your mock customers and the access groups each may read (the `access_group` values in `metadata.json`).
- `app/search_tool.py`: rewrite the tool's `description` for your documents.
- `Copy-Item prompts\v1.md prompts\v2.md`, paste the section from `prompts\v2-search-section.md` into `v2.md`, and set `PROMPT_VERSION=v2` in `.env`.

**d. Test locally.**

```powershell
pytest -q                                   # all green, including test_search_tool.py
uvicorn app.main:app --reload               # terminal 1
```

In terminal 2:

```powershell
$q = @{ question = "What credit applies to a late delivery?"; access_groups = @("acct-acme", "all-agents") } | ConvertTo-Json
Invoke-RestMethod http://127.0.0.1:8000/ask -Method Post -ContentType application/json -Body $q
```

| Try | Expect |
| --- | --- |
| A question your documents answer | `found: True` and `citations` naming the source and section |
| A question they do not answer | `found: False`, "I could not find this in the documents provided." |
| The first question with only the wider group, e.g. `@("all-agents")` | Restricted passages gone: a different answer, or not found |
| `python scripts\try.py --customer <id> --email "<asks about a term in your documents>"` | `reasons` names the source and section; `logs\usage.jsonl` shows a tool round |

### 5. Ship it through the pipeline (the driver)

Add an `/ask` request to `smoke.json`:

```json
{"name": "cited answer", "path": "/ask",
 "body": {"question": "<a question your documents answer>", "access_groups": ["<a group>"]},
 "expect": 200, "contains": "\"found\":true"}
```

```powershell
pytest -q
git switch main; git pull
git switch -c lab2-retrieval
git add .
git status                           # still no .env, logs or data you should not share
git commit -m "Session 4, lab 2: index, /ask and the search_documents tool"
git push -u origin lab2-retrieval
```

Open a pull request into `main`; a lead approves; **Complete**. The `Deploy` stage finds your search service and passes it to the app, with its key as a Container App secret. Expected: a green pipeline, with four `PASS` lines in `smoke`. Then test the live retrieval:

```powershell
$url = "<the URL from the Deploy log>"
Invoke-RestMethod "$url/ask" -Method Post -ContentType application/json -Body $q
Invoke-RestMethod "$url/health"            # prompt_version should be v2
```

**Part 2 done when:** cited answers and an honest "not found" both locally and at the URL, `search_documents` used by `/triage`, and `checkpoint.md` written with the command that rebuilds your index next session: `.\scripts\azure-up.ps1 -Group a -Initials pb -Ingest`.

---

## If something fails

| Symptom | Fix |
| --- | --- |
| `no .env` from a script | Run it from the project folder. |
| `403` or `401` from search | Entra sign-in not on for the service, or your `az login` expired: run `azure-up` again (it turns sign-in on), and `az login` if asked. |
| `DeploymentNotFound` while embedding | `AZURE_OPENAI_EMBEDDING_DEPLOYMENT` must be `embed`. |
| Every `/ask` answer is "not found" | The access groups you send do not match `access_group` in `metadata.json`. |
| `git push` refused: *TF402455* | You pushed to `main`: push a branch and open a pull request. |
| A run waits for an agent for minutes | The agents run only while the facilitator's lab is active: tell the facilitator, and test from your laptop meanwhile (end of Part 1). |
| *This pipeline needs permission to access a resource* | A lead: **View → Permit**. |
| **Complete** greyed out | Tests not green, or no approval from a lead other than the author. |
| `Deploy`: *set the AZURE_* values in the azure-lab variable group* | A lead fills in `azure-lab` (Part 1, step 0). |
| `Deploy`: *No rg-fde-group-x* or *No model resource* | The driver runs `azure-up` (and `azure-lab` must hold the driver's values), then **Rerun failed jobs**. |
| `Deploy`: *More than one aoai resource* | A lead adds `DRIVER_INITIALS` to `azure-lab`, then **Rerun failed jobs**. |
| `Deploy`: `$'\r': command not found` | Commit `.gitattributes`, then `git add --renormalize .`, commit, pull request. |
| `Smoke`: `/health` never answered | `az containerapp logs show ...`: usually a folder missing from the image (check the `Dockerfile` `COPY` lines). |
| Deployed `/ask` gets `502` | The search service did not exist when the pipeline ran: run `azure-up`, then **Run pipeline** on `main`. |
| Smoke request fails on `contains` | Write it without spaces, as the app returns it: `"needs_human":true`. |

Keep it safe: `.env` holds keys. It is never committed, pasted into chat or screenshotted. Support: your programme coordinator.
