#!/usr/bin/env bash
# Session 3, step 0a: create the resource group, Azure OpenAI resource and chat deployment,
# then print the lines for .env. Safe to run again.
#   ./scripts/setup-azure.sh a pb            # group letter, initials
#   WITH_KEY=1 ./scripts/setup-azure.sh a pb # also print the API key (fallback only)
set -euo pipefail
G="${1:?group letter a-e}"; I="${2:?initials}"; LOC="${LOCATION:-eastus2}"
RG="rg-fde-group-$G"; AOAI="aoai-fde-group-$G-$I"; DEP=chat
az account show --query "{user:user.name, subscription:name}" -o table
[ "$(az group exists -n "$RG")" = true ] || az group create -n "$RG" -l "$LOC" --tags programme=fde group="$G" -o none
[ -n "$(az cognitiveservices account list -g "$RG" --query "[?name=='$AOAI'].name" -o tsv)" ] || \
  az cognitiveservices account create -g "$RG" -n "$AOAI" -l "$LOC" --kind OpenAI --sku S0 --custom-domain "$AOAI" --yes -o none
if [ -z "$(az cognitiveservices account deployment list -g "$RG" -n "$AOAI" --query "[?name=='$DEP'].name" -o tsv)" ]; then
  az cognitiveservices account deployment create -g "$RG" -n "$AOAI" --deployment-name "$DEP" --model-name gpt-5.4-mini \
    --model-version 2026-03-17 --model-format OpenAI --sku-name GlobalStandard --sku-capacity 10 -o none || \
  az cognitiveservices account deployment create -g "$RG" -n "$AOAI" --deployment-name "$DEP" --model-name gpt-5.4-mini \
    --model-version 2026-03-17 --model-format OpenAI --sku-name GlobalStandard --sku-capacity 1 -o none
fi
ENV="$(cd "$(dirname "$0")/.." && pwd)/.env"
[ -f "$ENV" ] && cp "$ENV" "$ENV.bak" && echo "old .env kept as .env.bak"
{
  echo "AZURE_OPENAI_ENDPOINT=$(az cognitiveservices account show -g "$RG" -n "$AOAI" --query properties.endpoint -o tsv)"
  echo "AZURE_OPENAI_CHAT_DEPLOYMENT=$DEP"; echo "AZURE_OPENAI_API_VERSION=2025-04-01-preview"; echo "PROMPT_VERSION=v1"
  if [ "${WITH_KEY:-0}" = 1 ]; then echo "AZURE_OPENAI_API_KEY=$(az cognitiveservices account keys list -g "$RG" -n "$AOAI" --query key1 -o tsv)"; fi
} > "$ENV"
echo "wrote $ENV"
echo "Next: python scripts/check_model.py   (wait 2 to 3 minutes if the deployment was just created)"
