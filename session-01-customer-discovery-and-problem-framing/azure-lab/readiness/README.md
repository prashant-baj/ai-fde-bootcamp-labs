# Readiness checks

For step-by-step participant instructions, see the **[session 1 readiness lab](../)**. This page is the reference for the scripts.

Three steps, in order. Each one tells you the next. Run them from the session 1 lab folder (`session-01-customer-discovery-and-problem-framing/azure-lab`).

| Step | What it checks | Windows | macOS / Linux | When |
| --- | --- | --- | --- | --- |
| 1 | Local tools and network | `powershell -ExecutionPolicy Bypass -File readiness/1-check-local-tools.ps1` | `bash readiness/1-check-local-tools.sh` | Before session 1 |
| 2 | Azure sign-in with your **vLabs lab account** | `powershell -ExecutionPolicy Bypass -File readiness/2-azure-login.ps1` | `bash readiness/2-azure-login.sh` | At the start of every lab session |
| 3 | Access to every Azure capability the labs use (a Python script: create and activate `.venv` first, see step 3) | `python readiness\3-check-azure-access.py` | `python readiness/3-check-azure-access.py` | Before session 3, and whenever something fails |

## Step 1: local tools

Checks git, Python 3.11+ with `venv`, VS Code, the Azure CLI and its `azure-devops` extension, and that you can reach GitHub, the Python package index, Microsoft sign-in, the Azure portal, Microsoft Foundry and Azure DevOps. It changes nothing.

- **FAIL** must be fixed before session 3. If you cannot install the Azure CLI on your laptop, tell your programme coordinator now.
- **WARN** is recommended, not required.

## Step 2: sign in with your vLabs lab account

Your Azure resources live in a lab subscription provided through **vLabs**. You never use your work account for the labs.

1. **Start your lab in the vLabs portal** and wait until it shows as running. Lab credentials only work while the lab is running.
2. Open the lab details page. You need four fields from it:

   | vLabs field | What it is | Saved? |
   | --- | --- | --- |
   | `loginId` | The lab user name (ends in `.onmicrosoft.com`) | Yes |
   | `loginpassword` | The lab password: you type it in the Microsoft sign-in window, not in the terminal | **Never** |
   | `eaTenantId` | The lab tenant | Yes |
   | `eaSubscriptionGuid` | The lab subscription | Yes |

3. Run step 2 with `-All` (Windows) or `--all` (macOS/Linux) the first time. It asks for loginId, eaTenantId and eaSubscriptionGuid, then your group's resource details from your programme coordinator's message (press Enter to skip any you do not have yet).

   These are saved to `readiness/lab-config.json`, which git ignores. On later runs, press Enter to keep the saved values.

The script then opens the Microsoft sign-in. Enter the loginId and loginpassword and **complete MFA if the lab tenant asks for it**: the lab tenant requires MFA to create or change resources, so a sign-in without it fails later with `AADSTS50076`. On Windows the sign-in may be a **Windows 'Sign in' window** listing your own accounts: do not pick them; choose **Work or school account** under *Use a different account*. If a browser signs you in with your work account automatically, run step 2 with `-DeviceCode` (Windows) or `--device` (macOS/Linux), and open the sign-in page it shows in a **private browser window**.

`-UsePassword` (Windows) or `--use-password` (macOS/Linux) asks for the loginpassword in the terminal and signs in without a browser. Use it only for a lab tenant that does not require MFA.

On a company laptop, if sign-in stops with `CERTIFICATE_VERIFY_FAILED ... self-signed certificate in certificate chain`, the company network is re-signing HTTPS traffic: run `.\0-fix-certificates.ps1` (macOS: `./0-fix-certificates.sh`) once, open a new terminal, and sign in again. The script checks for this before it signs in.

You can run the scripts from the lab folder or from inside the `readiness` folder.

The script then selects the lab subscription, stops if you are signed in with any account other than the lab user, and sets your Azure DevOps defaults.

## Step 3: test access

