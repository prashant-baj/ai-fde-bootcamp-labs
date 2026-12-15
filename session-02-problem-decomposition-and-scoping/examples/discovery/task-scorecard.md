# Task suitability scorecard

Meridian Freight, session 2. Today: the three most important tasks.

T1 to T6 are the six suitability tests: **T1** Is this a pattern that AI can learn, rather than a fixed rule? · **T2** Can mistakes be detected and corrected? · **T3** Are we legally allowed to use the data? · **T4** Can we verify whether the answer is correct? · **T5** Is the benefit worth the cost and effort? · **T6** Is a human responsible for the final outcome? What each score means, and where each test comes from: [the template](../../templates/task-scorecard.md#the-six-tests-t1-to-t6).

| Task (verb + object) | Lane | T1 | T2 | T3 | T4 | T5 | T6 | Most expensive error | Where the person sits | Slice |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Classify incoming email | Generative AI | G | G | G | A | G | G | A claim tagged as status, so nobody reviews it | Recommend: the agent confirms | First |
| Look up shipment status | Code | — | — | — | — | — | — | The wrong consignment shown to a customer | Inform | First |
| Decide a damage claim | Person | — | — | — | — | — | — | A claim refused that the agreement covers | Acts alone; AI may summarise later | Not now |

**How we scored "Classify incoming email":**

| Test | Score | Why |
| --- | --- | --- |
| T1 Is this a pattern that AI can learn, rather than a fixed rule? | G | Reading an email and judging its type is language work; keyword rules miss half the phrasings |
| T2 Can mistakes be detected and corrected? | G | The agent sees the tag before acting and can change it |
| T3 Are we legally allowed to use the data? | G | Customer emails, used inside the service team, names masked for the sample |
| T4 Can we verify whether the answer is correct? | A | No labelled sample yet. The one-day tagging exercise creates it, and shows how often two agents disagree |
| T5 Is the benefit worth the cost and effort? | G | Every incoming email goes through it |
| T6 Is a human responsible for the final outcome? | G | The agent confirms the tag and sends every reply |

The other two rows get dashes: looking up status is code (exact, same answer every time), and deciding a claim stays with a person. Their lane is the answer.

**Not scored today:** drafting the reply (generative AI, second slice), answering contract questions about late-delivery credits (retrieval, session 4), predicting delays (classic ML, not now: no labels).
