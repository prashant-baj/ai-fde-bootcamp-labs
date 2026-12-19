# Session 3 quick start: your model, answering on your laptop

**Time:** about 20 minutes. **Done when:** `check_model.py` prints `PASS` and `try.py` prints JSON.

One group laptop does this; the platform lead types, one other member reads these steps aloud. The commands are for **Windows PowerShell**. On macOS or Linux, see the note at the end.

## Before you start (once per person)

- [ ] Python 3.11 or later, the Azure CLI, Git and VS Code, as checked in the session 1 readiness lab
- [ ] Your lab user name and password
- [ ] **Microsoft Authenticator** on your phone. Creating resources needs a second sign-in step; the first time, you are asked to set it up

## 1. Get the starter (2 min)

Copy everything inside `session-03-.../azure-lab/starter/` from the course repository into **your group's project folder**, then open PowerShell in that folder (in VS Code: **Terminal → New Terminal**).

```powershell
git init                       # only if the folder is not a git folder yet
```

## 2. Python environment and tests (5 min)

```powershell
python -m venv .venv
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
pytest -q
```

Your prompt now starts with `(.venv)`, and the last line says `passed`. The tests use a fake model, so they need no Azure.

**Every new terminal:** run the `Set-ExecutionPolicy` and `Activate.ps1` lines again.

## 3. Sign in to Azure (2 min)

```powershell
az config set core.enable_broker_on_windows=false   # sign in through the browser, not the Windows account broker (once per laptop)
az login
```

A browser opens. Sign in with your lab user, then press Enter in PowerShell to keep the lab subscription.

**What the first line does:** on Windows, `az login` normally signs in through the Windows account broker (Web Account Manager), the same pop-up Office uses. With lab accounts that pop-up can pick the wrong account and fails on the lab's MFA prompt. The setting makes `az login` use the browser instead. It is saved in your Azure CLI settings, so you need it once per laptop, and it changes nothing in Azure. To undo it: `az config set core.enable_broker_on_windows=true`.

## 4. Create your model and `.env` (6 min)

Use your **group letter** (a to e) and **your initials** (lower case):

```powershell
.\scripts\setup-azure.ps1 -Group a -Initials pb
```

It creates your resource group, your Azure OpenAI resource and a deployment called `chat`, then writes `.env` for you. Each step prints `created` or `exists, kept`. It is safe to run again.

**If it stops with `AADSTS50076`** (*you must use multi-factor authentication*): the error prints an `az login --tenant ... --claims-challenge ...` command. Run `az logout`, then that command exactly as printed, approve the sign-in in Microsoft Authenticator, and run the script again.

## 5. Check the path to your model (2 min)

Wait 2 to 3 minutes after a new deployment, then:

```powershell
python scripts\check_model.py
```

It checks your settings, the endpoint's address, your sign-in and one small model call, and ends with `PASS`. If a line says `FAIL`, it also says what to do.

## 6. Run the app and call it (3 min)

You need **two terminals**, both in your group's folder, both with `(.venv)` in the prompt.

**Terminal 1** starts the app. Leave it running:

```powershell
uvicorn app.main:app --reload
```

Wait for `Application startup complete`.

**Terminal 2** calls it:

```powershell
python scripts\try.py --customer CUST-ACME --email "Where is 4471? The carton looked crushed."
```

`200` and a block of JSON with `"category"` and `"needs_human"`: you are ready for the workshop.

## If something fails

| You see | Do this |
| --- | --- |
| `running scripts is disabled on this system` | Run `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass`, then the command again |
| `AADSTS50076` or *multi-factor authentication* | Step 4: `az logout`, then the `az login ... --claims-challenge ...` line from the error |
| `check_model.py`: *Cannot find the address* | The name is new and your laptop remembers it as missing. Wait 5 minutes and try again. To clear it at once, run `ipconfig /flushdns` in a terminal opened with **Run as administrator** (it says *requires elevation* in a normal one). Still failing: use a phone hotspot for a few minutes |
| `check_model.py`: *Deployment not found* | Wait 3 minutes after creating it, then try again |
| `check_model.py`: *Your sign-in may not call this model* | `az logout`, `az login`, try again. Still failing: tell your programme coordinator |
| `try.py`: *actively refused it* | Terminal 1 is not running the app: start `uvicorn` there |
| `try.py`: `502` | Read the `detail` line; run `python scripts\check_model.py` for a plain explanation |
| `ModuleNotFoundError` | The terminal is not in `.venv`: activate it (step 2), then `pip install -r requirements.txt` |
| `az: command not found` | Install the Azure CLI, then open a new terminal |

Still stuck after five minutes: pair with a group that has `PASS`, and tell your programme coordinator.

## Keep it safe

- `.env` stays on your laptop. It is in `.gitignore`: never commit it, paste it into chat or share a screenshot of it.
- Keyless is the default: the app signs in with your `az login`, so `.env` holds no key. Only if your coordinator says so, run the script with `-WithKey` as a fallback; the key then sits in `.env`, under the same rules.

## macOS or Linux

In step 2, activate with `source .venv/bin/activate`. Skip the `Set-ExecutionPolicy` and `az config` lines. In step 4, run `./scripts/setup-azure.sh a pb`. Use `/` instead of `\` in paths.
