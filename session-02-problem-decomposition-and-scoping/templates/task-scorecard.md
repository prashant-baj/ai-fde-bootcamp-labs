# Task suitability scorecard

Today: three rows, your three most important tasks. More rows come later. A task with red on T4 stays out of the first slice until a golden set exists.

Columns T1 to T6 are the six suitability tests, explained below the table.

| Task (verb + object) | Lane | T1 | T2 | T3 | T4 | T5 | T6 | Most expensive error | Where the person sits | Slice |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| <Classify incoming email> | Generative AI | G | G | G | A | G | G | <A claim tagged as status, so nobody reviews it> | Recommend | First |
| <Look up shipment status> | Code | — | — | — | — | — | — | <Wrong consignment shown> | Inform | First |
| | | | | | | | | | | |

## The six tests (T1 to T6)

Score each task that could go to an AI model: either an **LLM** (large language model, the generative AI lane) or an **ML model** (classic machine learning, trained on labelled history). Code and person tasks get a dash: their lane is the answer.

| Test | The question | Green | Amber | Red |
| --- | --- | --- | --- | --- |
| **T1** Language or pattern | Is this a pattern that AI can learn, rather than a fixed rule? | Language or patterns that rules cannot capture | Partly rules, partly judgement | A rule, a lookup or a calculation would do it |
| **T2** Errors tolerable and catchable | Can mistakes be detected and corrected? | A person sees every output, or a mistake costs little | Mistakes are caught, but late or at some cost | A mistake reaches a customer, regulator or ledger unseen |
| **T3** Data lawfully usable | Are we legally allowed to use the data? | Allowed, and the owner agrees | Allowed with conditions: masking, consent, region | Not allowed, or nobody can say |
| **T4** Right answer knowable | Can we verify whether the answer is correct? | A labelled sample exists | No sample yet, but people can make one | Experts disagree on what right looks like |
| **T5** Enough volume or value | Is the benefit worth the cost and effort? | Frequent, or each case is valuable | Worth it only with other tasks | Rare and low value |
| **T6** A person stays accountable | Is a human responsible for the final outcome? | A named role checks or owns it | Ownership is unclear | Nobody would answer for it |

**Red on T4 means not yet:** if you cannot tell right from wrong, you cannot test it. Make the labelled sample first.

### Where the tests come from

The six tests are not a published standard. They are this programme's checklist, drawn from established frameworks so that each one has an anchor you can cite to a client:

| Test | Grounded in |
| --- | --- |
| T1 | Google PAIR, *People + AI Guidebook*, "Decide if AI adds unique value": a rule or heuristic often works as well as AI |
| T2 | NIST AI RMF 1.0, *Safe* and *Valid and reliable*; PAIR Guidebook, "Errors and graceful failure" |
| T3 | NIST AI RMF 1.0, *Privacy-enhanced*; EU AI Act, Article 10 (data and data governance); India's Digital Personal Data Protection Act, 2023 |
| T4 | NIST AI RMF 1.0, *Valid and reliable* (test, evaluation, verification and validation); PAIR Guidebook, defining success and the reward function |
| T5 | Ordinary business-case practice: value against cost. No AI standard covers it |
| T6 | NIST AI RMF 1.0, *Accountable and transparent*; EU AI Act, Article 14 (human oversight); ISO/IEC 42001 (AI management systems) |

NIST AI RMF 1.0 is NIST AI 100-1 (2023). Your client's own AI policy, if it has one, comes first: map these tests to it.

## Other columns

**Lanes:** Code · Classic ML (an ML model) · Generative AI (an LLM) · Person
**Scores:** G green · A amber · R red, with one line why below the table for every A and R.
**Where the person sits:** Inform · Draft · Recommend · Approve · Act alone
