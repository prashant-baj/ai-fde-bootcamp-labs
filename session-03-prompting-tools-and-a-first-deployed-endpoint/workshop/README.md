# Session 3 workshop: one task, one schema, one tool, deployed

**Tonight runs in three blocks that are yours,** each after the ideas it needs. The step-by-step build is in the two Azure labs: [lab 1, on your laptop](../azure-lab/lab-1-local.md), and [lab 2, in Azure Container Apps](../azure-lab/lab-2-container-app.md). This page is how the blocks run.

## Block 1: Azure readiness (20 min, at the start)

Lab 1, part A: follow the **[quick start](../azure-lab/QUICKSTART.md)** on one group laptop. The platform lead types; one other member reads the steps aloud.

| # | Step | Time | How |
| --- | --- | --- | --- |
| 1 | Starter, `.venv` and the tests | 7 min | Quick start steps 1 and 2. `pytest` passes with no Azure |
| 2 | Sign in, then create your model | 8 min | Steps 3 and 4: `az login`, then `setup-azure.ps1`, which writes `.env` |
| 3 | Check, then call | 5 min | Steps 5 and 6: `check_model.py` says `PASS`; `try.py` returns JSON |

**Done when:** `PASS`, then a JSON reply from your own model, on the group laptop.

## Block 2: workshop, prompt v1, schema v1, five examples (30 min, after parts 1 and 2)

Lab 1, parts B and C, on your laptop. Keep the starter's tool for now: it changes in block 3.

| # | Step | Time | How |
| --- | --- | --- | --- |
| 1 | Prompt v1, all seven parts | 12 min | Your first slice from the brief. Fence the untrusted text |
| 2 | Schema v1 | 6 min | Only the fields your task needs. Every field required |
| 3 | Five examples, run locally | 10 min | Two edge cases, one adversarial. Right or wrong, and why |
| 4 | Commit | 2 min | `prompts/v1.md` and `examples/run-1.md`, before any change |

**One rule:** commit v1 before you change it, so v2 has something to be compared with. **Present:** your worst example, the input and the wrong answer.

## Block 3: your tool, your data, your code rule (40 min, after parts 3 and 4)

Lab 1, parts D and E, on your laptop.

| # | Step | Time | How |
| --- | --- | --- | --- |
| 1 | Mock data | 8 min | `data/<your-records>.json`: five to ten records like your client's, one of them awkward |
| 2 | One read-only tool | 15 min | Argument check and permission check in code. Errors returned as data |
| 3 | Your code rule and the tests | 12 min | When a person must take over, from your guardrail criterion. Add a permission test; `pytest -q` passes |
| 4 | Logs and judgement log | 5 min | Token counts in the usage log. Approach, Economics and Evidence lines |

**One rule:** nothing of Meridian left. **Present:** your awkward record, and what your app did with it.

## Homework before session 4: lab 2

[Deploy the same app to Azure Container Apps](../azure-lab/lab-2-container-app.md): one script, then your five examples called at its URL, and its logs read. Bring the URL to session 4.

## Where groups lose the evening

**Prompt and schema**
- Write all seven parts. Part 7, what to do when unsure, is the one that gets skipped.
- Fence the customer text: tags around it, and one line saying it is data.
- Validate in code. A valid shape can still be a wrong answer.
- Commit v1 before testing, so v2 has something to be compared with.

**Deployment**
- Keep the prompt ugly until the tool works: a working slice beats a polished prompt.
- Tonight's API key lives only in `.env` and the Container App secret: never in code, a commit or a screenshot.
- Read the error from `az containerapp up` first. Most failures name themselves there.
- Check the usage log line. No line means no cost data later.

## Roles

| Role | Owns |
| --- | --- |
| Scribe | The files and the commits |
| Timekeeper | The hard stops, called at each step |
| Driver | The keyboard. Types what the group decides |
| Voice | Presents at the debrief. Somebody new each time |

## Hand in

[`prompts/v1-spec.md`](../templates/prompt-spec.md), `schema/v1.json`, [`examples/run-1.md`](../templates/examples-run.md), the live endpoint URL and a usage-log line, committed.

## Debrief

Your endpoint, called live with an input the room chooses. Then a tally across all groups:

- How many groups deployed?
- How many of five examples were right first time?
- How many tool calls did code reject?
- Whose prompt sends the most input tokens, and why?
