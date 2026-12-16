# Session 2: Problem decomposition and scoping

*Is this an AI problem?*

| | |
| --- | --- |
| **Phase** | Design |
| **Workshop** | [Talk to your client, then three short activities](workshop/) |
| **Templates** | [Issue tree, task scorecard, brief, opportunity note](templates/) |
| **Examples** | [The same outputs, filled in for Meridian Freight](examples/) |
| **Azure lab** | None tonight. Get ready for session 3: see [below](#before-session-3) |

## By the end of the session you can

1. Break an ambiguous problem into an issue tree, led by a problem hypothesis you can test.
2. Judge, task by task, whether code, an AI model (an LLM or an ML model) or a person should do the work.
3. Size value, cost and risk roughly enough to choose a first slice.
4. Write a one-page discovery brief with success criteria that can fail.

## How the session runs

Hour 1 finishes session 1's outputs, and each group talks to its client. Then three rounds of *learn, then do*: a short block of concepts, then a [group activity](workshop/) that uses them on your case straight away.

| Part | Question it answers | Key ideas | Then, activity |
| --- | --- | --- | --- |
| 1. Break the problem down | How do I get from one messy problem to pieces I can work on? | From problem statement to the sponsor's question. Issue trees, checked for MECE: no overlaps, no gaps. A problem hypothesis (why it happens, not how to fix it), the assumptions it rests on, and the evidence that would kill it | 1. Your issue tree and problem hypothesis (12 min) |
| 2. Which parts deserve an AI model | Which tasks need an AI model, either an LLM or an ML model, and which need code or a person? | Split the work into tasks. Four lanes: code, classic ML (an ML model), generative AI (an LLM), a person. Six tests per task, below | 2. Split your case into tasks, and score three (12 min) |
| 3. Worth it, safe, and signed | Is it worth doing, what could it break, and what do I hand the sponsor? | Rough value from the sponsor's own metric. The shape of cost, not a number. A risk tier. The value-complexity grid picks the first slice. Success criteria that can fail. End with a decision request | 3. `brief.md`, version 0 (18 min) |

**The six tests,** for any task that could go to an AI model:

1. Is this a pattern that AI can learn, rather than a fixed rule?
2. Can mistakes be detected and corrected?
3. Are we legally allowed to use the data?
4. Can we verify whether the answer is correct?
5. Is the benefit worth the cost and effort?
6. Is a human responsible for the final outcome?

Score each green, amber or red. Red on test 4 means not yet. [The scorecard template](templates/task-scorecard.md#the-six-tests-t1-to-t6) explains each score and the frameworks each test draws on.

**Takeaway:** the best AI decision is sometimes not to use it.

## What you hand in

Today: `discovery/issue-tree.md`, `discovery/task-scorecard.md` (your top three tasks) and `discovery/brief.md` (version 0), plus `discovery/opportunity-note.md` if your client asked for nothing. Before session 3: all five lines of your judgement log.

## Before session 3

Session 3 is the first session where you build and deploy on Azure.

- `brief.md` committed, and the one task you will build first chosen.
- Your laptop and lab account green: re-run Parts B and C of the [session 1 readiness lab](../session-01-customer-discovery-and-problem-framing/azure-lab/).
- Your group's project folder on the group laptop, with `git init` done.
