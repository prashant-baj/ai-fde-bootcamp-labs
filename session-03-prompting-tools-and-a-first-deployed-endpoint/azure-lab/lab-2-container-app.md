# Lab 2: your slice, running in Azure Container Apps

**Homework, before session 4.** Do this after the session, once [lab 1](lab-1-local.md) works on your case. One person per group runs it on the group laptop; the rest of the group calls the URL.

**Goal:** the same app from [lab 1](lab-1-local.md), running in Azure with a URL that anyone you give it to can call. From here on you test **only the deployed app**: every change is deployed, then called at its URL. No local runs.

**Time:** about 30 minutes, most of it waiting for the first build.

**You need:** lab 1 done on your case, with `check_model.py` at `PASS` and your work committed. Bring your app's URL to session 4.

![Lab 2 architecture: from your laptop you deploy with one script and call the app at its URL; in Azure, the container registry builds the image, the Container App runs the triage app with the model key as a secret, and calls the chat model deployment](../architecture/session-03-lab-2.png)

Your laptop now does two things only: it **deploys** (one script, which uses your `az login`) and it **calls** the app at its URL with `try.py --url`. The triage app, its tool data and its logs run in the Container App. The app has no `az login` of its own, and lab accounts cannot give it a role, so it calls the model with the resource's key, stored as a Container App secret.

## Why deploy?

On your laptop, only you can call the app, and only while your terminal is open and you are signed in. Deployed, it has a URL that the room, your client and later another system can call, and it runs without you. That raises the questions a real system has to answer: how the app gets its own access to the model, where its logs go, and what happens when two people call it at once.

## Part A: deploy (15 min, mostly waiting)

The platform lead runs this on the group laptop, in the group's project folder, with `(.venv)` active and `az login` done:

```powershell
.\scripts\deploy-azure.ps1 -Group a -Initials pb
```

Use the same group letter and initials as in lab 1. The script:

1. reads your settings from `.env`;
2. adds the Container Apps extension to the Azure CLI and registers it in your subscription (first time only);
3. uploads your folder to Azure, **builds the image there** from the `Dockerfile` (no Docker on your laptop) and runs it as the Container App `app-fde-group-a`;
4. gives the app the model key as a **secret**;
5. checks `/health` and prints your app's URL, also saved in `deployed-url.txt`.

The first run takes 5 to 10 minutes. Later runs, after a change, take 2 to 3.

**What goes into the image:** `app/`, `prompts/` and `data/`, as the `Dockerfile` lists. `.env`, `.venv`, `tests/` and `scripts/`, including `try.py`, stay on your laptop: `.dockerignore` keeps them out.

## Part B: call it (10 min)

Run your five examples from lab 1 again, this time against the URL the script printed:

```powershell
python scripts\try.py --url https://<your-app-url> --customer CUST-ACME --email "Where is 4471? The carton looked crushed."
```

Record the results in `examples/run-2-deployed.md`. Compare them with lab 1's: same verdicts? Then send your URL to another group and ask them to call it with an input they choose.

## Part C: read its logs (5 min)

The usage lines are now written inside the Container App. Read them with:

```powershell
az containerapp logs show -n app-fde-group-a -g rg-fde-group-a --tail 20
```

Find one usage line per model call, with token counts.

## From now on: change, deploy, call

1. Change the prompt, the schema or the tool, and commit.
2. Run `.\scripts\deploy-azure.ps1 -Group a -Initials pb` again.
3. Call the URL with `try.py --url`, and read the logs.

`pytest` still runs on your laptop: tests check the code, not the running app.

## Done looks like

- [ ] `deploy-azure.ps1` printed your URL, and `/health` answered
- [ ] Five examples called at the URL and recorded, with verdicts
- [ ] Usage lines read from the Container App's logs
- [ ] Another group called your URL
- [ ] Your URL and `examples/run-2-deployed.md` ready for session 4
- [ ] The key only in the Container App secret: not in code, a commit, `.env` or a screenshot

## If you get stuck

| Symptom | Likely cause |
| --- | --- |
| `AADSTS50076`, *multi-factor authentication* | Creating the app needs a sign-in with MFA: see step 4 of the [quick start](QUICKSTART.md) |
| The script fails while building | The cloud build may be blocked in your lab subscription. Tell your programme coordinator |
| `/health` does not answer | The first start can take a minute or two: open the URL in a browser after a short wait |
| `502` with `401` in the detail | The key secret is missing or wrong: run the script again |
| `502` with `404` in the detail | The deployment name in `.env` is wrong: fix `.env`, run the script again |
| No usage lines in the logs | Call the URL once more, wait a minute, read the logs again |
| Your change does not show | You did not run the deploy script after the change |

Lab resources may be removed between sessions. If your app or resource group is gone, run lab 1's `setup-azure.ps1` and then `deploy-azure.ps1` again.
