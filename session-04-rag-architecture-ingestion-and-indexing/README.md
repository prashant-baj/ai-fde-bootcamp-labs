# Session 4: RAG architecture, ingestion and indexing

*Finish the endpoint, ship it by pipeline, then ground it in the client's knowledge.*

| | |
| --- | --- |
| **Phase** | Design |
| **Workshops** | [Workshop 1: your tool, your data, your code rule · Workshop 2: make the documents searchable, and the answers honest](workshop/) |
| **Azure labs** | [Lab 1: an Azure DevOps pipeline for the app you already have](azure-lab/lab-1-pipeline.md) · [Lab 2: ground the answers in the client's documents](azure-lab/lab-2-retrieval.md) |
| **Templates** | [Source inventory, index design, golden set, checkpoint](templates/) |
| **Architecture** | [After session 4](#architecture-so-far) |

**Every session now starts with one command per person:** `.\scripts\azure-up.ps1 -Group <g> -Initials <you>`. The lab subscription is cleared between sessions; `azure-up` brings back the model, search and Document Intelligence with fresh names, writes `.env` and checks the model. See the [run sheet](azure-lab/starter/README.md).

Session 3 ended after its first lab. Tonight starts with the part it did not reach: structured output, tools and your own tool. Then every change goes to Azure through a pipeline, and the model learns to read the client's documents.

## By the end of the session you can

1. Hold the model to a contract: a schema, a tool it may only ask for, a rule in code, and a log of every call.
2. Ship every change through a pipeline that tests, deploys and checks the live app, and refuses when a test fails.
3. Choose how to give a model knowledge, and design the ingestion pipeline: parse, chunk, enrich, embed, index.
4. Return cited answers filtered by who is asking, with retrieval as a tool, and know how you will measure them.

## How the evening runs

| Block | Time |
| --- | --- |
| Opening, while everyone runs `azure-up` | 5 min |
| Part 1: structured output, function calling, tool design, usage logging | 15 min |
| **Workshop 1:** your tool, your data, your code rule ([session 3, lab 1, parts D and E](../session-03-prompting-tools-and-a-first-deployed-endpoint/azure-lab/lab-1-local.md#part-d-your-tool-your-mock-data-your-code-rule-20-min)) | 20 min |
| Part 2: pipelines, and **lab 1**: an Azure DevOps pipeline for your app | 25 min |
| Parts 3 and 4: ways to give knowledge, ingestion, metadata, access, retrieval as a tool, citations | 45 min |
| **Workshop 2:** lab 2, index and cited answers | 55 min |
| Debrief and close | 12 min |

## Concepts covered

| Part | Question it answers | Key ideas |
| --- | --- | --- |
| 1. Answers code can trust | How do I get answers my code can trust? | Strict JSON schema, validated in code. The model proposes, code disposes. A tool is a contract with limits. Log every call |
| 2. Shipping every change | How does every change reach Azure the same way? | A pipeline: test, build and deploy, smoke test. A failing test ships nothing. Same stages as script or DevOps template |
| 3. Knowledge and ingestion | How does a model use knowledge it was never trained on? | Prompting, tools, retrieval, agents, fine-tuning: climb only as far as needed. Parse, chunk, enrich, embed, index. Read your chunks |
| 4. Access, citations, a checkpoint | Who may see which passage, and how do we show the answer is right? | Metadata and hybrid search. Access filtered in code before the prompt. Retrieval as a tool: the model picks the words, code picks the access. Cite or say "not found". Golden questions written cold |

**Takeaway:** if the right passage never arrives, no prompt can save the answer.

**Three kinds of pipeline, not to mix up:** the *deployment* pipeline ships code (part 2); the *ingestion* pipeline ships documents into the index (part 3); *agent orchestration* decides steps at run time (from session 7).

## Architecture so far

![Architecture after session 4](architecture/session-04.png)

| Step | What happens |
| --- | --- |
| A, B | A pull request runs the tests; a group lead approves; the merge to `main` runs the pipeline on an agent: tests, the image built in Azure and deployed to the group's Container App, then the live URL called with `smoke.json` |
| 1 | A caller (`try.py`, the smoke test, or another group) calls `/triage` or `/ask` |
| 2 | The app reads its keys from Container App secrets |
| 3 | The prompt goes to the `chat` deployment with two tools: your session 3 tool and `search_documents` |
| 4 | When the model asks to search, code looks up the caller's access groups and queries the index with that filter |
| a | Ingestion runs from your laptop: Document Intelligence parses, `embed` turns chunks into vectors, the index stores them with their metadata |

What changes next: session 5 measures and tunes the search; session 6 records the architecture and its decisions; session 7 lets the model plan several tool calls; session 15 adds an evaluation stage to the pipeline.

## What you hand in

Tonight: `smoke.json` and a passing pipeline run, `retrieval/sources.md`, your index design, `checkpoint.md`, and Approach, Trust, Economics and Evidence lines in your judgement log. Before session 5: `eval/golden-set.csv` (version zero), scored once.

## Before session 5

- `checkpoint.md` written tonight, with the command that rebuilds your index.
- Over the break: ten golden questions, written cold, scored once; note which fail today, and why.
