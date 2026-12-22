# Project context

The working knowledge behind this app: what the client needs, why, and what we decided. It travels with the code, so anyone who opens the project (a new team member, a reviewer, an AI assistant) reads the problem before the code.

It is not built into the app's image (`.dockerignore` excludes `context/`), and it is never sent to the model.

## What goes here

| File | From | Session |
| --- | --- | --- |
| `discovery/questions.md` | Discovery workshop | 1 |
| `discovery/evidence-log.md` | Discovery workshop | 1 |
| `discovery/problem-statement.md` | Discovery workshop | 1 |
| `discovery/issue-tree.md` | Decomposition, activity 1 | 2 |
| `discovery/task-scorecard.md` | Decomposition, activity 2 | 2 |
| `discovery/brief.md` | Decomposition, activity 3 | 2 |
| `discovery/opportunity-note.md` | Only if the client asked for nothing | 2 |
| `judgement-log.md` | Every session adds lines | 1 onwards |

Later sessions add their own: architecture decisions (session 6), evaluation notes, and so on.

## Rules

- Your client's names and details stay in this **private** project. Never copy them into the public labs repository, a chat outside the programme, or a screenshot.
- No keys, passwords or personal data in any of these files.
- Update the files when the understanding changes, and commit with a message that says why: the history is part of the evidence.
