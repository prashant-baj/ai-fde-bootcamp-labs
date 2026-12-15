# Session 2 workshop: talk to your client, then three short activities

**Time:** hour 1 finishes session 1. Then three rounds of *learn, then do*: a short block of concepts, then a group activity that uses them on your case straight away. Each activity produces one file.

## Hour 1: finish what you started, and talk to your client (60 min)

| # | Step | Time | How |
| --- | --- | --- | --- |
| 1 | Finish the problem statement | 20 min | Five parts, no technology names. Something someone could disagree with |
| 2 | Your eight questions, ready | 5 min | Each one for a named role. Ask what happens, not what they want |
| 3 | Talk to your client, in turn | 8 min per group | The mentor visits your group as the client; the others keep working |
| 4 | Update the evidence log | 15 min | Every answer in, labelled observed, believed or assumed |
| 5 | Commit, then revise the statement | 10 min | Change it where the answers changed it. Opportunity and Trust lines |

Hand in: `questions.md`, `evidence-log.md`, `problem-statement.md` and two judgement-log lines, committed.

## Three activities, after each concept block (42 min in all)

Look at the [Meridian Freight examples](../examples/) before each activity: one look saves five minutes.

### Activity 1: your issue tree and problem hypothesis (12 min)

After part 1: issue trees, MECE, problem hypotheses.

| # | Step | Time | How |
| --- | --- | --- | --- |
| 1 | Three branches, checked for MECE | 6 min | Start from your sponsor's question. Ask: what overlaps, what is missing? |
| 2 | Problem hypothesis, its assumptions, its kill condition | 6 min | Why it happens, not how to fix it. Each assumption is a question for the client |

Hand in: [`discovery/issue-tree.md`](../templates/issue-tree.md). Example: [Meridian](../examples/discovery/issue-tree.md).

### Activity 2: split your case into tasks, and score three (12 min)

After part 2: the four lanes, the six tests, Meridian task by task.

| # | Step | Time | How |
| --- | --- | --- | --- |
| 1 | List the tasks, give each a lane | 5 min | Verb and object. Code, classic ML, generative AI or a person |
| 2 | Score your top three on T1 to T6 | 7 min | Green, amber or red, one line why for every amber or red |

Hand in: [`discovery/task-scorecard.md`](../templates/task-scorecard.md), three rows. Example: [Meridian](../examples/discovery/task-scorecard.md).

**The six tests (T1 to T6)** in the scorecard ask whether a task suits an AI model, either an LLM (generative AI) or an ML model (classic machine learning): **T1** Is this a pattern that AI can learn, rather than a fixed rule? · **T2** Can mistakes be detected and corrected? · **T3** Are we legally allowed to use the data? · **T4** Can we verify whether the answer is correct? · **T5** Is the benefit worth the cost and effort? · **T6** Is a human responsible for the final outcome? Score G, A or R. Red on T4 means not yet. The [scorecard template](../templates/task-scorecard.md#the-six-tests-t1-to-t6) explains each score, and which framework each test comes from (NIST AI RMF, Google PAIR Guidebook, EU AI Act, ISO/IEC 42001).

**One rule:** at least one task lands outside the generative AI lane, or you write down why none can.

### Activity 3: `brief.md`, version 0 (18 min)

After part 3: value, cost, risk tiers, the value-complexity grid, success criteria.

| # | Step | Time | How |
| --- | --- | --- | --- |
| 1 | First slice and risk tier | 6 min | Place your three tasks on the value-complexity grid. Tier the risk, with a reason |
| 2 | Two success criteria | 6 min | One business, one guardrail. Each with an owner, and each could fail |
| 3 | Problem and decision requested | 6 min | Paste your revised statement. Name the yes you need, and by when |

Hand in: [`discovery/brief.md`](../templates/brief.md), version 0. Example: [Meridian](../examples/discovery/brief.md). If your client asked for nothing, the [opportunity note](../templates/opportunity-note.md) replaces the decision section.

**One rule:** every criterion could fail. If nothing could prove it wrong, it is a wish.

Then 10 minutes of slack before the debrief, for anything unfinished.

## Homework before session 3

All five judgement-log lines, then the AI review of your brief.

### The review prompt

Ask the assistant to attack the brief, not to write it. Paste into GitHub Copilot chat with `brief.md` and `evidence-log.md` open:

```text
You are reviewing a one-page discovery brief written by a consulting team.
List every claim in the brief that the evidence log does not support.
List every success criterion that could not fail, and say why.
Quote our line each time. Do not rewrite the brief.
```

For each point it raises, check:

1. **Is it in our evidence?** Or is it from a generic best-practice list?
2. **Can it name a stakeholder?** A real gap belongs to someone on your list.
3. **Gap or garnish?** "Add logging" is true of everything.
4. **Would we have found it?** If yes, why did we miss it?

## Roles

| Role | Owns |
| --- | --- |
| Scribe | The files and the commits |
| Timekeeper | The hard stops, called at each step |
| Driver | The keyboard. Types what the group decides |
| Voice | Presents at the debrief. Somebody new each time |

## Hand in

Today: [`issue-tree.md`](../templates/issue-tree.md), [`task-scorecard.md`](../templates/task-scorecard.md) (three rows) and [`brief.md`](../templates/brief.md) (version 0), plus [`opportunity-note.md`](../templates/opportunity-note.md) if your client asked for nothing, committed. Before session 3: all five judgement-log lines.

## Debrief

Your voice reads one success criterion aloud. The room tries to make it fail. Then a tally across all groups:

- How many tasks ended in the code lane?
- How many in the person lane?
- Which suitability test came out red most often?
- How many briefs end with a decision request?
