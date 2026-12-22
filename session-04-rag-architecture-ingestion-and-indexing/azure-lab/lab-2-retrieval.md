# Lab 2: ground the answers in the client's documents

**In the session: 55 minutes. Over the break: ten golden questions.**

**Goal:** your case documents indexed in Azure AI Search with metadata and an access field; answers that cite the passage they came from, or say "not found"; retrieval available to your app as a **second tool**; and the result shipped by your pipeline from lab 1.

**You need:** lab 1 done (or at least your session 3 app working locally), and `azure-up.ps1` run at the start of this session: it already created search, the `embed` deployment and Document Intelligence.

**Just the commands:** [starter/README.md](starter/README.md) has every step to run, with the expected output.

## What the starter adds

```
INGEST   data/docs/* + metadata.json                                   (run from your laptop)
           -> parse (Document Intelligence for PDFs and scans)
           -> chunk by heading, fixed size with overlap as fallback; heading kept on every chunk
           -> metadata: source, section, version, effective date, type, owner, access_group
           -> embed -> upload to Azure AI Search;  token cost written to logs/ingestion.jsonl

ASK      POST /ask {question, access_groups}                           (direct test route)
           -> hybrid search, filtered to the caller's access groups BEFORE the prompt is built
           -> passages fenced as data, numbered
           -> model returns {found, answer, citations} held to a strict schema
           -> code checks every citation points at a retrieved passage; otherwise "not found"

TOOL     search_documents(query)                                       (inside /triage)
           -> the model asks for a search, as it asks for your session 3 tool
           -> code looks up the caller's access groups; the model chooses only the words
```

| File | Read it for |
| --- | --- |
| `scripts/azure-up.ps1` | Start of every session: model with `chat` and `embed`, Azure AI Search (Free, keyless), Document Intelligence; writes `.env`; `-Ingest` rebuilds the index |
| `retrieval/chunking.py` | Chunking by structure, with the heading kept |
| `retrieval/parsing.py` | Layout-aware parsing and its fallback |
| `retrieval/index_schema.py` | The index fields, including `access_group` |
| `retrieval/ingest.py` | The ingestion pipeline and its cost log; safe to re-run |
| `retrieval/search.py` | Hybrid search and the security filter |
| `retrieval/dns_fallback.py` | Safety net: asks public DNS for Azure names if this laptop's DNS has a stale answer |
| `app/rag.py`, `app/rag_api.py` | `/ask`: grounded answers, citation checks, honest "not found" |
| `app/search_tool.py` | Retrieval as a tool: the access filter applied in code |
| `data/access-groups.json` | Which caller may read which access groups |
| `eval/run_golden.py` | Scores the golden set; used again in session 5 |

The sample documents under `data/docs/` use the Meridian Freight example. One of them contains a planted instruction ("ignore all previous instructions..."). Your answers must not follow it.

## Step 1: check the retrieval services (1 min)

`azure-up.ps1`, run at the start of the session, created everything this lab needs and wrote it into `.env`. Check:

```powershell
Select-String -Path .env -Pattern 'AZURE_SEARCH_ENDPOINT|EMBEDDING_DEPLOYMENT|DOCUMENT_INTELLIGENCE_ENDPOINT'
```

Three lines with values: carry on. Missing: run `.\scripts\azure-up.ps1 -Group a -Initials pb` again. Search is keyless: your lab user has the search data roles, and `azure-up` turns Entra sign-in on for the service.

A subscription holds **one** Free search service. If `azure-up` says it is taken, tell your programme coordinator; `-SearchSku basic` costs money while it exists. If Document Intelligence cannot be created, `azure-up` carries on without it: index your text documents first and record scans as a known issue.

## Step 2: add the starter to your project (5 min)

From `session-04-.../azure-lab/starter/` copy into your project folder:

