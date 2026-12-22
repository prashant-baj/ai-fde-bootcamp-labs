# Session 1 Azure lab: readiness

**Goal:** your laptop is ready, you are signed in to Azure with your vLabs lab account, and you have proved access to every Azure service the labs use.

**Time:** about 30 minutes the first time, 5 minutes in later sessions.

**When:** in session 1, as an 18-minute lab (Parts A to C). Anything still failing is fixed before session 3. Repeat Part B at the start of every session with an Azure lab.

**Scripts:** in [`readiness/`](readiness/), next to this guide. Run every command from this folder (`session-01-customer-discovery-and-problem-framing/azure-lab`). You use the sign-in script again at the start of every session with an Azure lab.

| Part | What you do | Script |
| --- | --- | --- |
| A | Check your laptop: tools and network | `readiness/1-check-local-tools` |
| B | Start your vLabs lab and sign in to Azure with it | `readiness/2-azure-login` |
| C | Test access to models, search, storage, deployment and Azure DevOps | `readiness/3-check-azure-access.py` |
| D | Optional: create, use and delete test resources | `readiness/4-test-provision.py` |

> **Use the lab account, never your work or personal account.** All Azure work in this programme happens in the lab subscription that vLabs gives you.

## What you need before you start

Check this list before session 1. If something is missing and you cannot install it yourself, raise a request with your IT team now: installs and firewall changes can take a few days. Part A checks most of it for you.

### Software on your laptop

