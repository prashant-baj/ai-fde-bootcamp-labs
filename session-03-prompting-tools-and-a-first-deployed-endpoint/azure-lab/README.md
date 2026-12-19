# Session 3 Azure lab: your first task, end to end

Two labs. **Lab 1, in the session:** your case's first slice working on your laptop, against your own model in Azure. **Lab 2, homework before session 4:** the same app in Azure Container Apps, and from then on you test only the deployed app.

| Lab | What you build | Where it runs | Time |
| --- | --- | --- | --- |
| [Quick start](QUICKSTART.md) | Your model, your `.env`, one call | Laptop, model in Azure | 20 min (part of lab 1) |
| [Lab 1: on your laptop](lab-1-local.md), in the session | Your prompt, schema, five examples, one tool with mock data, a code rule, usage log | Laptop, model in Azure | about 90 min |
| [Lab 2: in Azure Container Apps](lab-2-container-app.md), homework | The same app, deployed, called at its URL | Azure | about 30 min, before session 4 |

**You need:** the [session 1 readiness lab](../../session-01-customer-discovery-and-problem-framing/azure-lab/) passed, your lab user and password, Microsoft Authenticator on your phone, and your group's project folder.

**Sign-in:** on your laptop the app is keyless, using your `az login`. The deployed app has no sign-in of its own, and lab accounts cannot give it a role, so lab 2 gives it the resource's key as a Container App secret. Never put a key in code or a commit.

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
| `app/llm.py` | The model client: keyless by default (`DefaultAzureCredential`); uses `AZURE_OPENAI_API_KEY` only if it is set, as in lab 2 |
| `app/schema.py` | The output contract, strict JSON schema plus Pydantic validation |
| `app/tools.py` | Tool definition, argument validation, permission check |
| `app/triage.py` | The loop: the model proposes, code disposes |
| `app/usage.py` | The usage log record you will cost from later |
| `prompts/v1.md` | The prompt as a specification, all seven parts |

| `scripts/setup-azure.ps1` | Lab 1: creates your resource group, model and `.env` |
| `scripts/check_model.py` | Lab 1: checks the whole path to your model, with plain fixes |
| `scripts/try.py` | Both labs: sends one email to the app, locally or at `--url` |
| `scripts/deploy-azure.ps1` | Lab 2: builds and deploys to Container Apps, with the key as a secret |

## Reference: setting up by hand

The [quick start](QUICKSTART.md) does all of this with one script. Use this section only if you need to do a step yourself.

### A. Create your resource group and model (once per group)

Skip this if your programme coordinator has already given your group a resource group with a chat model in it. Otherwise your platform lead does it once, on the group laptop, signed in to their lab account (`az login`, as in the session 1 readiness lab). It takes about ten minutes, so start before the clock does.

**The quick way: one script.** From the `starter` folder, signed in with `az login`:

```powershell
.\scripts\setup-azure.ps1 -Group a -Initials pb
```

(bash: `./scripts/setup-azure.sh a pb`.) It creates the three items below with the group pattern's names, keeps anything that already exists, and prints the lines for `.env`. Add `-WithKey` only if keyless sign-in fails and your coordinator says to use the key. If PowerShell refuses to run scripts, first run `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass`.

**`AADSTS50076` or "you must use multi-factor authentication"** while the script creates something: reading worked, but changes need a sign-in with multi-factor authentication (MFA). A plain `az login` on Windows can reuse your password-only sign-in, so:

```powershell
az config set core.enable_broker_on_windows=false   # once: sign in through the browser
az logout
az login --tenant "<tenant from the error>" --scope "https://management.core.windows.net//.default" --claims-challenge "<value from the error>"
```

Copy the `az login` line exactly as the error prints it. In the browser, enter the lab password, then approve in Microsoft Authenticator. If it says *More information required*, set up Authenticator on your phone first: once only. Then run the script again: it keeps what already exists.

**Lab resources may not last between sessions.** If `nslookup <your-resource>.openai.azure.com` says *Non-existent domain*, or `az group list` comes back empty, the lab subscription was cleaned: run the script again and update `.env`.

The steps below are what the script does, if you prefer to run them by hand.

**1. Choose names.** Every group uses the same pattern, so anyone helping can find your resources. Replace `<g>` with your group letter (`a` to `e`) and `<initials>` with the platform lead's initials, all lower case.

| What | Pattern | Example, group A | Rule |
| --- | --- | --- | --- |
| Resource group | `rg-fde-group-<g>` | `rg-fde-group-a` | Letters, digits, hyphens |
| Azure OpenAI resource | `aoai-fde-group-<g>-<initials>` | `aoai-fde-group-a-pb` | Must be unique across Azure: the initials take care of that |
| Chat deployment | `chat` | `chat` | Same for every group; this is what goes in `.env` |
| Container App (lab 2) | `app-fde-group-<g>` | `app-fde-group-a` | 2 to 32 letters, digits or hyphens |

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

**5. Only if keyless sign-in fails: get the key.** As the resource's creator you can read its key:

```bash
az cognitiveservices account keys list -g rg-fde-group-a -n aoai-fde-group-a-pb --query key1 -o tsv
```

Paste it into `.env` as `AZURE_OPENAI_API_KEY`, and nowhere else.

**Later, keyless.** Once your programme coordinator confirms your lab account has the *Cognitive Services OpenAI User* role, run `az logout` and `az login`, delete the `AZURE_OPENAI_API_KEY` line from `.env`, and run the app again: it signs in with your `az login`, no key. Then regenerate the key you used: `az cognitiveservices account keys regenerate -g rg-fde-group-a -n aoai-fde-group-a-pb --key-name key1`.

**If something is refused:** a `RequestDisallowedByPolicy` error names the lab policy that blocked it. From the session 1 `azure-lab` folder, run `python readiness/4-test-provision.py --policies` and send the output to your programme coordinator.

### B. Fill in `.env`

```dotenv
AZURE_OPENAI_ENDPOINT=https://<your-resource>.openai.azure.com
AZURE_OPENAI_CHAT_DEPLOYMENT=<your-chat-deployment>
AZURE_OPENAI_API_VERSION=2025-04-01-preview
PROMPT_VERSION=v1
# AZURE_OPENAI_API_KEY=<key1, only if keyless fails>
```

| Variable | What it is | Where to find it |
| --- | --- | --- |
| `AZURE_OPENAI_ENDPOINT` | The address of your Azure OpenAI resource in Microsoft Foundry | Your `readiness/lab-config.json` from session 1 (`openai_endpoint`), or the commands below |
| `AZURE_OPENAI_CHAT_DEPLOYMENT` | The name **you or your coordinator gave the deployment**, not the model name | `chat_deployment` in `lab-config.json`, or the commands below |
| `AZURE_OPENAI_API_VERSION` | The API version the starter is tested with | Leave as `2025-04-01-preview` |
| `PROMPT_VERSION` | Which file in `prompts/` the app loads | `v1` first; `v2` when you write `prompts/v2.md` |
| `AZURE_OPENAI_API_KEY` | Fallback only, if keyless sign-in fails: the resource's key | Step 5 above: `az cognitiveservices account keys list ... --query key1 -o tsv`. Delete the line once keyless sign-in works |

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

### C. Check it works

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

