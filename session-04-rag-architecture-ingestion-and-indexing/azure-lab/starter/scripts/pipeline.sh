#!/usr/bin/env bash
# Session 4, lab 1: your deployment pipeline, as one script (macOS / Linux).
# Same stages as pipeline.ps1 and pipelines/azure-pipelines.yml: test, build and deploy, smoke test.
#   ./scripts/pipeline.sh a               # group a (run azure-up.sh first in every session)
#   SKIP_DEPLOY=1 ./scripts/pipeline.sh a
set -uo pipefail
G="${1:?group a-e}"; LOC="${LOCATION:-eastus2}"
RG="rg-fde-group-$G"; APP="app-fde-group-$G"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; START=$(date +%s)
fail() { echo; echo "PIPELINE FAILED: $1"; exit 1; }
[ -f "$ROOT/.env" ] || fail "no .env: run azure-up first"
get() { grep -E "^$1=" "$ROOT/.env" | head -1 | cut -d= -f2-; }
AOAI="$(get AZURE_OPENAI_ENDPOINT | sed -E 's#https://([^.]+)\..*#\1#')"; [ -n "$AOAI" ] || fail "AZURE_OPENAI_ENDPOINT missing: run azure-up first"

echo "==== Stage 1: Test"
(cd "$ROOT" && python -m pytest -q) || fail "tests failed: nothing was deployed"

if [ -z "${SKIP_DEPLOY:-}" ]; then
  echo "==== Stage 2: Build in Azure and deploy"
  set -e
  az extension add --name containerapp --upgrade --only-show-errors -o none
  az provider register --namespace Microsoft.App --wait -o none
  az provider register --namespace Microsoft.OperationalInsights --wait -o none
  VARS=()
  for k in AZURE_OPENAI_ENDPOINT AZURE_OPENAI_CHAT_DEPLOYMENT AZURE_OPENAI_API_VERSION PROMPT_VERSION \
           AZURE_OPENAI_EMBEDDING_DEPLOYMENT EMBEDDING_DIMENSIONS AZURE_SEARCH_ENDPOINT AZURE_SEARCH_INDEX \
           DOCUMENT_INTELLIGENCE_ENDPOINT TOP_K; do
    v="$(get $k)"; [ -n "$v" ] && VARS+=("$k=$v")
  done
  # The app pulls with the registry's own login: lab accounts cannot give the app a role to pull with.
  ACR="$(az acr list -g "$RG" --query "[0].name" -o tsv)"
  if [ -z "$ACR" ]; then
    ACR="acrfde$G$(set +o pipefail; LC_ALL=C tr -dc 'a-z0-9' </dev/urandom 2>/dev/null | head -c 6)"
    az acr create -g "$RG" -n "$ACR" -l "$LOC" --sku Basic --admin-enabled true -o none; echo "registry $ACR created"
  else az acr update -n "$ACR" --admin-enabled true -o none; fi
  ACR_USER="$(az acr credential show -n "$ACR" --query username -o tsv)"
  ACR_PASS="$(az acr credential show -n "$ACR" --query 'passwords[0].value' -o tsv)"
  [ -n "$(az containerapp list -g "$RG" --query "[?name=='$APP'].name" -o tsv)" ] && \
    az containerapp registry set -n "$APP" -g "$RG" --server "$ACR.azurecr.io" --username "$ACR_USER" --password "$ACR_PASS" -o none
  az containerapp up --name "$APP" --resource-group "$RG" --location "$LOC" --source "$ROOT" \
     --registry-server "$ACR.azurecr.io" --registry-username "$ACR_USER" --registry-password "$ACR_PASS" \
     --ingress external --target-port 8000 --env-vars "${VARS[@]}"
  unset ACR_PASS
  SECRETS=("aoai-key=$(az cognitiveservices account keys list -g "$RG" -n "$AOAI" --query key1 -o tsv)")
  REFS=("AZURE_OPENAI_API_KEY=secretref:aoai-key")
  SE="$(get AZURE_SEARCH_ENDPOINT)"
  if [ -n "$SE" ]; then
    SN="$(echo "$SE" | sed -E 's#https://([^.]+)\..*#\1#')"
    SECRETS+=("search-key=$(az search admin-key show -g "$RG" --service-name "$SN" --query primaryKey -o tsv)")
    REFS+=("AZURE_SEARCH_KEY=secretref:search-key")
  fi
  az containerapp secret set -n "$APP" -g "$RG" --secrets "${SECRETS[@]}" -o none
  az containerapp update -n "$APP" -g "$RG" --set-env-vars "${REFS[@]}" -o none
  unset SECRETS; set +e
else
  echo "==== Stage 2: Deploy skipped"
fi

echo "==== Stage 3: Smoke test"
for _ in $(seq 1 24); do
  REV="$(az containerapp show -n "$APP" -g "$RG" --query "[properties.latestRevisionName, properties.latestReadyRevisionName]" -o tsv | tr '\n' ' ')"
  set -- $REV; [ -n "${1:-}" ] && [ "${1:-}" = "${2:-}" ] && { echo "serving revision $1"; break; }; sleep 5
done
URL="https://$(az containerapp show -n "$APP" -g "$RG" --query properties.configuration.ingress.fqdn -o tsv)"
ok=""; for i in $(seq 1 12); do curl -fsS "$URL/health" && { ok=1; echo; break; }; sleep 10; done
[ -n "$ok" ] || fail "$URL/health did not answer within two minutes"
if [ -f "$ROOT/smoke.json" ]; then
  python - "$URL" "$ROOT/smoke.json" <<'PY' || fail "smoke requests failed. The new version is live: fix it and run again."
import json, sys, urllib.request, urllib.error
url, path = sys.argv[1], sys.argv[2]; bad = 0
for t in json.load(open(path)):
    req = urllib.request.Request(url + t["path"], data=json.dumps(t["body"]).encode(), headers={"Content-Type": "application/json"})
    try:
        r = urllib.request.urlopen(req, timeout=90); status, text = r.status, r.read().decode()
    except urllib.error.HTTPError as e:
        status, text = e.code, e.read().decode(errors="replace")
    ok = status == t["expect"] and (not t.get("contains") or t["contains"] in text.replace(" ", ""))
    bad += not ok
    print(("PASS" if ok else "FAIL"), t.get("name", ""), t["path"], "got", status, "expected", t["expect"], t.get("contains", ""))
    if not ok and text:
        print("      the app said:", text[:400])
sys.exit(1 if bad else 0)
PY
else
  echo "no smoke.json: only /health was checked. Copy smoke.example.json to smoke.json and add your own requests."
fi
echo "$URL" > "$ROOT/deployed-url.txt"
echo; echo "PIPELINE PASSED in $(( ($(date +%s)-START) ))s. Your app: $URL"
