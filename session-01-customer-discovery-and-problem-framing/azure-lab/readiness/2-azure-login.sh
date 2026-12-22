#!/usr/bin/env bash
# Step 2 of 3: sign in to Azure with your vLabs lab account (macOS / Linux).
#
# Start your lab in the vLabs portal first and keep the lab details page open.
# The script asks for these vLabs fields: loginId, eaTenantId and eaSubscriptionGuid, saves them to
# readiness/lab-config.json, and opens the Microsoft sign-in, where you enter loginId and loginpassword
# (and complete MFA if the lab tenant asks for it).
#
#   bash readiness/2-azure-login.sh            vLabs details and sign-in
#   bash readiness/2-azure-login.sh --all      also your group's resource details (for step 3)
#   bash readiness/2-azure-login.sh --device   sign in with a code in a private browser window
#   bash readiness/2-azure-login.sh --use-password   type loginpassword here (only for lab tenants without MFA)
#
# The password is never written to disk.
# Next: python3 readiness/3-check-azure-access.py
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG="$HERE/lab-config.json"
ALL=""; DEVICE=""; USEPW=""
for a in "$@"; do case "$a" in --all) ALL=1 ;; --device) DEVICE="--use-device-code" ;; --use-password) USEPW=1 ;; esac; done

die() { echo "ERROR: $1" >&2; exit 1; }
cfg() { python3 -c "import json,sys;v=json.load(open(sys.argv[1],encoding='utf-8-sig')).get(sys.argv[2],'');print('' if '<' in str(v) else v)" "$CONFIG" "$1"; }
setcfg() { python3 -c "import json,sys;p=sys.argv[1];d=json.load(open(p,encoding='utf-8-sig'));d[sys.argv[2]]=sys.argv[3];json.dump(d,open(p,'w'),indent=2)" "$CONFIG" "$1" "$2"; }
ask() { # key label required
  local cur val; cur=$(cfg "$1")
  if [ -n "$cur" ]; then read -r -p "$2 [$cur]: " val; else read -r -p "$2: " val; fi
  if [ -n "$val" ]; then setcfg "$1" "$val"; elif [ "${3:-}" = "req" ] && [ -z "$cur" ]; then die "$2 is required. Copy it from the vLabs lab details."; fi
}

echo
echo "Before you continue:"
echo "  1. Open the vLabs portal and START your lab. Wait until it shows as running."
echo "  2. Keep the lab details page open: you will copy values from it."
echo "  3. Use the LAB account, never your work account."
echo
read -r -p "Is your vLabs lab started and running? (y/n) " ans
case "$ans" in [yY]*) ;; *) die "Start the lab in the vLabs portal, then run this script again." ;; esac
command -v az >/dev/null 2>&1 || die "Azure CLI not found. Run step 1 first."
[ -f "$CONFIG" ] || cp "$HERE/lab-config.example.json" "$CONFIG"

echo; echo "Copy these fields from the vLabs lab details page (Enter keeps the value in brackets):"
echo "  loginId, eaTenantId, eaSubscriptionGuid. Keep loginpassword ready for the sign-in window."
ask lab_username "loginId (lab user name)" req
PASSWORD=""
[ -n "$USEPW" ] && { read -r -s -p "loginpassword (not saved): " PASSWORD; echo; }
ask tenant_id "eaTenantId" req
ask subscription_id "eaSubscriptionGuid" req
USER_LAB=$(cfg lab_username); TENANT=$(cfg tenant_id); SUB=$(cfg subscription_id)
[ -z "$(cfg expected_user_domain)" ] && case "$USER_LAB" in *@*) setcfg expected_user_domain "${USER_LAB#*@}" ;; esac

if [ -n "$ALL" ]; then
  echo; echo "Your group's details, from your programme coordinator's message (Enter skips):"
  ask resource_group "Resource group"
  ask openai_endpoint "Azure OpenAI endpoint (https://...openai.azure.com)"
  ask chat_deployment "Chat deployment name"
  ask embedding_deployment "Embedding deployment name"
  ask search_endpoint "AI Search endpoint (https://...search.windows.net)"
  ask document_intelligence_endpoint "Document Intelligence endpoint"
  ask storage_account "Storage account name"
  ask storage_container "Storage container"
  ask acr_name "Container registry name"
  ask container_app "Container App name"
  ask devops_org_url "Azure DevOps organisation URL (https://dev.azure.com/...)"
  ask devops_project "Azure DevOps project"
  ask devops_repo "Your group repository"
  ask devops_pipeline "Your group pipeline"
fi
echo "Saved to $CONFIG (no password)."

echo; echo "Signing in as $USER_LAB ..."
SIGNED=""
if [ -z "$DEVICE" ] && [ -n "$PASSWORD" ]; then
  if az login --username "$USER_LAB" --password="$PASSWORD" --tenant "$TENANT" --only-show-errors --output none 2>/dev/null; then SIGNED=1
  else echo "Direct sign-in was not accepted (often because the tenant requires MFA). Opening interactive sign-in."; fi
fi
unset PASSWORD
if [ -z "$SIGNED" ]; then
  echo "Sign in as $USER_LAB (loginId) with the loginpassword from vLabs, and complete MFA if asked. If your own account appears, choose 'Use another account'."
  az login --tenant "$TENANT" $DEVICE --only-show-errors --output none || die "Sign-in failed. If the error above says CERTIFICATE_VERIFY_FAILED, run ./readiness/0-fix-certificates.sh and open a new terminal. Otherwise check the lab user name and password, and that the lab is still running."
fi
az account set --subscription "$SUB" 2>/dev/null || die "Subscription $SUB is not visible to this account. Is the lab still running?"

USER_NAME=$(az account show --query user.name -o tsv)
echo
echo "Signed in:"
echo "  User         : $USER_NAME"
echo "  Tenant       : $(az account show --query tenantId -o tsv)"
echo "  Subscription : $(az account show --query name -o tsv) ($SUB)"
[ "$USER_NAME" = "$USER_LAB" ] || die "Signed in as $USER_NAME, not the lab account $USER_LAB. Run 'az logout', then rerun with --device in a private browser window."

ORG=$(cfg devops_org_url); PROJECT=$(cfg devops_project)
if [ -n "$ORG" ] && [ -n "$PROJECT" ]; then
  az devops configure --defaults organization="$ORG" project="$PROJECT" 2>/dev/null && echo "  Azure DevOps : $ORG / $PROJECT"
fi
echo
[ -z "$ALL" ] && echo "Before step 3: run this script with --all once, or fill the rest of $CONFIG, using your programme coordinator's message."
echo "Next: python3 $HERE/3-check-azure-access.py"