| Software | Version | Needed for | If it is missing |
| --- | --- | --- | --- |
| Git | Any recent version | Cloning this repository, and keeping your group's local project folder under version control | [git-scm.com](https://git-scm.com/downloads) |
| Python | 3.11 or later, with `venv` and `pip` | The readiness checks, then every lab's code | [python.org](https://www.python.org/downloads/). On Windows, tick *Add python.exe to PATH* |
| Azure CLI | Any recent version | Signing in to Azure, and every Azure lab | [Install the Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli). Usually needs your IT team on a managed laptop |
| Azure DevOps extension for the Azure CLI | Any | Checking your Azure DevOps project | `az extension add --name azure-devops` |
| Visual Studio Code | Any recent version | Editing and running the labs (recommended) | [code.visualstudio.com](https://code.visualstudio.com) |
| VS Code extensions | Python; GitHub Copilot and Copilot Chat | Running code; the AI assistant used in workshops | Install from the Extensions view in VS Code |
| A terminal | Windows PowerShell 5.1 or later, or bash on macOS and Linux | Running the scripts | Built in |

You do not need Docker on your laptop: container images are built in Azure. You do not need administrator rights after the software above is installed.

### Accounts and access

| Access | What it is | Where it comes from |
| --- | --- | --- |
| vLabs portal | Starts your lab and shows your lab account details: `loginId`, `loginpassword`, `eaTenantId`, `eaSubscriptionGuid` | The joining details from your programme coordinator |
| Lab account (Microsoft Entra ID) | The account you sign in to Azure with, in the lab tenant. It may ask you to set up multi-factor authentication (MFA) the first time | vLabs, shown on the lab details page while the lab is running |
| Azure subscription | Where your group's resources run | vLabs. The lab must be **running** to use it |
| Azure DevOps | Not needed for now: group work stays in a local folder, deployed by hand | Your programme coordinator will say when it is needed |
| GitHub Copilot | The AI assistant in VS Code | Your organisation's Copilot licence. Sign in to it in VS Code |
| This repository | Lab guides and scripts | Public on GitHub: no account needed to clone it |

### Network access

Your laptop must reach these sites, including through any company proxy or VPN. Part A tests the first group.

| Site | Used for |
| --- | --- |
| `github.com` | Cloning this repository |
| `pypi.org`, `files.pythonhosted.org` | Installing Python packages |
| `login.microsoftonline.com` | Signing in with your lab account |
| `portal.azure.com`, `management.azure.com` | The Azure portal and the Azure CLI |
| `ai.azure.com` | Microsoft Foundry, where the models run |
| `dev.azure.com` | Azure DevOps |
| The vLabs portal | Starting your lab (address in your joining details) |

**Company laptops:** many company networks inspect HTTPS traffic and re-sign it with the company's own certificate. Browsers trust it; the Azure CLI and Python do not, and fail with `CERTIFICATE_VERIFY_FAILED ... self-signed certificate in certificate chain`. The fix takes a minute and needs no administrator rights: see [Troubleshooting](#company-network-certificate_verify_failed).

From session 3 your code also calls the Azure services directly. Ask your IT team to allow these domains if your network filters traffic:

| Domain | Service |
| --- | --- |
| `*.openai.azure.com`, `*.cognitiveservices.azure.com` | Azure OpenAI and Document Intelligence |
| `*.search.windows.net` | Azure AI Search |
| `*.blob.core.windows.net` | Azure Storage |
| `*.azurecr.io` | Azure Container Registry |
| `*.azurecontainerapps.io` | Your deployed app on Azure Container Apps |

### On your laptop, you must be allowed to

- Run PowerShell scripts with `-ExecutionPolicy Bypass`, or set the policy for your own user (Part C shows how).
- Create a Python virtual environment and install packages with `pip`.
- Open a browser window for Microsoft sign-in, and complete MFA on your phone if the lab tenant asks for it.

---

## Part A: check your laptop (10 min)

### A1. Clone this repository

Open a terminal (on Windows, PowerShell or the VS Code terminal) and run:

```bash
git clone https://github.com/prashant-baj/ai-fde-bootcamp-labs.git
cd ai-fde-bootcamp-labs/session-01-customer-discovery-and-problem-framing/azure-lab
```

Stay in this folder for the whole lab: every command below runs from here.

### A2. Run the local tools check

| Windows | macOS / Linux |
| --- | --- |
| `powershell -ExecutionPolicy Bypass -File readiness\1-check-local-tools.ps1` | `bash readiness/1-check-local-tools.sh` |

It checks git, Python 3.11 or later with `venv`, VS Code, the Azure CLI and its `azure-devops` extension, and that you can reach GitHub, the Python package index, Microsoft sign-in, the Azure portal, Microsoft Foundry and Azure DevOps. It changes nothing on your laptop.

**Expected result:** every line shows `PASS` or `WARN`, and the last line says *Local tools ready*.

| If you see | Do this |
| --- | --- |
| `FAIL git` or `FAIL Python 3.11+` | Install it from the link shown, open a new terminal, run the check again |
| `FAIL Azure CLI` | Install the Azure CLI, or ask your IT team. Tell your programme coordinator before session 3 |
| `FAIL az devops extension` | Run `az extension add --name azure-devops` |
| `WARN Azure CLI on PATH` | The CLI is installed but this terminal cannot see it. Close **all** VS Code windows and reopen VS Code (see Troubleshooting) |
| `FAIL Reach ...` | Your network or proxy blocks that site. Send the line to your programme coordinator |

---

## Part B: start your lab and sign in (10 min)

### B1. Start your lab in the vLabs portal

1. Sign in to the **vLabs portal** with the details you received.
2. Open your lab and click **Start**. Wait until the lab shows as **running**. The lab credentials work only while the lab is running.
3. Open the **lab details** page and keep it open. You need these four fields:

| vLabs field | What it is | How to copy it |
| --- | --- | --- |
| **loginId** | Your lab user name. It ends in `.onmicrosoft.com` | Select and copy |
| **loginpassword** | Your lab password | Click the **eye** icon to reveal it, or the **copy** button |
| **eaTenantId** | The lab tenant | Select and copy |
| **eaSubscriptionGuid** | The lab subscription | Select and copy |

### B2. Run the sign-in script

The first time, run it with the "all" option so it also records your group's details from your programme coordinator's message:

| Windows | macOS / Linux |
| --- | --- |
| `powershell -ExecutionPolicy Bypass -File readiness\2-azure-login.ps1 -All` | `bash readiness/2-azure-login.sh --all` |

Answer the prompts:

1. `Is your vLabs lab started and running?` type `y`.
2. `loginId`, paste the **loginId**.
3. `eaTenantId`, paste the **eaTenantId**.
4. `eaSubscriptionGuid`, paste the **eaSubscriptionGuid**.
5. Your group's details (resource group, endpoints, deployment names, Azure DevOps details only if your coordinator sends them): copy them from your programme coordinator's message. Press **Enter** to skip any you do not have yet.

The script saves these values to `readiness/lab-config.json`. You type the **loginpassword** only in the Microsoft sign-in window, never in the terminal. That file never leaves your laptop: git ignores it.

### B3. Complete the sign-in

The script opens the Microsoft sign-in. Sign in as the lab account:

- **A Windows "Sign in" window** listing accounts you already use: **do not pick them**. Under *Use a different account*, choose **Work or school account**, then enter the **loginId** and **loginpassword**.
- **A browser page:** if it shows your own account, choose **Use another account**, then enter the loginId and loginpassword.
- **Multi-factor authentication (MFA):** the lab tenant may ask for a second step, such as approving a sign-in in Microsoft Authenticator or entering a code. Follow the prompts. If it asks you to set up MFA for the lab account, complete the setup, then sign in. Your programme coordinator will tell you if your lab uses a different method.

The sign-in must happen in this window, with MFA, because the lab tenant requires MFA to create or change resources. A sign-in without MFA can read resources but fails later with `AADSTS50076`.

**Expected result:**

```
Signed in:
  User         : <your loginId>
  Tenant       : <your eaTenantId>
  Subscription : <lab subscription name> (<your eaSubscriptionGuid>)
```

The script stops with an error if you are signed in with any account other than your loginId.

### Every later session

Start the lab in vLabs, open a terminal in this folder, then run the script **without** `-All` / `--all`. Press **Enter** to keep each saved value, then sign in (with MFA) in the sign-in window.

---

## Part C: test your Azure access (10 min)

`3-check-azure-access.py` is a **Python** script, not a PowerShell or bash script. You run it with Python, inside a virtual environment (`.venv`) that holds the packages it needs. You create the environment once; after that you only activate it.

Run every command below from this lab's folder (`session-01-customer-discovery-and-problem-framing/azure-lab`), in the same terminal where you ran Part B.

### C1. First time only: create the environment and install the packages

**Windows (PowerShell or the VS Code terminal)**

```powershell
cd ai-fde-bootcamp-labs/session-01-customer-discovery-and-problem-framing/azure-lab   # skip if you are already there
python -m venv .venv                     # if "python" is not found, use: py -3 -m venv .venv
.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
pip install -r readiness\requirements.txt
```

If `Activate.ps1` is blocked with *running scripts is disabled on this system*, run this once, then activate again:

```powershell
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
```

In Command Prompt (`cmd`) instead of PowerShell, activate with `.venv\Scripts\activate.bat`.

**macOS / Linux**

```bash
cd ai-fde-bootcamp-labs/session-01-customer-discovery-and-problem-framing/azure-lab   # skip if you are already there
python3 -m venv .venv
source .venv/bin/activate
python -m pip install --upgrade pip
pip install -r readiness/requirements.txt
```

**How you know it worked:** your prompt now starts with `(.venv)`, and the install ends with *Successfully installed ...*. The `.venv` folder is ignored by git.

### C2. Run the access check

With `(.venv)` showing at the start of your prompt:

| Windows | macOS / Linux |
| --- | --- |
| `python readiness\3-check-azure-access.py` | `python readiness/3-check-azure-access.py` |

The script reads `readiness/lab-config.json` (created in Part B) and uses the Azure CLI sign-in from Part B. It asks for nothing and stores nothing. It takes about a minute.

**Options**

| Option | What it does | Example |
| --- | --- | --- |
| *(none)* | Runs every check, read-only | `python readiness/3-check-azure-access.py` |
| `--write-tests` | Also creates and deletes a test search index. Run it before session 4 | `python readiness/3-check-azure-access.py --write-tests` |
| `--only` | Re-tests only the areas you name | `python readiness/3-check-azure-access.py --only devops,search` |
| `--config` | Uses a config file in another place | `python readiness/3-check-azure-access.py --config path/to/lab-config.json` |
| `--help` | Lists all options | `python readiness/3-check-azure-access.py --help` |

### C3. Read the result

Each line starts with `PASS`, `FAIL`, `WARN` or `SKIP`, followed by the area and what was checked.

| Area | What PASS proves |
| --- | --- |
| sign-in | You are signed in as your loginId, on the lab subscription |
| azure | You can read your group's resource group |
| models | You can call your chat and embedding models without keys, and structured output with tools works |
| search | You can use Azure AI Search (and, with `--write-tests`, create an index) |
| docs | Azure AI Document Intelligence can read a document for you |
| storage | You can list your case documents |
| deploy | Your container registry and Container App exist, and the app has an identity |
| devops | Optional, not needed for now: skipped unless Azure DevOps details are set |

**Expected result:** no `FAIL` lines, and the last line says *Azure access ready*.

- `SKIP` means that value is not in `lab-config.json` yet. Run Part B again with `-All` / `--all` when you have it, then run the check again.
- `FAIL` lines say what failed. Fix what you can from the Troubleshooting table below; send the rest to your programme coordinator.

### Every later session

Open a terminal in `session-01-customer-discovery-and-problem-framing/azure-lab`, sign in (Part B), then:

| Windows | macOS / Linux |
| --- | --- |
| `.venv\Scripts\Activate.ps1` | `source .venv/bin/activate` |
| `python readiness\3-check-azure-access.py` | `python readiness/3-check-azure-access.py` |

No need to create the environment or install again. When you are finished, type `deactivate` to leave the environment.

---

## Part D (optional): prove you can create resources (3 min)

Part C skips anything your programme coordinator has not given you yet. To prove now that your lab account can create what the labs need, run, with `(.venv)` active:

| Windows | macOS / Linux |
| --- | --- |
| `python readiness\4-test-provision.py` | `python readiness/4-test-provision.py` |

It creates a temporary resource group, creates and uses test resources in it, checks that the AI and container services are allowed in your subscription, and deletes everything at the end. **Expected result:** the last line says *You can create what the labs need*. A `WARN` on *Grant yourself ...* is normal on lab accounts: tell your programme coordinator. If you stop it with Ctrl+C, run `python readiness/4-test-provision.py --cleanup`.

Your programme coordinator may ask one person per group to run the full version, which really creates a model deployment and a container app (10 to 15 minutes): `python readiness/4-test-provision.py --full`.

---

## Done looks like

- [ ] Part A: *Local tools ready*
- [ ] Part B: signed in as your **loginId** on your **eaSubscriptionGuid**
- [ ] Part C: *Azure access ready*, with no FAIL lines
- [ ] `git --version` works, so your group can commit in its local project folder

If anything fails, send your programme coordinator the **FAIL lines only**. Never send your loginpassword, a token or a screenshot of the vLabs lab details page.

---

## Troubleshooting

### Company network: CERTIFICATE_VERIFY_FAILED

**Symptom.** Sign-in (Part B), or any later `az` command, `pip install` or the Python app, stops with:

```
[SSL: CERTIFICATE_VERIFY_FAILED] certificate verify failed: self-signed certificate in certificate chain
```

Part B may then say *Sign-in failed. Check the lab user name and password*: the password is not the problem.

**Cause.** Your company's network inspects HTTPS traffic and re-signs it with the company's own root certificate. Windows trusts that certificate; the Azure CLI and Python carry their own list of trusted certificates, which does not include it. Starting the lab in vLabs does not change this.

**Fix, once per laptop** (no administrator rights):

```powershell
cd ai-fde-bootcamp-labs/session-01-customer-discovery-and-problem-framing/azure-lab
.\readiness\0-fix-certificates.ps1
```

macOS: `./readiness/0-fix-certificates.sh`. Then **close the terminal and VS Code**, open a new terminal, and run Part B again.

The script builds one certificate bundle from the Azure CLI's own list plus the certificates Windows already trusts (which include your company's), and sets `REQUESTS_CA_BUNDLE` and `SSL_CERT_FILE` for your user, so the Azure CLI, the Azure SDKs and Python's HTTP clients use it. It adds nothing Windows does not already trust, and turns nothing off. `-Undo` removes it.

