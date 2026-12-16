# Session 3 Azure lab: your first deployed endpoint

**Goal:** one task from your discovery brief running on Azure. A prompt written as a specification, validated structured output, one tool call, and a usage log line for every model call. Tonight the model is called with an API key, as a temporary fallback; the code switches to keyless sign-in as soon as your lab account has the role.

**Time:** 75 minutes in the session. Ship ugly: start deploying by minute 45, whatever state the prompt is in.

**You need:** the [session 1 readiness lab](../../session-01-customer-discovery-and-problem-framing/azure-lab/) passed, `az login` working, your group's Azure details (Foundry endpoint and chat deployment name), and your group's private repository.

## What the starter does

The starter in [`starter/`](starter/) uses the shared Meridian Freight example. It triages a customer email into a category, looks up shipment status through one read-only tool, and drafts a reply for an agent to review.

```
POST /triage {customer_id, email_text}
  -> system prompt (prompts/v1.md) + email fenced as data
  -> model may ASK for get_shipment_status(consignment_id)
  -> code validates the argument, checks the caller may see it, runs it
  -> model returns JSON held to schema triage_v1; code validates it again
  -> claim-related words force needs_human = true in code
  -> one usage line per model call (tokens, latency, valid output)
```

| File | Read it for |
| --- | --- |
| `app/llm.py` | The model client: keyless by default (`DefaultAzureCredential`); uses `AZURE_OPENAI_API_KEY` only if it is set, and warns |
| `app/schema.py` | The output contract, strict JSON schema plus Pydantic validation |
| `app/tools.py` | Tool definition, argument validation, permission check |
| `app/triage.py` | The loop: the model proposes, code disposes |
| `app/usage.py` | The usage log record you will cost from later |
| `prompts/v1.md` | The prompt as a specification, all seven parts |

## Step 0: set up (before the clock starts)

**Tonight the app uses an API key.** Lab accounts cannot yet be given the role that keyless sign-in needs, so session 3 uses the resource's key as a temporary fallback. The rules: the key lives only in `.env` (never committed) and, in Azure, in a Container App secret. Never in code, a commit, a chat message or a screenshot. When the role arrives, you delete the key line and the same code signs in without a key.

**PowerShell users:** the commands below break long lines with `\`. In PowerShell, put each command on one line, or end each line with a backtick (`` ` ``) instead.

1. Copy the contents of `starter/` into the root of **your group's project folder** on the group laptop. If it is not under version control yet, run `git init` there. Then commit. Everything stays local: no remote repository, and nothing in this lab needs Azure DevOps.
2. Create a virtual environment and install:
   ```bash
   python -m venv .venv
   # Windows: .venv\Scripts\activate    macOS/Linux: source .venv/bin/activate
   pip install -r requirements.txt
   pytest -q            # runs without Azure, using a fake model
   ```
3. **No model yet?** Create your resource group and model (0a below). Skip this if your coordinator has given your group one.
4. Copy `.env.example` to `.env` and fill in the five values (0b below). Tonight `.env` holds a secret, the API key: the starter's `.gitignore` already keeps it out of commits.
5. Check the whole path works before the clock starts (0c below).

### 0a. Create your resource group and model (once per group)

Skip this if your programme coordinator has already given your group a resource group with a chat model in it. Otherwise your platform lead does it once, on the group laptop, signed in to their lab account (`az login`, as in the session 1 readiness lab). It takes about ten minutes, so start before the clock does.

**1. Choose names.** Every group uses the same pattern, so anyone helping can find your resources. Replace `<g>` with your group letter (`a` to `e`) and `<initials>` with the platform lead's initials, all lower case.

| What | Pattern | Example, group A | Rule |
| --- | --- | --- | --- |
| Resource group | `rg-fde-group-<g>` | `rg-fde-group-a` | Letters, digits, hyphens |
| Azure OpenAI resource | `aoai-fde-group-<g>-<initials>` | `aoai-fde-group-a-pb` | Must be unique across Azure: the initials take care of that |
| Chat deployment | `chat` | `chat` | Same for every group; this is what goes in `.env` |
| Container App (step 4) | `app-fde-group-<g>` | `app-fde-group-a` | 2 to 32 letters, digits or hyphens |

