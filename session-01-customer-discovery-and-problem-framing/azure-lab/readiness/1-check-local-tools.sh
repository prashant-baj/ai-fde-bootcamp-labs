#!/usr/bin/env bash
# Step 1 of 3: local tooling check (macOS / Linux).
# Checks the tools and network access the labs need. Changes nothing on your machine.
#   bash readiness/1-check-local-tools.sh
# Next: readiness/2-azure-login.sh

fails=0; warns=0
pass() { printf "  PASS  %-26s %s\n" "$1" "$2"; }
fail() { printf "  FAIL  %-26s %s\n" "$1" "$2"; fails=$((fails+1)); }
warn() { printf "  WARN  %-26s %s\n" "$1" "$2"; warns=$((warns+1)); }

echo "Tools"
tool() { # name command required hint
  if command -v "$2" >/dev/null 2>&1; then pass "$1" "$($2 --version 2>/dev/null | head -n1)"; return 0
  elif [ "$3" = "yes" ]; then fail "$1" "$4"; else warn "$1" "$4"; fi
  return 1
}
tool "git"     git  yes "Install git: https://git-scm.com/downloads"
tool "VS Code" code no  "Recommended editor: https://code.visualstudio.com"

PY=""
for c in python3 python; do command -v "$c" >/dev/null 2>&1 && { PY="$c"; break; }; done
if [ -n "$PY" ]; then
  v=$($PY -c 'import sys;print("%d.%d.%d"%sys.version_info[:3])')
  if $PY -c 'import sys;sys.exit(0 if sys.version_info>=(3,11) else 1)'; then pass "Python 3.11+" "Python $v ($PY)"
  else fail "Python 3.11+" "Found $v. Install 3.11 or later."; fi
  if $PY -c 'import venv' 2>/dev/null; then pass "Python venv" "venv module available"
  else fail "Python venv" "Install the venv module (e.g. python3-venv)."; fi
else
  fail "Python 3.11+" "Python not found. Install 3.11 or later."
fi

if tool "Azure CLI" az yes "Required from session 3: https://learn.microsoft.com/cli/azure/install-azure-cli"; then
  ext=$(az extension list --query "[?name=='azure-devops'].version" -o tsv 2>/dev/null)
  if [ -n "$ext" ]; then pass "az devops extension" "version $ext"
  else fail "az devops extension" "Run: az extension add --name azure-devops"; fi
fi

echo; echo "Network"
reach() { # name url
  code=$(curl -s -o /dev/null -w "%{http_code}" -I --max-time 15 "$2")
  if [ "$code" != "000" ]; then pass "Reach $1" "$2 (HTTP $code)"; else fail "Reach $1" "$2 not reachable. Check proxy or firewall."; fi
}
reach "GitHub"                 https://github.com
reach "Python packages"        https://pypi.org/simple/openai/
reach "Package downloads"      https://files.pythonhosted.org
reach "Microsoft sign-in"      https://login.microsoftonline.com
reach "Azure portal"           https://portal.azure.com
reach "Azure Resource Manager" https://management.azure.com
reach "Microsoft Foundry"      https://ai.azure.com
reach "Azure DevOps"           https://dev.azure.com

echo
if [ $fails -gt 0 ]; then echo "$fails check(s) failed. Fix these, then run this script again."; exit 1; fi
if [ $warns -gt 0 ]; then echo "Local tools ready, with $warns warning(s)."; else echo "Local tools ready."; fi
echo "Next: start your lab in the vLabs portal, then run readiness/2-azure-login.sh"
