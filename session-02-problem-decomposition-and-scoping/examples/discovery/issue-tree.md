# Issue tree

Meridian Freight, session 2.

## From the problem statement

> Meridian's customer service agents take too long to answer customers who ask where their shipment is, because the answer is spread across three systems that they must check by hand for every email. Slow replies lead to escalations, and two large accounts raised them at renewal. Any fix must work with the transport management system as it is, because it will not change this year.

From [session 1's problem statement](../../../session-01-customer-discovery-and-problem-framing/examples/discovery/problem-statement.md).

## The question

The sponsor's version of the statement: why do customers chase us twice?

## Branches

| # | Branch: a reason it could be true | Quick evidence for or against |
| --- | --- | --- |
| 1 | Agents are slow to find status: three systems, no single view | Evidence log #3, and the agent we asked in hour 1 confirmed it (now observed) |
| 2 | Some emails need a decision: claims and exceptions | The team lead guessed "maybe a quarter are claims"; nobody counts them (believed) |
| 3 | Customers are not told first: no proactive notice when a date slips | Escalation emails are all about missed dates (observed, #9) |

**MECE check: no overlaps, no gaps?** Demand spikes overlapped every branch (a multiplier, not a cause), so we dropped it. Branch 3 was the gap nobody had until we asked what was missing.

## Problem hypothesis

Why it happens, not how to fix it. The solution hypothesis comes later.

**We believe** most chasing comes from status questions that agents cannot answer quickly.

**It rests on these assumptions:**

| # | Assumption | Known or believed | How we check it |
| --- | --- | --- | --- |
| A1 | The transport system's status is current | Believed | Ask the operations lead how often it is updated |
| A2 | Customers chase for status, not because the date we gave was wrong | Partly observed: escalations are about missed dates (#9) | Read ten escalation emails and sort them |
| A3 | Emails can be sorted by type with little doubt | Believed | The tagging day: note how often the two agents disagree |

A2 matters most: if customers chase because our dates are wrong, faster status replies will not stop the chasing, and branch 3 becomes the lead.

**We are wrong if** a sample of emails shows that claims and exceptions are most of the inbox.

**Cheapest evidence:** two agents tag one day of inbox emails by type, in a spreadsheet. The Head of Customer Service agreed to this in hour 1, with names masked.

Branch 3 is not today's slice, but it is cheap and may matter more than it looks: it goes into the brief's "added by session 6" list.