**2. Create the resource group** in East US 2, the region tested in the readiness lab:

```bash
az group create --name rg-fde-group-a --location eastus2 --tags programme=fde group=a
```

**3. Create the Azure OpenAI resource.** The custom domain is what makes keyless sign-in work: do not leave it out.

```bash
az cognitiveservices account create -g rg-fde-group-a -n aoai-fde-group-a-pb \
  -l eastus2 --kind OpenAI --sku S0 --custom-domain aoai-fde-group-a-pb --yes
```

**4. Deploy the chat model:**

```bash
az cognitiveservices account deployment create -g rg-fde-group-a -n aoai-fde-group-a-pb \
  --deployment-name chat --model-name gpt-5.4-mini --model-version 2026-03-17 \
  --model-format OpenAI --sku-name GlobalStandard --sku-capacity 10
```

`--sku-capacity 10` asks for 10,000 tokens per minute, plenty for one group. If it fails on quota, try `--sku-capacity 1`.

**5. Get the key, for tonight only.** As the resource's creator you can read its key, even though you cannot yet be given the role for keyless sign-in:

```bash
az cognitiveservices account keys list -g rg-fde-group-a -n aoai-fde-group-a-pb --query key1 -o tsv
```

Paste it into `.env` as `AZURE_OPENAI_API_KEY`, and nowhere else.

**Later, keyless.** Once your programme coordinator confirms your lab account has the *Cognitive Services OpenAI User* role, run `az logout` and `az login`, delete the `AZURE_OPENAI_API_KEY` line from `.env`, and run the app again: it signs in with your `az login`, no key. Then regenerate the key you used: `az cognitiveservices account keys regenerate -g rg-fde-group-a -n aoai-fde-group-a-pb --key-name key1`.

**If something is refused:** a `RequestDisallowedByPolicy` error names the lab policy that blocked it. From the session 1 `azure-lab` folder, run `python readiness/4-test-provision.py --policies` and send the output to your programme coordinator.

### 0b. Fill in `.env`

```dotenv
AZURE_OPENAI_ENDPOINT=https://<your-resource>.openai.azure.com
AZURE_OPENAI_CHAT_DEPLOYMENT=<your-chat-deployment>
AZURE_OPENAI_API_VERSION=2025-04-01-preview
PROMPT_VERSION=v1
AZURE_OPENAI_API_KEY=<key1, tonight only>
```

| Variable | What it is | Where to find it |
| --- | --- | --- |
| `AZURE_OPENAI_ENDPOINT` | The address of your Azure OpenAI resource in Microsoft Foundry | Your `readiness/lab-config.json` from session 1 (`openai_endpoint`), or the commands below |
| `AZURE_OPENAI_CHAT_DEPLOYMENT` | The name **you or your coordinator gave the deployment**, not the model name | `chat_deployment` in `lab-config.json`, or the commands below |
| `AZURE_OPENAI_API_VERSION` | The API version the starter is tested with | Leave as `2025-04-01-preview` |
| `PROMPT_VERSION` | Which file in `prompts/` the app loads | `v1` tonight; `v2` when you write `prompts/v2.md` |
| `AZURE_OPENAI_API_KEY` | Temporary, tonight only: the resource's key | Step 5 above: `az cognitiveservices account keys list ... --query key1 -o tsv`. Delete the line once keyless sign-in works |

**Fill-in rules:** one `NAME=value` per line, no quotes, no spaces around `=`. Replace every placeholder, including the angle brackets. If a value shows `\u003c` or `\u003e` (an escaped `<` or `>`, as JSON files write them), it is still a placeholder.


**With the Azure CLI** (signed in with `az login`). Names follow the group pattern above; the example is group A.

```bash
# 0. Not sure of the names? List what your lab account can see
az group list --query "[].name" -o table
az cognitiveservices account list --query "[].{name:name, group:resourceGroup}" -o table

# 1. Your Azure OpenAI resource and its endpoint
az cognitiveservices account list -g rg-fde-group-a \
  --query "[].{name:name, kind:kind, endpoint:properties.endpoint}" -o table

# 2. The deployments on that resource: use the value in the "deployment" column
az cognitiveservices account deployment list -g rg-fde-group-a -n aoai-fde-group-a-pb \
  --query "[].{deployment:name, model:properties.model.name, version:properties.model.version}" -o table
```