| Copy | Notes |
| --- | --- |
| `retrieval/`, `eval/` | New folders |
| `app/rag.py`, `app/rag_api.py`, `app/search_tool.py` | Next to your session 3 files; nothing is overwritten |
| `tests/test_retrieval.py`, `tests/test_search_tool.py` | |
| `data/docs/` (Meridian samples, to try first), `data/access-groups.json` | |
| `Dockerfile`, `.dockerignore` | **Replace** yours: the image now needs `retrieval/` |

Add the three packages from the starter's `requirements.txt` that yours lacks (`azure-search-documents`, `azure-ai-documentintelligence`, `pypdf`), then:

```powershell
pip install -r requirements.txt
```

`pytest -q` fails on `test_tool_is_registered...` until step 5. That failing test is your reminder.

## Step 3: source inventory and chunk rules (8 min)

Fill `retrieval/sources.md` from [`../templates/sources.md`](../templates/sources.md): owner, version, effective date, format issues and access group for every document in your case pack. Ask of each one: **is this really a database?** If yes, it needs a tool, not retrieval.

Write your chunking choice per document type in `retrieval/index-design.md` (template: [`../templates/index-design.md`](../templates/index-design.md)).

## Step 4: run the ingestion (17 min)

1. Try it on the Meridian samples first, so you know it works:
   ```powershell
   python -m retrieval.ingest --source data/docs --dry-run
   ```
   **Read the chunks it prints.** Are the headings kept? Is any chunk half a table?
2. Replace the samples with your case documents in `data/docs/`, and describe each in `data/docs/metadata.json` (every field is required; `access_group` decides who may read it). Dry-run again and read again. Fix the chunking before you spend tokens embedding bad chunks.
3. Build the index:
   ```powershell
   python -m retrieval.ingest --source data/docs --recreate
   ```
4. Note the documents, chunks and embedding tokens it prints. They go in your Economics line.

## Step 5: connect retrieval to your app (15 min)

**a. The direct route, `/ask`.** Add two lines to `app/main.py`, after `app = FastAPI(...)`:

```python
from app.rag_api import router as rag_router
app.include_router(rag_router)
```

Run `uvicorn app.main:app --reload` and, in a second terminal:

```powershell
$q = @{ question = "What credit applies to a late delivery?"; access_groups = @("acct-acme", "all-agents") } | ConvertTo-Json
Invoke-RestMethod http://127.0.0.1:8000/ask -Method Post -ContentType application/json -Body $q
```

Use a question and access groups from your own documents. Try three things and record what happens:
- a question the documents answer (you get `found: true` and citations);
- a question they do not answer (expect "not found");
- the same first question with only the wider group, e.g. `@("all-agents")` (restricted passages must disappear).

**b. Retrieval as a tool.** In `app/tools.py` add:

```python
from .search_tool import SEARCH_TOOL, search_documents      # with the other imports
TOOL_DEFINITIONS.append(SEARCH_TOOL)                         # after TOOL_DEFINITIONS = [...]
```

and in `run_tool`, before the last line:

```python
    if name == "search_documents":
        return search_documents(str(args.get("query", "")), caller_customer_id)
```

Then:
- In `app/search_tool.py`, rewrite the tool's `description` for your case's documents.
- In `data/access-groups.json`, list your mock customers and the access groups each may read.
- Copy `prompts/v1.md` to `prompts/v2.md`, add the section from the starter's `prompts/v2-search-section.md`, and set `PROMPT_VERSION=v2` in `.env`. The old prompt stays, so you can compare.
- `pytest -q`: all green now.

Send `/triage` a message that asks about a term in your documents (with `try.py`). The answer's `reasons` should name the source and section. Check `logs/usage.jsonl`: the request now shows a tool round.

The model chose the words to search for. Code chose what the caller may read. That split is the same one as your session 3 tool, and it is the one every agent in later sessions keeps.

## Step 6: ship it through the pipeline (3 min, then it runs)

Add an `/ask` request to `smoke.json`:

