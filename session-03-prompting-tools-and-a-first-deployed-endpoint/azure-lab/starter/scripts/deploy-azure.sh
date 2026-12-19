#!/usr/bin/env bash
# Session 3, lab 2: build in Azure, run in Azure Container Apps, key as a secret, check /health.
#   ./scripts/deploy-azure.sh a pb
set -euo pipefail
G="${1:?group letter a-e}"; I="${2:?initials}"; LOC="${LOCATION:-eastus2}"
RG="rg-fde-group-$G"; AOAI="aoai-fde-group-$G-$I"; APP="app-fde-group-$G"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[ -f "$ROOT/.env" ] || { echo "No .env: do lab 1 first"; exit 1; }
get() { grep -E "^$1=" "$ROOT/.env" | head -1 | cut -d= -f2-; }
EP="$(get AZURE_OPENAI_ENDPOINT)"; DEP="$(get AZURE_OPENAI_CHAT_DEPLOYMENT)"
VER="$(get AZURE_OPENAI_API_VERSION)"; VER="${VER:-2025-04-01-preview}"; PV="$(get PROMPT_VERSION)"; PV="${PV:-v1}"
az account show --query "{user:user.name, subscription:name}" -o table
az extension add --name containerapp --upgrade --only-show-errors -o none
az provider register --namespace Microsoft.App --wait -o none
az provider register --namespace Microsoft.OperationalInsights --wait -o none
az containerapp up --name "$APP" --resource-group "$RG" --location "$LOC" --source "$ROOT" --ingress external --target-port 8000 \
  --env-vars "AZURE_OPENAI_ENDPOINT=$EP" "AZURE_OPENAI_CHAT_DEPLOYMENT=$DEP" "AZURE_OPENAI_API_VERSION=$VER" "PROMPT_VERSION=$PV"
az containerapp secret set -n "$APP" -g "$RG" --secrets "aoai-key=$(az cognitiveservices account keys list -g "$RG" -n "$AOAI" --query key1 -o tsv)" -o none
az containerapp update -n "$APP" -g "$RG" --set-env-vars "AZURE_OPENAI_API_KEY=secretref:aoai-key" -o none
URL="https://$(az containerapp show -n "$APP" -g "$RG" --query properties.configuration.ingress.fqdn -o tsv)"
for i in $(seq 1 12); do curl -fsS "$URL/health" && break || sleep 10; done
echo "$URL" > "$ROOT/deployed-url.txt"
echo; echo "Your app: $URL"; echo "Call it:  python scripts/try.py --url $URL --customer CUST-ACME --email \"Where is 4471?\""
