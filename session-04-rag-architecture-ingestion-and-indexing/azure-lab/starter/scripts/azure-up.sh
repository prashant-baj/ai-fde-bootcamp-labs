#!/usr/bin/env bash
# Start of every session (macOS / Linux): the same as azure-up.ps1.
#   ./scripts/azure-up.sh a pb              # group a, initials pb
#   INGEST=1 ./scripts/azure-up.sh a pb     # also rebuild the index from data/docs
#   SKIP_DOCINTEL=1 / SEARCH_SKU=basic      # options, as in the PowerShell version
# Creates what is missing, keeps what is there. New resources get a fresh 4-character suffix,
# so no laptop or router can have cached the name as "does not exist". Sign in first: az login
set -euo pipefail
G="${1:?group a-e}"; I="${2:?initials}"; LOC="${LOCATION:-eastus2}"; SKU="${SEARCH_SKU:-free}"
RG="rg-fde-group-$G"; P="fde-group-$G-$I"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; ENVF="$ROOT/.env"; START=$(date +%s)
RUN="$(set +o pipefail; LC_ALL=C tr -dc 'a-z0-9' </dev/urandom 2>/dev/null | head -c 4)"
PY="$ROOT/.venv/bin/python"; [ -x "$PY" ] || PY=python3

find_existing() {  # $1 kind, rest: list command
  local kind="$1"; shift
  "$@" -g "$RG" --query "[].name" -o tsv 2>/dev/null | grep -E "^$kind-$P(-|$)" | head -1 || true
}
public_dns() {  # public DNS over HTTPS, never the local resolver. 0 found, 1 not yet, 2 cannot reach either service
  local reached=0 out
  for u in "https://dns.google/resolve?name=$1&type=A" "https://cloudflare-dns.com/dns-query?name=$1&type=A"; do
    if out="$(curl -fsS -m 10 -H 'accept: application/dns-json' "$u" 2>/dev/null)"; then
      reached=1; echo "$out" | grep -q '"Status":0.*"Answer"' && return 0
    fi
  done; [ "$reached" = 1 ] && return 1 || return 2
}
DNS_WAITED=0
wait_dns() {
  [ "$DNS_WAITED" = 1 ] && return 0
  printf 'waiting for %s in public DNS ' "$1"
  for _ in $(seq 1 48); do
    rc=0; public_dns "$1" || rc=$?
    [ "$rc" = 0 ] && { echo ' ok'; return 0; }
    [ "$rc" = 2 ] && { echo; echo "public DNS cannot be reached from this network: waiting 90 seconds for Azure instead"; sleep 90; DNS_WAITED=1; return 0; }
    printf '.'; sleep 5
  done
  echo; echo "$1 not in public DNS after 4 minutes: run this script again"; exit 1
}

echo "==== Signed in as"; az account show --query "{user:user.name, subscription:name}" -o tsv || { echo "Run: az login"; exit 1; }

echo "==== 1/5 Resource group $RG"
[ "$(az group exists -n "$RG")" = true ] && echo "there, kept" || { az group create -n "$RG" -l "$LOC" --tags programme=fde group="$G" -o none; echo created; }

echo "==== 2/5 Model resource and deployments"
AOAI="$(find_existing aoai az cognitiveservices account list)"
if [ -z "$AOAI" ]; then AOAI="aoai-$P-$RUN"
  az cognitiveservices account create -g "$RG" -n "$AOAI" -l "$LOC" --kind OpenAI --sku S0 --custom-domain "$AOAI" --yes -o none; echo "$AOAI created"
else echo "$AOAI there, kept"; fi
DEPS="$(az cognitiveservices account deployment list -g "$RG" -n "$AOAI" --query "[].name" -o tsv)"
deploy() {  # name model version skus...
  local n="$1" m="$2" v="$3"; shift 3
  echo "$DEPS" | grep -qx "$n" && { echo "deployment $n there, kept"; return 0; }
  for s in "$@"; do for c in 10 1; do
    az cognitiveservices account deployment create -g "$RG" -n "$AOAI" --deployment-name "$n" --model-name "$m" \
      --model-version "$v" --model-format OpenAI --sku-name "$s" --sku-capacity "$c" -o none 2>/dev/null \
      && { echo "deployment $n created ($m, $s, capacity $c)"; return 0; }
  done; done
  echo "Could not create deployment $n: tell your programme coordinator"; exit 1
}
deploy chat gpt-5.4-mini 2026-03-17 GlobalStandard
deploy embed text-embedding-3-small 1 GlobalStandard Standard
AOAI_EP="$(az cognitiveservices account show -g "$RG" -n "$AOAI" --query properties.endpoint -o tsv)"