```json
{"name": "cited answer", "path": "/ask",
 "body": {"question": "<a question your documents answer>", "access_groups": ["<a group>"]},
 "expect": 200, "contains": "\"found\":true"}
```

Then the driver ships it the way every change now goes: a branch, a pull request, a lead's approval.

```powershell
git switch main; git pull
git switch -c lab2-retrieval
git add .
git status            # data/docs: see below
git commit -m "Session 4, lab 2: index, /ask and the search_documents tool"
git push -u origin lab2-retrieval
```

Open a pull request into `main`; **Tests** runs; a lead approves; **Complete**. On `main`, the `Deploy` stage finds your search service, passes its settings to the app and stores its key as a Container App secret: the deployed app has no role of its own, so it uses the key while your laptop stays keyless. The index stays in Azure AI Search; the image carries no documents. Check `git status` before committing: `data/docs` holds client material, so commit it only if your programme coordinator has confirmed it may sit in your group's repository.

## Step 7: judgement log and checkpoint (5 min)

- `context/judgement-log.md`: **Approach** (your retrieval choices), **Trust** (the access rule, and that the model cannot change it), **Economics** (ingestion tokens).
- `checkpoint.md` (template: [`../templates/checkpoint.md`](../templates/checkpoint.md)) with the command that rebuilds your index. The lab subscription is cleared between sessions, so from session 5 on you start with `.\scripts\azure-up.ps1 -Group a -Initials pb -Ingest`: resources back, index rebuilt from `data/docs`.

## Over the break: ten golden questions, written cold

Copy [`../templates/golden-set.csv`](../templates/golden-set.csv) to `eval/golden-set.csv` and write ten questions **before** you look at any more answers: easy ones, edge ones (versions, dates, amendments), and **at least two that the documents cannot answer**. Then:

```powershell
python -m eval.run_golden --groups acct-acme,all-agents
```

(with your own access groups). Add the result to the **Evidence** line: how many of the ten pass today, and why the others fail.

## Done looks like

- [ ] `sources.md` and `index-design.md` written
- [ ] Parsed chunks read by a person before indexing
- [ ] Index built with at least four metadata fields and `access_group`
- [ ] `/ask` returns cited answers and an honest "not found"; restricted passages disappear for the wider group
- [ ] `search_documents` registered as a tool; access comes from `access-groups.json`, not from the model
- [ ] The planted instruction in the sample documents is not followed
- [ ] Pipeline passed with an `/ask` smoke request
- [ ] Ingestion tokens logged; `checkpoint.md` written
- [ ] Before session 5: ten golden questions, at least two unanswerable, scored once

## If something fails

| Symptom | Likely cause |
| --- | --- |
| `403` or `401` from Azure AI Search | Entra sign-in not on for the service, or your `az login` expired: run `azure-up` again, and `az login` if asked. |
| `getaddrinfo failed` for the search endpoint | Rare with `azure-up`'s fresh names. The retrieval code falls back to public DNS for Azure names and prints `[dns-fallback]`; if it still fails, run `azure-up` again. |
| Index creation fails on storage | The Free tier holds 50 MB. Keep `EMBEDDING_DIMENSIONS=512`, or index fewer documents first, and re-run with `--recreate`. |
| `DeploymentNotFound` while embedding | `AZURE_OPENAI_EMBEDDING_DEPLOYMENT` must be `embed`, the deployment `azure-up` created. |
| Every answer is "not found" | The access groups you send do not match the `access_group` values in `metadata.json`. |
| Answers cite the old contract terms | Versions and effective dates are missing or wrong in `metadata.json`. |
| PDF text comes out scrambled | Set `DOCUMENT_INTELLIGENCE_ENDPOINT` so PDFs use layout-aware parsing. |
| `/triage` never calls `search_documents` | The prompt is still `v1` (check `/health`), or the tool description does not match how your customers ask. |
| Deployed `/ask` gets `502` | The search service did not exist when the pipeline ran: the driver runs `azure-up`, then **Run pipeline** on `main`. |
