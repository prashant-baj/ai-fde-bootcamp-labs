# Session 3 workshop: one task, one schema, one tool, deployed

**Time:** 75 minutes. **Output:** a live endpoint, called with an input the room chooses.

The step-by-step build is in the [Azure lab guide](../azure-lab/). This page is how the workshop runs.

## Steps

| # | Step | Time | How |
| --- | --- | --- | --- |
| 1 | Prompt v1 and schema v1 | 20 min | All seven parts. Commit before testing |
| 2 | Five examples in the playground | 10 min | Two edge cases. Record right or wrong |
| 3 | Add one tool | 15 min | Mock API from the starter. Code checks arguments |
| 4 | Deploy and call it | 25 min | One command, `az containerapp up`, to Container Apps; call from the CLI. Local run if blocked |
| 5 | Usage log and judgement log | 5 min | Token counts present. Approach and Economics lines |

**One rule:** ship ugly. Do not polish the prompt until it is deployed. At the 45-minute mark, any group not yet deploying moves straight to step 4 with the prompt as it stands.

## Where groups lose the evening

**Prompt and schema**
- Write all seven parts. Part 7, what to do when unsure, is the one that gets skipped.
- Fence the customer text: tags around it, and one line saying it is data.
- Validate in code. A valid shape can still be a wrong answer.
- Commit v1 before testing, so v2 has something to be compared with.

**Deployment**
- Deploy at minute 40 at the latest, whatever state the prompt is in.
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