| If | Then |
| --- | --- |
| It ends with *Check: the Azure sign-in page now opens* | Done: open a new terminal |
| It ends with *Check failed* | Your company's certificate is not in the Windows store. Ask your IT team for "the certificate bundle for developer tools" (Python, Azure CLI), or tell your programme coordinator |
| `pip install` still fails with the same error | `pip config set global.cert "%USERPROFILE%\.ca-bundle-with-corporate.pem"`, then install again |
| It worked yesterday and fails today | The Azure CLI was updated, or the company changed its certificate: run the script again |

Never "fix" it by turning certificate checking off (for example `AZURE_CLI_DISABLE_CONNECTION_VERIFICATION`): that removes the protection the company's network is there to provide.

### Other problems

| Symptom | Cause and fix |
| --- | --- |
| `CERTIFICATE_VERIFY_FAILED` or `SSLError` anywhere | See [Company network](#company-network-certificate_verify_failed) above |
| `az` works in a normal terminal but not in the VS Code terminal | VS Code kept an old PATH. Close **all** VS Code windows (check the system tray) and reopen VS Code. If it still fails, run `Test-Path "C:\Program Files\Microsoft SDKs\Azure\CLI2\wbin\az.cmd"`. If that shows `True`, remove any `...Program Files (x86)\Microsoft SDKs\Azure\CLI2\wbin` entry from your Path environment variable and add `C:\Program Files\Microsoft SDKs\Azure\CLI2\wbin` |
| `Missing ... lab-config.json` | Run Part B first; it creates the file |
| A Windows "Sign in" window shows only your own accounts | Choose **Work or school account** under *Use a different account* |
| The browser signs you in with your own account automatically | Run `2-azure-login.ps1 -DeviceCode` (or `--device`) and open the sign-in page in a private browser window |
| `AADSTS50076` or *The lab tenant requires MFA* | The sign-in did not include MFA. Run Part B again and complete MFA in the sign-in window. Do not use `-UsePassword` |
| `FAIL ... Allowed: ...` with *blocked by Azure Policy* | The lab subscription does not allow that service, SKU or region. Nothing to fix on your laptop. Send the FAIL line and the `policy:` lines under it to your programme coordinator |
| `WARN rbac Grant yourself ...` | Lab accounts cannot assign roles. Expected: data roles on your group's resources are set up for you |
| `Signed in as ..., not the lab account` | Run `az logout`, then repeat Part B |
| `Subscription ... is not visible to this account` | The lab is not running, or you copied the wrong eaSubscriptionGuid. Check vLabs, then repeat Part B |
| Sign-in fails with the right password | The lab may have stopped or been reset. Restart it in vLabs; the loginpassword may have changed |
| `FAIL models ... Structured output + tools` | The model deployment or API version does not support it. Tell your programme coordinator |
| `FAIL search ...` with 403 | Your lab account needs a Search role. Tell your programme coordinator |
| `FAIL devops Project visible` | Your lab account is not yet a member of the Azure DevOps project, or you are signed in with another account. Tell your programme coordinator |
| `python` not found on Windows | Use `py -3` instead of `python` to create the environment, or reinstall Python with *Add python.exe to PATH* ticked. After activation, `python` always works |
| `python` opens the Microsoft Store | Windows has a Store shortcut in place of Python. Turn off the *python.exe* and *python3.exe* App execution aliases in Windows Settings, or use `py -3` |
| `Activate.ps1 cannot be loaded ... running scripts is disabled` | Run `Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned`, then activate again |
| `ModuleNotFoundError: No module named 'azure'` (or `openai`) | The environment is not active, or the packages are not installed. Activate it (you should see `(.venv)`), then `pip install -r readiness/requirements.txt` |
| `No such file or directory: readiness/3-check-azure-access.py` | You are not in the lab folder. `cd` into `ai-fde-bootcamp-labs/session-01-customer-discovery-and-problem-framing/azure-lab` and run again |
| `FAIL sign-in  Azure CLI signed in` | You are not signed in, or your sign-in expired. Run Part B again, then the check |