`3-check-azure-access.py` is a Python script. Run it inside a virtual environment from the lab folder. Full walkthrough: [session 1 readiness lab, Part C](../#part-c-test-your-azure-access-10-min).

First time only, create the environment and install the packages:

| Windows (PowerShell) | macOS / Linux |
| --- | --- |
| `python -m venv .venv` (or `py -3 -m venv .venv`) | `python3 -m venv .venv` |
| `.venv\Scripts\Activate.ps1` | `source .venv/bin/activate` |
| `pip install -r readiness\requirements.txt` | `pip install -r readiness/requirements.txt` |

Then, every time (with `(.venv)` showing in your prompt):

| Windows | macOS / Linux |
| --- | --- |
| `python readiness\3-check-azure-access.py` | `python readiness/3-check-azure-access.py` |

Options: `--write-tests` (also create and delete a test search index), `--only devops,search` (re-test named areas), `--config <path>`, `--help`.

| Area | What it proves |
| --- | --- |
| sign-in | You are signed in with the lab account, on the lab subscription |
| azure | You can read your group's resource group |
| models | Keyless calls to your chat and embedding deployments; structured output with tools works (needed from session 3) |
| search | You can list indexes in Azure AI Search keyless; with `--write-tests`, that you can create one (session 4) |
| docs | Azure AI Document Intelligence can analyse a document for you |
| storage | You can list your case documents in Blob Storage |
| deploy | Your container registry and Container App are visible, and the app has a managed identity |
| devops | Optional, not needed for now: skipped unless Azure DevOps details are set |

- Values left as `<...>` in `lab-config.json` are skipped, so you can run step 3 early and again when you have more details.
- Re-test one area with `--only`, for example `--only devops,search`.
- Every check is keyless. No key, token or password is read, stored or printed. If a check fails, send the FAIL line to your programme coordinator, never a token or password.

## Step 4 (optional): prove you can create resources

Step 3 skips anything not yet in `lab-config.json`. Step 4 needs no group details: it creates a temporary resource group, creates test resources in it, uses them, and **deletes everything at the end**. Run it inside your `.venv`, after step 2.

| Command | What it does | Time |
| --- | --- | --- |
| `python readiness/4-test-provision.py` | **Quick.** Registers resource providers, creates a resource group and a keyless storage account, grants you a data role and writes and reads a blob. Then *validates without creating* an Azure OpenAI account, a free AI Search service, a free Document Intelligence resource, a container registry and a Container Apps environment, which catches blocked regions, blocked SKUs and policy denials at no cost | about 3 min |
| `python readiness/4-test-provision.py --full` | Quick, plus it really creates an Azure OpenAI account, deploys a small chat model and calls it keyless, and creates a registry, a Container Apps environment and a hello-world app that must answer over HTTPS | 10 to 15 min |
| `... --full --include-free-tiers` | Also creates a free AI Search service and a free Document Intelligence resource. Skipped if the subscription already has one, because only one free one of each is allowed | adds about 5 min |
| `python readiness/4-test-provision.py --cleanup` | Deletes test resource groups left behind by an interrupted run | 1 min |

Other options: `--policies` (list the Azure Policy rules on the subscription: allowed regions, services and SKUs), `--location <region>` (default `eastus2`, or `location` in `lab-config.json`), `--model name:version` (default `gpt-5.4-mini:2026-03-17`), `--keep` (do not delete, to inspect in the portal; then run `--cleanup`).

- Everything is tagged `purpose=readiness-test`. Azure OpenAI and Document Intelligence resources are purged after deletion, so they do not hold names or quota.
- A `WARN` on *Grant yourself ...* means your lab account cannot assign roles. That is a normal lab restriction: the programme coordinator assigns data roles to your group's resources instead. Tell your programme coordinator.
- A `FAIL` on *Allowed: ...* or *Deploy ...* usually means a region, SKU or quota limit on the lab subscription. When Azure Policy blocks it, the script prints the policy name and its allowed values under the FAIL line. To see every policy on the lab subscription, run `python readiness/4-test-provision.py --policies`. Send the FAIL lines and policy lines to your programme coordinator.