echo "==== 3/5 Azure AI Search ($SKU)"
SRCH="$(az search service list -g "$RG" --query "[].name" -o tsv 2>/dev/null | grep -E "^srch-$P(-|$)" | head -1 || true)"
if [ -n "$SRCH" ]; then   # yours, in any state: a Free service still being set up counts against the quota
  ST="$(az search service show -g "$RG" -n "$SRCH" --query provisioningState -o tsv 2>/dev/null || true)"
  if [ "$ST" = provisioning ]; then printf '%s is still being set up by Azure ' "$SRCH"
    for _ in $(seq 1 60); do sleep 10; printf '.'; ST="$(az search service show -g "$RG" -n "$SRCH" --query provisioningState -o tsv 2>/dev/null || true)"; [ "$ST" != provisioning ] && break; done; echo; fi
  if [ "$ST" = failed ]; then echo "$SRCH failed to set up; deleting it"; az search service delete -g "$RG" -n "$SRCH" --yes -o none; SRCH=""
  elif [ "$ST" != succeeded ]; then echo "$SRCH is '$ST': run this script again in a few minutes"; exit 1; fi
fi
if [ -z "$SRCH" ]; then
  MADE=""
  for R in "$LOC" ${SEARCH_REGIONS:-eastus centralus westus2 westus3 southcentralus canadacentral}; do
    SRCH="srch-$P-$(set +o pipefail; LC_ALL=C tr -dc 'a-z0-9' </dev/urandom 2>/dev/null | head -c 4)"
    if OUT="$(az search service create -g "$RG" -n "$SRCH" --sku "$SKU" --location "$R" --partition-count 1 --replica-count 1 \
        --auth-options aadOrApiKey --aad-auth-failure-mode http401WithBearerChallenge -o none 2>&1)"; then MADE=1; echo "$SRCH created in $R"; break; fi
    if echo "$OUT" | grep -qiE 'InsufficientResourcesAvailable|out of the resources|not available in|LocationNotAvailable|RequestDisallowedByPolicy'; then
      echo "no room for a $SKU search service in $R; trying the next region"; continue; fi
    echo "$OUT"; echo "Search service not created (one Free search service per subscription?): ask your programme coordinator."; exit 1
  done
  [ -n "$MADE" ] || { echo "No region had room for a $SKU search service: try again in a few minutes."; exit 1; }
else echo "$SRCH there, kept"; fi
SKEY=""
az search service update -g "$RG" -n "$SRCH" --auth-options aadOrApiKey --aad-auth-failure-mode http401WithBearerChallenge -o none 2>/dev/null \
  || { echo "Entra sign-in not available: using the search key"; SKEY="$(az search admin-key show -g "$RG" --service-name "$SRCH" --query primaryKey -o tsv)"; }
SRCH_EP="https://$SRCH.search.windows.net"

DI_EP=""; DI_KEY=""
if [ -z "${SKIP_DOCINTEL:-}" ]; then
  echo "==== 4/5 Document Intelligence"
  DI="$(find_existing docint az cognitiveservices account list)"
  if [ -z "$DI" ]; then DI="docint-$P-$RUN"
    az cognitiveservices account create -g "$RG" -n "$DI" -l "$LOC" --kind FormRecognizer --sku F0 --custom-domain "$DI" --yes -o none 2>/dev/null \
    || az cognitiveservices account create -g "$RG" -n "$DI" -l "$LOC" --kind FormRecognizer --sku S0 --custom-domain "$DI" --yes -o none 2>/dev/null \
    || { echo "not created: index text documents first"; DI=""; }
    [ -n "$DI" ] && echo "$DI created"
  else echo "$DI there, kept"; fi
  if [ -n "$DI" ]; then
    DI_EP="$(az cognitiveservices account show -g "$RG" -n "$DI" --query properties.endpoint -o tsv)"
    DI_KEY="$(az cognitiveservices account keys list -g "$RG" -n "$DI" --query key1 -o tsv)"
  fi
