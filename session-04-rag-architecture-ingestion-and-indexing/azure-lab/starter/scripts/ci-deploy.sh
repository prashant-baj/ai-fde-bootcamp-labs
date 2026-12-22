#!/usr/bin/env bash
# Deploy stage of azure-pipelines.yml (and of the GitLab version in pipelines/). Runs on the pipeline agent.
# Same steps as stage 2 of pipeline.ps1, but the model and search names come from Azure,
# not from .env: azure-up gives them fresh names every session, and .env is never in Git.
set -euo pipefail
: "${AZURE_CLIENT_ID:?set the AZURE_* values in the azure-lab variable group (Pipelines > Library)}" "${AZURE_CLIENT_SECRET:?}" "${AZURE_TENANT_ID:?}" "${AZURE_SUBSCRIPTION_ID:?}"
G="${GROUP:?}"; RG="rg-fde-group-$G"; APP="app-fde-group-$G"; LOC="${LOCATION:-eastus2}"
INI="${DRIVER_INITIALS:-}"
COMMIT="${CI_COMMIT_SHORT_SHA:-${BUILD_SOURCEVERSION:-}}"; COMMIT="${COMMIT:0:8}"
[ -n "$COMMIT" ] || COMMIT="$(git rev-parse --short HEAD 2>/dev/null || echo unknown)"
if [ -n "$INI" ]; then PATTERN_INI="$INI"; else PATTERN_INI='[a-z]{2,4}'; fi

echo "==== Sign in as the pipeline's service principal"
az login --service-principal -u "$AZURE_CLIENT_ID" -p="$AZURE_CLIENT_SECRET" --tenant "$AZURE_TENANT_ID" -o none
az account set -s "$AZURE_SUBSCRIPTION_ID"
az extension add --name containerapp --upgrade --only-show-errors -o none
az provider register --namespace Microsoft.App --wait -o none
az provider register --namespace Microsoft.OperationalInsights --wait -o none

[ "$(az group exists -n "$RG")" = true ] || { echo "No $RG in Azure: run azure-up for group $G first (the lab is cleared between sessions)."; exit 1; }

pick() {  # pick <kind> <names...>: the one resource of this kind for this group (and driver)
  local kind="$1"; shift
  local hits; hits="$(printf '%s\n' "$@" | grep -E "^$kind-fde-group-$G-$PATTERN_INI(-[a-z0-9]{4})?$" || true)"
  local n; n="$(printf '%s' "$hits" | grep -c . || true)"
  if [ "$n" -gt 1 ]; then
    { echo "More than one $kind resource in $RG:"; echo "$hits"
      echo "Set DRIVER_INITIALS in the azure-lab variable group to choose whose to deploy with."; } >&2
    return 1
  fi
  printf '%s' "$hits"
}

echo "==== Find the resources azure-up created"
AOAI="$(pick aoai $(az cognitiveservices account list -g "$RG" --query "[?kind=='OpenAI'].name" -o tsv))"
[ -n "$AOAI" ] || { echo "No model resource in $RG: run azure-up first."; exit 1; }
SRCH="$(pick srch $(az search service list -g "$RG" --query "[?provisioningState=='succeeded'].name" -o tsv 2>/dev/null))"
DI="$(pick docint $(az cognitiveservices account list -g "$RG" --query "[?kind=='FormRecognizer'].name" -o tsv))"
AOAI_EP="$(az cognitiveservices account show -g "$RG" -n "$AOAI" --query properties.endpoint -o tsv)"
echo "model  $AOAI"; echo "search ${SRCH:-none}"; echo "docint ${DI:-none}"

VARS=("AZURE_OPENAI_ENDPOINT=$AOAI_EP" "AZURE_OPENAI_CHAT_DEPLOYMENT=chat"
      "AZURE_OPENAI_API_VERSION=${AZURE_OPENAI_API_VERSION:-2025-04-01-preview}" "PROMPT_VERSION=${PROMPT_VERSION:-v1}"
      "AZURE_OPENAI_EMBEDDING_DEPLOYMENT=embed" "EMBEDDING_DIMENSIONS=${EMBEDDING_DIMENSIONS:-512}")
[ -n "$SRCH" ] && VARS+=("AZURE_SEARCH_ENDPOINT=https://$SRCH.search.windows.net" "AZURE_SEARCH_INDEX=group-$G-index")
[ -n "$DI" ] && VARS+=("DOCUMENT_INTELLIGENCE_ENDPOINT=$(az cognitiveservices account show -g "$RG" -n "$DI" --query properties.endpoint -o tsv)")

echo "==== Registry: the app pulls with the registry's own login (no role assignment needed)"
ACR="$(az acr list -g "$RG" --query "[0].name" -o tsv)"
if [ -z "$ACR" ]; then
  ACR="acrfde$G$(head -c 64 /dev/urandom | tr -dc 'a-z0-9' | head -c 6)"
  az acr create -g "$RG" -n "$ACR" -l "$LOC" --sku Basic --admin-enabled true -o none; echo "registry $ACR created"
else az acr update -n "$ACR" --admin-enabled true -o none; fi
ACR_USER="$(az acr credential show -n "$ACR" --query username -o tsv)"
ACR_PASS="$(az acr credential show -n "$ACR" --query 'passwords[0].value' -o tsv)"
[ -n "$(az containerapp list -g "$RG" --query "[?name=='$APP'].name" -o tsv)" ] && \
  az containerapp registry set -n "$APP" -g "$RG" --server "$ACR.azurecr.io" --username "$ACR_USER" --password "$ACR_PASS" -o none

echo "==== Build in Azure and deploy (commit $COMMIT)"
az containerapp up --name "$APP" --resource-group "$RG" --location "$LOC" --source . \
  --registry-server "$ACR.azurecr.io" --registry-username "$ACR_USER" --registry-password "$ACR_PASS" \
  --ingress external --target-port 8000 --env-vars "${VARS[@]}" "GIT_COMMIT=$COMMIT"
unset ACR_PASS

echo "==== Keys as Container App secrets"
SECRETS=("aoai-key=$(az cognitiveservices account keys list -g "$RG" -n "$AOAI" --query key1 -o tsv)")
REFS=("AZURE_OPENAI_API_KEY=secretref:aoai-key")
if [ -n "$SRCH" ]; then
  SECRETS+=("search-key=$(az search admin-key show -g "$RG" --service-name "$SRCH" --query primaryKey -o tsv)")
  REFS+=("AZURE_SEARCH_KEY=secretref:search-key")
fi
az containerapp secret set -n "$APP" -g "$RG" --secrets "${SECRETS[@]}" -o none
az containerapp update -n "$APP" -g "$RG" --set-env-vars "${REFS[@]}" -o none
unset SECRETS

echo "==== Wait for the new revision to serve traffic"
for _ in $(seq 1 24); do
  set -- $(az containerapp show -n "$APP" -g "$RG" --query "[properties.latestRevisionName, properties.latestReadyRevisionName]" -o tsv)
  [ -n "${1:-}" ] && [ "${1:-}" = "${2:-}" ] && { echo "serving revision $1"; break; }; sleep 5
done
URL="https://$(az containerapp show -n "$APP" -g "$RG" --query properties.configuration.ingress.fqdn -o tsv)"
echo "APP_URL=$URL" > deploy.env
echo "Deployed: $URL"
