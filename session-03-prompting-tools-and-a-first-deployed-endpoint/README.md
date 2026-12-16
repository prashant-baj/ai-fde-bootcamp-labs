# Session 3: Prompting, tools and a first deployed endpoint

*The prompt is a specification.*

| | |
| --- | --- |
| **Phase** | Design |
| **Workshop** | [One task, one schema, one tool, deployed](workshop/) |
| **Templates** | [Prompt specification, examples run](templates/) |
| **Azure lab** | [Your first deployed endpoint](azure-lab/): Azure OpenAI in Microsoft Foundry, deployed by hand to Container Apps (the pipeline comes later) |

## By the end of the session you can

1. Explain how an LLM produces an answer, and what follows: fluency without truth, variation, a limited window.
2. Write a prompt as a specification, and decide what enters the context and what never does.
3. Get validated structured output and one tool call, with every number and rule computed in code.
4. Ship the thinnest end-to-end slice to Azure, with token use logged, and the model key kept out of code.

## Concepts covered

| Part | Question it answers | Key ideas |
| --- | --- | --- |
| 1. How an LLM behaves | What is the model really doing when it answers? | It predicts the next token. So it is fluent but not guaranteed true, varies between runs, knows nothing recent, and reads only its context window. Tokens are the unit of cost |
| 2. Prompts as specification | What exactly do I tell the model? | Seven parts: role, task, context, rules, output format, examples, what to do when unsure. Fence untrusted text as data. Version prompts like code |
| 3. Structured output and tools | How do I get answers my code can trust? | JSON schemas, enforced. Function calling: the model proposes a call, code checks and runs it. The model proposes, code disposes |
| 4. Approach and the skeleton | What is the least I can build that proves the whole path? | The ladder of approaches, cheapest first. The thinnest slice: prompt, schema, one tool, deployed, logged; keyless as soon as the role allows |

**Takeaway:** if a number can be disputed, code computes it.

## What you hand in

`prompts/v1.md`, `schema/v1.json`, `examples/run-1.md`, the live endpoint URL and a usage-log line. Approach, Evidence and Economics lines in your judgement log.

## Before session 4

- Your endpoint URL and your five examples.
- A list of the documents in your case pack that your first task would need to read.
