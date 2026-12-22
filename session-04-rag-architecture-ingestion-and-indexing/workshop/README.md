# Session 4 workshops

Two workshops and a short lab between them. The step-by-step builds are in the [Azure lab guides](../azure-lab/). This page is how the room runs.

## Workshop 1: your tool, your data, your code rule (20 min)

The half of session 3 we did not reach: [session 3, lab 1, parts D and E](../../session-03-prompting-tools-and-a-first-deployed-endpoint/azure-lab/lab-1-local.md#part-d-your-tool-your-mock-data-your-code-rule-20-min).

| # | Step | Time | How |
| --- | --- | --- | --- |
| 1 | Mock data | 5 min | Five to ten records like your client's, one of them awkward |
| 2 | One read-only tool | 8 min | Argument and permission checks in code. Errors as data |
| 3 | Your code rule and the tests | 5 min | When a person takes over. A permission test; `pytest` passes |
| 4 | Logs and judgement log | 2 min | Token counts present. Approach, Economics, Evidence |

**One rule:** nothing of Meridian left. Lab 1 deploys whatever you have at minute 20, and it will not deploy with a failing test.

## Lab 1: an Azure DevOps pipeline for the app you already have (20 min)

[Lab 1 guide](../azure-lab/lab-1-pipeline.md): a lead puts the driver's Azure values into the pipeline's variable group; the driver clones the group's repository and brings the app and its context in; the group writes three smoke requests; a pull request, a lead's approval, a merge that deploys. Then break a test and watch the pull request refuse to merge. The first deploy runs in the background while the session moves on.

**One rule:** a failing test ships nothing.

## Workshop 2: make the documents searchable, and the answers honest (55 min)

[Lab 2 guide](../azure-lab/lab-2-retrieval.md).

| # | Step | Time | How |
| --- | --- | --- | --- |
| 1 | Add the starter, check `.env` | 5 min | Services came up with `azure-up` at the start. Copy the starter; `pip install` |
| 2 | Source inventory and chunk rules | 8 min | Owner, version. Is it really a database? |
| 3 | Run the ingestion, look inside Azure | 22 min | Dry run, read your chunks, then index. Note the tokens. Then open it in the Azure portal: the index, its fields, the chunks and a vector in Search explorer, the token metrics |
| 4 | Connect: `/ask` and the tool | 15 min | Cite or "not found"; `search_documents`; access from code |
| 5 | Ship it, write the checkpoint | 5 min | An `/ask` smoke request, the pipeline, `checkpoint.md` |
| Over the break | Ten golden questions, cold | before session 5 | At least two unanswerable. Write them before you look at more answers |

**One rule:** read your chunks before you trust an answer. If scanned documents stall you, index the text documents first and log scans as a known issue.

## Where retrieval goes wrong on the first night

**Ingestion**
- Read twenty parsed chunks before indexing, not after.
- Keep headings with chunks. A clause without its heading is lost.
- Tag the access group now. Adding it later means re-indexing.
- Log the embedding tokens. It is a real cost, once and again.

**Answers**
- Fence passages as data. Documents can carry instructions too.
- Make "not found" possible: say so in the prompt, and test it.
- Check citations in code. The passage must exist in the index.
- Take access from the caller, in code. Never from the request body or the model.

## Roles

| Role | Owns |
| --- | --- |
| Scribe | The files and the judgement log |
| Timekeeper | The hard stops, called at each step |
| Driver | The keyboard, and the pipeline run: their lab subscription hosts the app tonight. Types what the group decides |
| Leads (two, fixed) | The pipeline's variable group, and approving pull requests. During workshop 1, one lead fills in `azure-lab` with the driver's values (lab 1, step 0) |
| Voice | Presents at the debrief. Somebody new each time |

## Hand in

Tonight: `smoke.json` and one `PIPELINE PASSED`; [`sources.md`](../templates/sources.md); your index design ([template](../templates/index-design.md)); [`checkpoint.md`](../templates/checkpoint.md); judgement-log lines. Before session 5: [`golden-set.csv`](../templates/golden-set.csv) version zero.

## Debrief

One question asked live, with the cited passage opened on screen. Does it really support the answer? Then a tally across all groups:

- How many pull requests did a failing test keep out of `main`, on purpose?
- How many chunk rules followed document structure?
- How many groups tried a question the documents cannot answer?
- How many apps take access from code, not the request?
