# Session 3: Prompting, tools and a first deployed endpoint

*The prompt is a specification.*

| | |
| --- | --- |
| **Phase** | Design |
| **Workshop** | [Three blocks: readiness, prompt and examples, Azure lab](workshop/) |
| **Architecture** | [What you build tonight, and how it grows](#architecture-so-far) |
| **Templates** | [Prompt specification, examples run](templates/) |
| **Azure labs** | In the session: [lab 1, your case on your laptop](azure-lab/lab-1-local.md), against your own model in Azure OpenAI. Homework: [lab 2, in Azure Container Apps](azure-lab/lab-2-container-app.md), the same app deployed and tested only at its URL |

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

## Architecture so far

Each session adds to one architecture. Session 3 builds it in two labs; from session 4 on, each session's README shows the latest picture with its new parts added and named.

**Lab 1, in the session: on your laptop.** Your code runs on your laptop; only the model runs in Azure. The app signs in keyless with your `az login`.

![Lab 1 architecture: your laptop runs the triage app, which signs in through Microsoft Entra ID and calls the chat model deployment in your Azure OpenAI resource](architecture/session-03-lab-1.png)

**Lab 2, homework: in Azure.** The same app runs in a Container App. Your laptop only deploys it and calls it at its URL. The app has no `az login`, so it calls the model with the key held as a Container App secret.

![Lab 2 architecture: from your laptop you deploy with one script and call the app at its URL; in Azure, the container registry builds the image, and the Container App runs the triage app with its mock data, usage log and key secret, and calls the chat model deployment](architecture/session-03-lab-2.png)

Both diagrams are editable: the `.pptx` files in [`architecture/`](architecture/), drawn from the `.yaml` files beside them.

### Same architecture, your case

Every group builds this same architecture on its own case. You keep the plumbing (the tool loop, validation, the usage log, sign-in, the scripts) and replace what belongs to Meridian: the prompt, the output schema, the tool and its mock data, and the code rule that sends a case to a person. [Lab 1](azure-lab/lab-1-local.md#what-to-change-file-by-file) lists the changes file by file.

### The pieces, in plain words

| Piece | What it is | Where you meet it |
| --- | --- | --- |
| **Azure subscription** | Your lab account's space in Azure: everything you create is billed and controlled here | `az login` picks it; the lab may clean it between sessions |
| **Resource group** | A folder for one group's Azure resources, so they can be found and deleted together | `rg-fde-group-a` |
| **Microsoft Foundry** | Azure's home for AI models and the tools around them | Your Azure OpenAI resource is a Foundry resource. You do not need a Foundry *project* |
| **Azure OpenAI resource** | Your own address for calling models, with its own access control | `aoai-fde-group-a-xx`; its endpoint goes in `.env` |
| **Model deployment** | A named copy of a model on your resource, with a capacity limit. Azure OpenAI hosts it; your code calls it, never the model directly. Not to be confused with deploying *your app*, below | `chat`, in `.env` |
| **Model** | The LLM that does the work | `gpt-5.4-mini` |
| **Microsoft Entra ID** | Azure's sign-in service. Your `az login` proves who you are, so the app needs no key on your laptop: **keyless** | `az login`, approved in Microsoft Authenticator |
| **Triage app** | Your code: the prompt, the schema, the tool loop and the checks. The model proposes; this code decides | `app/`, run with `uvicorn` |
| **Tool and mock data** | A read-only lookup the model may ask for. Code checks every argument before running it | `app/tools.py`, `data/shipments.json` |
| **Usage log** | One line per model call: tokens, time, valid or not. Your cost model starts here | `logs/usage.jsonl` |
| **Container App** | *Your app* deployed: the same code, running in Azure with a public URL. It calls the `chat` deployment just as your laptop does | Lab 2 |
| **Callers** | Whoever calls the deployed app's URL: `try.py --url`, the room, later your client's system | Lab 2 |
| **Deploy script** | Builds your app in Azure and runs it as the Container App, with the key as a secret | Lab 2: `deploy-azure.ps1` |
| **Container registry** | Builds the image of your app from its `Dockerfile`, and keeps it | Lab 2: created for you by the deploy script |
| **Secret** | The model key, stored in the Container App, not in code. The deployed app has no `az login`, so it uses the key | Lab 2: `aoai-key` |

### One request, step by step

The numbers match the arrows in both diagrams.

1. An email arrives at `POST /triage`: from `try.py` on your laptop in lab 1, at the Container App's URL in lab 2.
2. The app gets its access to the model: a token for your `az login` in lab 1, the key from its secret in lab 2.
3. It sends the prompt and the email, fenced as data, to the `chat` deployment.
4. If the model asks for the tool, code checks the argument and the caller, runs the lookup and sends the result back.
5. Every model call writes one line to the usage log: a file on your laptop in lab 1, the Container App's logs in lab 2.

When the model's final JSON comes back, code validates it against the schema and applies its own rules, such as forcing `needs_human` for claims.

### Why deploy at all, when it works on your laptop?

On your laptop, only you can call the app, and only while your terminal is open and you are signed in. Deployed, it has a URL that anyone you give it to can call: the room tonight, your client in the demo, and later another system. It runs without your laptop, and with no personal sign-in, so the questions a real deployment raises show up early. How does the app get its own access to the model? Where do its logs go? What happens when two people call it at once? In lab 2 the deployed app answers the first one with a key; later sessions replace the key with the app's own identity, and add the pipeline and the monitoring.

### How it grows

| Session | Adds |
| --- | --- |
| **3** | **These pictures: one model, one tool, one app; on your laptop, then deployed** |
| 4 | Your client's documents: storage, Azure AI Search and an embedding model, so answers come with citations |
| 5 | A golden set: the test questions every change is measured against |
| 7 and 8 | Your client's systems as tools, one through MCP, and a person approving before anything changes |
| Later | Coordination between steps, security and guardrails, an automated deployment pipeline, monitoring |

## What you hand in

In the session (lab 1, on your case): `prompts/v1.md`, your schema, your mock data and tool with a permission test, `examples/run-1.md` and a usage-log line. Approach, Evidence and Economics lines in your judgement log.

## Before session 4

- **Homework, [lab 2](azure-lab/lab-2-container-app.md):** your app deployed to Azure Container Apps, your five examples called at its URL (`examples/run-2-deployed.md`), and a usage line from its logs. Bring the URL.
- A list of the documents in your case pack that your first task would need to read.