With the pattern, group A's `.env` reads:

```dotenv
AZURE_OPENAI_ENDPOINT=https://aoai-fde-group-a-pb.openai.azure.com
AZURE_OPENAI_CHAT_DEPLOYMENT=chat
AZURE_OPENAI_API_VERSION=2025-04-01-preview
PROMPT_VERSION=v1
AZURE_OPENAI_API_KEY=<key1, from step 5 above>
```

Pick the resource whose kind is `OpenAI` or `AIServices`. Its endpoint ends in `.openai.azure.com` or `.cognitiveservices.azure.com`: either works. In the second command, choose the deployment whose model is `gpt-5.4-mini`. If the second command lists nothing, the model was never deployed: run step 4 of 0a, and wait a few minutes before calling it.

**In the browser:** use the [Azure portal](https://portal.azure.com), not the Foundry portal. Open your resource group, then your Azure OpenAI resource: the endpoint is on **Overview**, and key 1 is under **Keys and Endpoint**. Do **not** create a Foundry project at ai.azure.com: the lab policy blocks it, and you do not need one. The new Foundry portal lists only projects, so your resource may not appear there at all; the CLI commands above are the reliable route.

### 0c. Check it works

Do this before Step 1. You need two terminals, both in the starter folder with `.venv` activated:

1. Terminal 1 starts the app and leaves it running: `uvicorn app.main:app --reload --env-file .env`. Wait for `Application startup complete`; with a key in `.env` it also prints the API-key warning.
2. Terminal 2 calls it: `python scripts/try.py --customer CUST-ACME --email "Where is 4471?"`. It should return JSON.

If it fails, read the last line of the error in terminal 1:

| You see | It means |
| --- | --- |
| `actively refused it` (in terminal 2) | Terminal 1 is not running the app |
| `getaddrinfo failed`, `Connection error` | `AZURE_OPENAI_ENDPOINT` is a placeholder or has a typo |
| `404`, `deployment ... does not exist` | `AZURE_OPENAI_CHAT_DEPLOYMENT` is not your deployment's name, or the model is not deployed yet |
| `401` | `AZURE_OPENAI_API_KEY` is missing or wrong |

After any change to `.env`, **restart the app** (Ctrl+C in terminal 1, then the same `uvicorn` command): it reads `.env` only when it starts.

## Step 1: prompt v1 and the schema (20 min)

- Replace the Meridian content in `prompts/v1.md` with your first task, keeping all seven parts: role, task, context, constraints, examples, output, when unsure. Keep the untrusted-text fence.
- Change `app/schema.py` to the fields your task needs. Keep strict mode rules: every property required, `additionalProperties: false`, nullable fields as `["string", "null"]`.
- Fill in [`../templates/prompt-spec.md`](../templates/prompt-spec.md) as `prompts/v1-spec.md`. **Commit before testing**, so v2 has something to be compared with.

## Step 2: five examples (10 min)

Run five inputs from your case material, two of them edge cases and one adversarial (for example, an email that tells the model to ignore its rules). Run them locally, with the app running in terminal 1 as in 0c, one `try.py` call per input from terminal 2. The Foundry chat playground is optional: the lab policy and the new portal may not give you one.

```bash
# terminal 2, with the app running in terminal 1
python scripts/try.py --customer CUST-ACME --email "Where is 4471? The carton looked crushed."
```

Record each result in `examples/run-1.md` (template: [`../templates/examples-run.md`](../templates/examples-run.md)). Wrong answers are the valuable rows.

## Step 3: one tool (15 min)

Replace `get_shipment_status` with one **read-only** tool for your case. The starter reads `data/shipments.json` as a mock API. Use your case's sample data the same way.

- Write the description as if for a new joiner: the model picks tools by reading it.
- Validate every argument in code. Check the caller may see the record.
- Return errors as data (`not_found`, `not_permitted`), never as exceptions to the model.
- Add a test to `tests/` for the permission check.

## Step 4: deploy and call it (25 min)

Your platform lead owns this step. Tonight you deploy **by hand** with one Azure CLI command: no pipeline needed. The automated pipeline comes in the deployment sessions, when there is something worth protecting with it.

1. From the root of your project folder (where the `Dockerfile` is), build in Azure and deploy in one go:
   ```bash
   az containerapp up \
     --name app-fde-group-a --resource-group rg-fde-group-a --location eastus2 \
     --source . --ingress external --target-port 8000 \
     --env-vars AZURE_OPENAI_ENDPOINT=<your-endpoint> AZURE_OPENAI_CHAT_DEPLOYMENT=<your-deployment> \
                AZURE_OPENAI_API_VERSION=2025-04-01-preview PROMPT_VERSION=v1
   ```
   It builds the image in a container registry in Azure (no Docker needed on your laptop), creates the Container App and prints its URL. Run the same command again after each change.
2. Give the app the key as a **secret**, not as a plain setting, so it never shows in the app's configuration:
   ```powershell
   $key = az cognitiveservices account keys list -g rg-fde-group-a -n aoai-fde-group-a-pb --query key1 -o tsv
   az containerapp secret set -n app-fde-group-a -g rg-fde-group-a --secrets aoai-key=$key
   az containerapp update -n app-fde-group-a -g rg-fde-group-a --set-env-vars AZURE_OPENAI_API_KEY=secretref:aoai-key
   ```
   In bash, the first line is `key=$(az cognitiveservices account keys list -g rg-fde-group-a -n aoai-fde-group-a-pb --query key1 -o tsv)`. Later sessions replace the secret with the app's own managed identity: no key at all.
3. Call the live endpoint:
   ```bash
   python scripts/try.py --url https://<your-app-url> --customer CUST-ACME --email "Where is 3310?"
   ```
4. Check that the usage lines reached the logs:
   ```bash
   az containerapp logs show -n app-fde-group-a -g rg-fde-group-a --tail 20
   ```

**If you cannot deploy at all,** run locally against Foundry (`uvicorn app.main:app --env-file .env`) and deploy at the start of session 4. A slice that runs locally, with its usage log, still counts tonight.

**Later: the pipeline.** The template in [`pipelines/`](pipelines/) builds and deploys on every push. You will switch to it once your Azure DevOps project and its service connection are ready.

## Step 5: logs and judgement log (5 min)

- Confirm at least one usage line with input and output tokens.
- In `judgement-log.md`, write **Approach** (the rung you are on, and why), **Economics** (tokens for one typical call, from your log) and **Evidence** (how many of the five examples were right).

## Done looks like

- [ ] `prompts/v1.md` and the schema committed before testing
- [ ] Five examples recorded, with verdicts
- [ ] One tool whose arguments are checked in code, with a permission test
- [ ] Endpoint deployed (or running locally, with a reason) and called
- [ ] The key only in `.env` and the Container App secret: not in code, a commit, a chat message or a screenshot
- [ ] Usage log lines with token counts
- [ ] Judgement log updated

## If you get stuck

| Symptom | Likely cause |
| --- | --- |
| `DefaultAzureCredential failed to retrieve a token` | Not signed in: run `az login`. In Azure, the app's identity is missing or `AZURE_CLIENT_ID` is not set for a user-assigned identity. |
| `401` from the model | Tonight: the key is missing or wrong in `.env`, or the app did not load `.env` (use `--env-file .env`). Keyless, later: your sign-in lacks the *Cognitive Services OpenAI User* role. |
| `getaddrinfo failed` or `APIConnectionError: Connection error` in terminal 1 | The app cannot find the endpoint's address: `AZURE_OPENAI_ENDPOINT` is still the placeholder or has a typo. Copy it from `az cognitiveservices account show -g rg-fde-group-a -n aoai-fde-group-a-pb --query properties.endpoint -o tsv`, then **restart** the app: it reads `.env` only when it starts. |
| `404 DeploymentNotFound` | `AZURE_OPENAI_CHAT_DEPLOYMENT` is the deployment name, not the model name. |
| `400` mentioning `response_format` | The deployment's model or the API version does not support structured outputs. Ask your programme coordinator. |
| `az containerapp up` fails while building | The registry's cloud build may be blocked in your lab subscription. Tell your programme coordinator, and run locally for tonight. |
| `401` from the deployed app only | The secret or the `secretref` setting is missing: repeat Step 4.2. |
