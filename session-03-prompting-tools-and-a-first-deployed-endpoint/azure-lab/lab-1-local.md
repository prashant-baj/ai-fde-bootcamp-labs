# Lab 1: your case's first slice, running on your laptop

**In the session.** This is the lab you build in class, on your own case. Deploying it to Azure Container Apps is [lab 2](lab-2-container-app.md), your homework before session 4.

**Goal:** the first slice from your group's discovery brief, running end to end on your laptop against your own model in Azure: a prompt written as a specification, validated structured output, one tool, a rule in code that sends risky cases to a person, and a usage log line for every model call.

**Time:** about 90 minutes in the session: set-up 20, prompt, schema and examples 30, tool, data and code rule 35, logs 5.

![Lab 1 architecture: your laptop runs the triage app, which signs in through Microsoft Entra ID and calls the chat model deployment in your Azure OpenAI resource](../architecture/session-03-lab-1.png)

On your laptop, `try.py` sends an email to the triage app. The app gets a token for your lab user from Microsoft Entra ID (keyless: your `az login`), sends the prompt to the `chat` deployment, runs the tool when the model asks for it, and writes one usage line per model call. Only the model runs in Azure.

## Same architecture, your case

The starter is built around Meridian Freight, the shared example. You keep its architecture and its plumbing, and replace everything that belongs to Meridian with your case:

| Keep, as it is | Replace with your case |
| --- | --- |
| The tool loop, schema validation, the usage log | The prompt: your first slice from the brief |
| Keyless sign-in, `.env`, the scripts | The output schema: the fields your task needs |
| Resource group, Azure OpenAI, the `chat` deployment | The tool and its mock data: one read-only lookup over your client's kind of records |
| | The code rule that sends a case to a person: from your guardrail success criterion |

Do parts A to C first with Meridian unchanged if you like, to see it work; then make it yours.

## Part A: set-up (20 min)

Follow the **[quick start](QUICKSTART.md)**. You are done when `check_model.py` prints `PASS` and `try.py` returns JSON.

## What to change, file by file

| File | Meridian has | You change it to |
| --- | --- | --- |
| `prompts/v1.md` | Triage a customer email | Your first slice, in all seven parts (part B) |
| `app/schema.py` | `Triage`: category, status, draft reply | Your fields, in **both** the Pydantic model and the JSON schema below it. Keep `needs_human`, `reasons` and `confidence` (part B) |
| `data/shipments.json` | Ten consignments | `data/<your-records>.json`: five to ten records shaped like your client's data, with one awkward case (part D) |
| `app/tools.py` | `get_shipment_status(consignment_id)` | Your one read-only tool: its name, description, argument check, permission check and data file (part D) |
| `app/triage.py` | `CLAIM_WORDS` forces `needs_human` | Your rule for when a person must take over (part D) |
| `tests/` | Meridian expectations | Your expectations, plus a permission test (part D) |

`POST /triage` keeps its two fields for now: `email_text` carries your input text, whatever it is (an alert, a claim note, a vendor record), and `customer_id` is the caller whose permissions the tool checks.

## Part B: prompt v1 and the schema (18 min)

- Replace the Meridian content in `prompts/v1.md` with your first slice from the brief, keeping all seven parts: role, task, context, constraints, examples, output, when unsure. Keep the untrusted-text fence.
- Change `app/schema.py` to the fields your task needs, in both the `Triage` class and `TRIAGE_JSON_SCHEMA`. Strict rules: every property required, `additionalProperties: false`, nullable fields as `["string", "null"]`.
- Fill in [`../templates/prompt-spec.md`](../templates/prompt-spec.md) as `prompts/v1-spec.md`. **Commit before testing**, so v2 has something to be compared with.

## Part C: five examples (12 min)

Run five inputs written from your case material: two of them edge cases and one adversarial (for example, an email that tells the model to ignore its rules). The app runs in terminal 1 (`uvicorn app.main:app --reload`, which reloads when you save a change); each input is one call from terminal 2:

```powershell
python scripts\try.py --customer <caller-id> --email "<your input text>"
```

Record each result in `examples/run-1.md` (template: [`../templates/examples-run.md`](../templates/examples-run.md)). Wrong answers are the valuable rows.

## Part D: your tool, your mock data, your code rule (20 min)

1. **Mock data.** Write `data/<your-records>.json`: five to ten records shaped like the data your client said it would share, keyed by their ID, each with the owner your permission check uses. Include one awkward record: a missing field, a duplicate, a value that contradicts another.
2. **The tool.** In `app/tools.py`, replace `get_shipment_status` with one **read-only** tool for your case: its definition in `TOOL_DEFINITIONS`, its function, its line in `run_tool`, and the file it reads (`STATUS_DATA_PATH` in `.env`, or the path in `app/config.py`).
3. **The code rule.** In `app/triage.py`, replace `CLAIM_WORDS` with your rule for when a person must take over, taken from your guardrail success criterion.
4. **Tests.** Update `tests/` to your fields, and run `pytest -q`.

Rules for the tool:

- Write the description as if for a new joiner: the model picks tools by reading it.
- Validate every argument in code. Check the caller may see the record.
- Return errors as data (`not_found`, `not_permitted`), never as exceptions to the model.
- Add a test to `tests/` for the permission check, and run `pytest -q`.

## Part E: logs and judgement log (5 min)

- Open `logs/usage.jsonl`: one line per model call, with input and output tokens.
- In `judgement-log.md`, write **Approach** (the rung you are on, and why), **Economics** (tokens for one typical call, from your log) and **Evidence** (how many of the five examples were right).

## Done looks like

- [ ] `check_model.py` prints `PASS`
- [ ] `prompts/v1.md` and the schema committed before testing
- [ ] Five examples recorded, with verdicts
- [ ] One tool whose arguments are checked in code, with a permission test
- [ ] Usage log lines with token counts
- [ ] Judgement log updated
- [ ] Nothing of Meridian left in the prompt, schema, tool or data
- [ ] No key in your folder: the app signs in with your `az login`

## If you get stuck

Run `python scripts\check_model.py` first: it names the problem and the fix for anything between your laptop and the model. The [quick start's table](QUICKSTART.md#if-something-fails) covers set-up errors.

| Symptom | Likely cause |
| --- | --- |
| `400` mentioning `response_format` | Your schema breaks the strict rules: every property required, `additionalProperties: false` |
| A tool call rejected by code | Working as intended: read the reason in the usage log, then fix the argument check or the tool description |
| `try.py` returns `502` | Read the `detail` line, then run `check_model.py` |
| Changes not picked up | `--reload` reloads code, not `.env`: after editing `.env`, stop and start `uvicorn` |
