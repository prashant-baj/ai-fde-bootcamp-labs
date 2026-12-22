# Lab 1: an Azure DevOps pipeline for the app you already have

**In the session. About 20 minutes; a lead does step 0 during workshop 1, and the first deploy (step 2) runs for 5 to 10 minutes while you carry on.**

**Goal:** your session 3 app in your group's Azure DevOps repository, where every change reaches `main` through a pull request that runs the tests and needs a group lead's approval, and every merge runs a pipeline that deploys the app and checks it live. From now on, every change reaches Azure this way.

**You need:** the session 3 app working locally in your project folder; `azure-up.ps1` run by the driver at the start of this session (see the [run sheet](starter/README.md#start-of-every-session-azure-up-each-person-5-to-8-min)); your lab sign-in (the `p51_...` login from your vLabs access page); and Git. The facilitator has already set up your group's organization, project, repository, pipeline and agents ([what they did](facilitator-azure-devops-setup.md)).

**Just the commands:** [starter/README.md](starter/README.md), Part 1.

## Who does what

| Who | Does |
| --- | --- |
| **Driver** | Ran `azure-up` this session, so the model and search are in their lab subscription. Clones the repository, brings the app in, opens the pull request. |
| **Group leads** (two per group) | Put the driver's Azure values into the pipeline's variable group; approve pull requests. A lead cannot approve their own pull request: the other lead does. |
| **Everyone** | Writes the smoke requests and the context with the driver; from tonight, changes code only through branches and pull requests. |

## What a pipeline is, here

A pipeline is the fixed list of steps every change goes through on its way to the live app. Nobody skips a step, and a failed step stops the rest. Azure DevOps runs it from the file `azure-pipelines.yml` in your repository.

| Stage | What it does | Runs on | Stops when |
| --- | --- | --- | --- |
| `Test` | `pytest` | every pull request into `main`, and every merge to `main` | any test fails: the pull request **cannot be completed**, nothing is deployed |
| `Deploy` | Signs in to Azure as the pipeline's own identity, finds the model and search that `azure-up` created, builds the image in Azure, runs it in Container Apps, stores keys as secrets | `main` only | Azure refuses the build or the deploy |
| `Smoke` | Calls `/health`, then every request in `smoke.json` | `main` only | the app does not answer, or a request gets the wrong result |

```
your laptop        Azure DevOps (your group's project)                  Azure (driver's lab, rg-fde-group-<g>)
git push branch -> pull request into main
                   Test     pytest ---- fail? cannot complete
                   a lead approves, Complete (merge)
                   main:  Test -> Deploy  sign in as the service principal
                                          build the image in Azure -------> registry -> app-fde-group-<g>
                                  Smoke   /health + smoke.json ----------> your live URL
```

**Who is who.** You push as yourself, with your lab sign-in. The jobs run on **agents**: short-lived machines the facilitator runs in Azure, a fresh one for every job, so nothing one run leaves behind reaches the next. The pipeline signs in to Azure as a **service principal**: an identity for software. Its values come from the variable group `azure-lab`, which your leads fill in with the driver's values; the secret is locked and can be replaced but never read back. That is why the pipeline can deploy while nobody's personal sign-in is involved.

## Step 0: the leads fill in the variable group (a lead, 3 min, once per driver)

The driver opens their **vLabs access page**; a lead types the four values into Azure DevOps: your project → **Pipelines → Library → `azure-lab`**:

| Variable | Value |
| --- | --- |
| `GROUP` | already set: your group letter |
| `AZURE_CLIENT_ID` | the driver's **clientId** |
| `AZURE_TENANT_ID` | the driver's **tenantId** |
| `AZURE_SUBSCRIPTION_ID` | the driver's **subscriptionId** |
| `AZURE_CLIENT_SECRET` | the driver's **secretKey**, then click the **lock**: it becomes a secret |

**Save.** The values must be the same person's who ran `azure-up`: the pipeline deploys into that person's subscription and looks for that person's model and search. When the driver changes in a later session, a lead replaces all four.

## Step 1: clone the starter app and run it (the driver, 4 min)

Your project → **Repos → Files → Clone** → copy the HTTPS address. Next to your project folder (not inside it):

```powershell
git clone <the HTTPS address> group-repo
cd group-repo
Copy-Item "<your project folder>\.env" .          # the driver's azure-up wrote it; Git never sees it
python -m venv .venv; .\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
pytest -q
uvicorn app.main:app --reload                       # second terminal: python scripts\try.py
```

A sign-in window opens at `git clone`: choose **Use another account** if it offers your company account, and sign in with your lab login. The repository holds the **starter app**: the Meridian triage endpoint, already wired to the pipeline (`azure-pipelines.yml`, `scripts/ci-deploy.sh`, `scripts/smoke.py`, `smoke.json`, `.gitattributes`, `.gitignore`, `.dockerignore`, `context/`). Its `README.md` shows what it does and its architecture. Green tests and an answer from `try.py`: the starter app runs against your model. **From now on, `group-repo` is your project folder.**

## Step 2: try the pipeline on the starter app (a lead, 2 min, then it runs)

Before you change anything, prove the path to Azure works: your project → **Pipelines → Pipelines →** your group's pipeline → **Run pipeline** → branch `main` → **Run**.

- The first run may stop with *This pipeline needs permission to access a resource*: click **View**, then **Permit** (once).
- `Test` → `Deploy` → `Smoke` run on an agent. The first `Deploy` creates a registry and an environment, so it takes 5 to 10 minutes: **carry on with step 3** and come back.
- Green: the last line of the `Deploy` log is `Deployed: https://...`. Open `<url>/health`: the starter app, live, in the driver's subscription.

Red at `Deploy`: step 0 is missing or not the driver's values, or the driver has not run `azure-up` (see *If something fails*). Fix it now, while the app is still the starter app.

## Step 3: make it yours (the driver, 3 min)

Copy your session 3 app (with your own tool, data and code rule from workshop 1) over the starter app, keeping the pipeline files and leaving secrets and caches behind:

```powershell
robocopy "<your project folder>" . /E /XD .git .venv logs __pycache__ .pytest_cache `
  /XF .gitignore .dockerignore .gitattributes azure-pipelines.yml deployed-url.txt .env
git status
pytest -q                                          # green before anything goes further
```

`git status` shows your files replacing the starter app's. Delete starter files your app does not use (for example its mock data).

## Step 4: bring your project context in (3 min)

Your discovery work from sessions 1 and 2 becomes part of the project, so the problem travels with the code:

| Goes into | What |
| --- | --- |
| `context/discovery/` | `questions.md`, `evidence-log.md`, `problem-statement.md` (session 1); `issue-tree.md`, `task-scorecard.md`, `brief.md` and, if you wrote one, `opportunity-note.md` (session 2) |
| `context/judgement-log.md` | Your judgement log, every line so far |

```powershell
Copy-Item "<where they are>\discovery\*" .\context\discovery\
Copy-Item "<where they are>\judgement-log.md" .\context\
```

From now on, every judgement-log line in these labs goes into `context/judgement-log.md`. `context/` is never built into the app's image and never sent to the model. [`context/README.md`](starter/context/README.md) lists what belongs there.

## Step 5: write three smoke requests for your case (5 min)

Replace the starter app's requests in `smoke.json` with three of your own:

| Request | Expect |
| --- | --- |
| An ordinary request for your case | `200`, and a field you always return, e.g. `"category"` |
| A request your **code rule** must send to a person | `200` and `"needs_human":true` |
| A broken request (an empty required field) | `422` |

Write `contains` without spaces, as the app returns it. Try them on your local app first, so a failure later is about Azure, not your requests.

## Step 6: branch, push, pull request (the driver, then a lead; 4 min)

Nobody pushes to `main`: changes arrive through pull requests.

```powershell
git switch -c lab1-our-app
git add .
git status            # check: no .env, .venv, logs or deployed-url.txt
git commit -m "Session 4, lab 1: our app, project context and smoke requests"
git push -u origin lab1-our-app
```

In Azure DevOps: **Repos → Pull requests → New pull request**, from `lab1-our-app` into `main`, **Create**. Then:

1. The **Tests** check starts on the pull request: the `Test` stage alone. Nothing is deployed from a pull request.
2. A **lead** (not the driver, if the driver is a lead) reviews the changes and clicks **Approve**.
3. When Tests is green and the approval is in, click **Complete** (merge). Tick **Delete lab1-our-app after merging**.

The merge to `main` starts the full pipeline again: `Test`, `Deploy`, `Smoke`, now with your app.

**Everyone else:** once the pull request is merged, clone the repository the same way (step 1) and work in branches from now on.

## Step 7: watch it run, and test the live app (while it runs)

**Pipelines → Pipelines →** your pipeline → the latest run. Click a stage to read its log. This `Deploy` reuses the registry and environment from step 2, so it is quicker than the first.

When all three stages are green:
- The `Deploy` log ends with `Deployed: https://...`: your live URL. Open `<url>/health` in a browser.
- `python scripts\try.py --url <url> --customer <id> --email "<your ordinary message>"`: same category and `needs_human` as your local run.
- Send your URL to another group and call theirs.

## Step 8: watch it refuse (3 min)

```powershell
git switch main; git pull
git switch -c break-a-test
```

Change an expected value in one test, then `git commit -am "Break a test on purpose"` and `git push -u origin break-a-test`, and open a pull request into `main`.

The **Tests** check goes red, and **Complete** stays unavailable however many approvals the pull request gets. Nothing reaches `main`; the app from step 6 keeps running. **Abandon** the pull request.

That refusal is the point. A pipeline that cannot fail is a deploy script with extra steps.

## Step 9: one line in your judgement log (1 min)

In `context/judgement-log.md` (it goes in with your next pull request):

**Evidence:** "Pipeline passed: N tests, 3 smoke requests; first deploy took M minutes; a failing test kept a pull request out of main." Later sessions add stages: an evaluation stage that runs your golden set (session 15), and infrastructure as code (session 14).

## Done looks like

- [ ] `azure-lab` holds the driver's four values, the secret locked
- [ ] The starter app deployed by a run of the pipeline on `main`
- [ ] Your app, `context/` and three smoke requests for your case on `main`, merged through an approved pull request
- [ ] A green run of `Test`, `Deploy` and `Smoke`, and the URL from the `Deploy` log
- [ ] The live app answered `try.py`
- [ ] A pull request with a broken test that could not be completed
- [ ] The Evidence line written

## Without the pipeline: the same checks from your laptop

The pipeline's agents run only while the facilitator's lab is active. Your own work never waits for them: everything the pipeline checks, you can run from your laptop with your own lab sign-in.

**Test and smoke locally (no deploy).** The same two checks the pipeline makes, against the app on your laptop:

```powershell
pytest -q                                           # the Test stage
uvicorn app.main:app --reload                       # terminal 1: the app, using the model azure-up created
python scripts\smoke.py http://127.0.0.1:8000       # terminal 2: the Smoke stage, every request in smoke.json
```

**Deploy from your laptop.** All three stages, run as you instead of as the pipeline, into your own lab subscription:

```powershell
.\scripts\pipeline.ps1 -Group a                     # test, deploy to app-fde-group-a, smoke test the live URL
.\scripts\pipeline.ps1 -Group a -SkipDeploy         # test, then smoke test the app already deployed
```

| | Pipeline (Azure DevOps) | Your laptop |
| --- | --- | --- |
| Needs | The facilitator's agents, `azure-lab` filled in | Your own lab active, `azure-up` run, `az login` |
| Signs in to Azure as | The service principal in `azure-lab` | You |
| Gate before `main` | Pull request, tests, a lead's approval | None: you are trusted to run `pytest` first |

Whatever you test or deploy from your laptop still reaches `main` through a branch and a pull request, so the group's history and the review stay in one place.

## If something fails

| Symptom | Fix |
| --- | --- |
| `git push` refused: *TF402455: Pushes to this branch are not permitted* | You pushed to `main`. Push a branch (`git switch -c <name>`, `git push -u origin <name>`) and open a pull request. |
| Git keeps asking you to sign in, or uses your company account | In the sign-in window choose **Use another account** and sign in with your lab login. |
| A run says *This pipeline needs permission to access a resource* | A lead opens the run, clicks **View**, then **Permit**. |
| A run waits for an agent for more than 2 minutes | The agents run only while the facilitator's lab is active: tell the facilitator, and meanwhile use the checks from your laptop (above). |
| **Complete** is greyed out | Tests not green yet, or no approval from a lead other than the author. |
| `Deploy`: *set the AZURE_* values in the azure-lab variable group* | Step 0 is not done, or not saved. |
| `Deploy`: *No rg-fde-group-x in Azure* or *No model resource* | The driver has not run `azure-up` this session, or `azure-lab` holds someone else's values. Fix, then **Rerun failed jobs**. |
| `Deploy`: *More than one aoai resource* | Several people ran `azure-up`: a lead adds `DRIVER_INITIALS` (the driver's initials) to `azure-lab`, then **Rerun failed jobs**. |
| `Deploy`: `$'\r': command not found` | Windows line endings: make sure `.gitattributes` is committed, then `git add --renormalize .`, commit, push, pull request. |
| `Smoke`: `502` | The app cannot reach the model. Read *the app said* under the failed line. |
| `Smoke`: `200` but fails `contains` | Your `contains` has spaces, or a field name from the starter app. |

Agents not running? Use [the same checks from your laptop](#without-the-pipeline-the-same-checks-from-your-laptop).