fi

echo "==== 5/5 Waiting for the names, then writing .env"
for u in "$AOAI_EP" "$SRCH_EP" "$DI_EP"; do [ -n "$u" ] && wait_dns "$(echo "$u" | sed -E 's#https://([^/]+).*#\1#')"; done
old() { [ -f "$ENVF" ] && grep -E "^$1=" "$ENVF" | head -1 | cut -d= -f2- || true; }
DIMS="$(old EMBEDDING_DIMENSIONS)"; DIMS="${DIMS:-512}"; IDX="$(old AZURE_SEARCH_INDEX)"; IDX="${IDX:-group-$G-index}"
KEEP=""
if [ -f "$ENVF" ]; then cp "$ENVF" "$ENVF.bak"
  KEEP="$(grep -vE '^\s*#?\s*(AZURE_OPENAI_ENDPOINT|AZURE_OPENAI_CHAT_DEPLOYMENT|AZURE_OPENAI_API_VERSION|AZURE_OPENAI_EMBEDDING_DEPLOYMENT|EMBEDDING_DIMENSIONS|AZURE_SEARCH_ENDPOINT|AZURE_SEARCH_INDEX|AZURE_SEARCH_KEY|AZURE_OPENAI_API_KEY|DOCUMENT_INTELLIGENCE_ENDPOINT|DOCUMENT_INTELLIGENCE_KEY)=' "$ENVF.bak" \
        | grep -vE '^# (Written by azure-up|Session 4: retrieval)' | grep -v '^\s*$' || true)"
fi
echo "$KEEP" | grep -q '^PROMPT_VERSION=' || KEEP="$(printf '%s\nPROMPT_VERSION=v1' "$KEEP")"
{
  echo "# Written by azure-up.sh on $(date '+%Y-%m-%d %H:%M'). Never commit, paste or screenshot this file."
  echo "AZURE_OPENAI_ENDPOINT=$AOAI_EP"; echo "AZURE_OPENAI_CHAT_DEPLOYMENT=chat"; echo "AZURE_OPENAI_API_VERSION=2025-04-01-preview"
  echo "AZURE_OPENAI_EMBEDDING_DEPLOYMENT=embed"; echo "EMBEDDING_DIMENSIONS=$DIMS"
  echo "AZURE_SEARCH_ENDPOINT=$SRCH_EP"; echo "AZURE_SEARCH_INDEX=$IDX"; [ -n "$SKEY" ] && echo "AZURE_SEARCH_KEY=$SKEY"
  echo "DOCUMENT_INTELLIGENCE_ENDPOINT=$DI_EP"; echo "DOCUMENT_INTELLIGENCE_KEY=$DI_KEY"
  echo "$KEEP" | grep -v '^\s*$' || true
} > "$ENVF"
unset SKEY DI_KEY; echo ".env written (old copy: .env.bak)"

if [ -f "$ROOT/scripts/check_model.py" ]; then
  echo "==== Checking the model"; ok=""
  for _ in 1 2 3 4 5 6; do "$PY" "$ROOT/scripts/check_model.py" && { ok=1; break; }; echo "trying again in 30 seconds..."; sleep 30; done
  [ -n "$ok" ] || { echo "The model did not answer: read the FAIL line above"; exit 1; }
fi
if [ -n "${INGEST:-}" ] && [ -f "$ROOT/retrieval/ingest.py" ]; then
  echo "==== Rebuilding the index"; (cd "$ROOT" && "$PY" -m retrieval.ingest --source data/docs --recreate)
fi
echo; echo "READY in $(( $(date +%s) - START ))s."; echo "  model  $AOAI_EP"; echo "  search $SRCH_EP (index $IDX)"; [ -n "$DI_EP" ] && echo "  docint $DI_EP" || true
