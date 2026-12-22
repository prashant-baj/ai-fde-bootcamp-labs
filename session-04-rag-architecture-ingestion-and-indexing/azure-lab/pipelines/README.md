# The pipeline on other platforms

The labs use **Azure DevOps**: [`starter/azure-pipelines.yml`](../starter/azure-pipelines.yml). The stages are not tied to Azure DevOps: they are three commands (`pytest`, `scripts/ci-deploy.sh`, `scripts/smoke.py`), and any CI tool can run them.

[`gitlab-ci.yml`](gitlab-ci.yml) is the same pipeline for GitLab CI/CD. Save it as `.gitlab-ci.yml` at the root of a GitLab project; set the four `AZURE_*` values as CI/CD variables (the secret masked) and `GROUP` as a variable.

| | Azure DevOps (labs) | GitLab |
| --- | --- | --- |
| Pipeline file | `azure-pipelines.yml` | `.gitlab-ci.yml` |
| Tests | Stage `Test`, on every pull request and on `main` | Job `test`, on every push and merge request |
| Deploy | Stage `Deploy`: `bash scripts/ci-deploy.sh`, `main` only | Job `deploy`: the same script |
| Live check | Stage `Smoke`: `python3 scripts/smoke.py <url>` | Job `smoke`: the same script |
| Azure credentials | Variable group `azure-lab`, secret locked | CI/CD variables, secret masked |
| Who runs it | An agent in the agent pool | A runner |
| Review before `main` | Branch policies: pull request, tests, a lead's approval | Protected branch and merge request approvals |

The lesson carries over: choose the stages carefully; the tool that runs them is replaceable.

## Where the pipeline goes later in the programme

| Session | Change |
| --- | --- |
| 14 | The deploy step moves to infrastructure as code, so the environment can be rebuilt from the project |
| 15 | An Evaluate stage runs the golden set and fails the build if quality drops; prompt and model versions are recorded per release |
