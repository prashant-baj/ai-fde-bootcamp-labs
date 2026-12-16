# Pipeline template (Azure DevOps)

[`azure-pipelines.yml`](azure-pipelines.yml) runs your unit tests on every pull request, and on every push to `main` it builds your container image in Azure Container Registry and deploys it to your Container App. It finishes by calling `/health` on the live app.

## Use it

1. Copy `azure-pipelines.yml` to the root of your group's repository (next to the `Dockerfile`).
2. Replace the values in `variables:` with the ones your programme coordinator gives you.
3. In Azure DevOps, create a pipeline from the existing YAML file and run it.

## What it needs (set up by the programme coordinator, not by you)

- An Azure Resource Manager **service connection** using workload identity federation, scoped to your group's resource group, with permission to push to the registry and update the Container App.
- A **Container App** that pulls from the registry with its managed identity, and has the app settings `AZURE_OPENAI_ENDPOINT`, `AZURE_OPENAI_CHAT_DEPLOYMENT` (and `AZURE_CLIENT_ID` if it uses a user-assigned identity).
- A build agent: Microsoft-hosted (`ubuntu-latest`) or a self-hosted pool. Six groups deploying at once need enough parallel jobs.

## Where it goes later in the programme

| Session | Change |
| --- | --- |
| 14 | The deploy step moves to Terraform, so the environment can be rebuilt from the repository |
| 15 | An Evaluate stage runs the golden set and fails the build if quality drops; prompt and model versions are recorded per release |
