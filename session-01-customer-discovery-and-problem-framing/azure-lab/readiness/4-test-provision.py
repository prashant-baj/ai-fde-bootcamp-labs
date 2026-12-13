"""Step 4 (optional): prove you can CREATE what the labs need, in a throw-away resource group.

Step 3 checks resources that already exist. This script instead creates a temporary resource
group, creates test resources in it, uses them, and deletes everything at the end.

Run after step 2 (signed in with your vLabs lab account), inside your .venv:

    python readiness/4-test-provision.py                 # quick: about 3 minutes
    python readiness/4-test-provision.py --full          # full: about 10-15 minutes
    python readiness/4-test-provision.py --cleanup       # delete test groups left by an interrupted run
    python readiness/4-test-provision.py --policies      # list the Azure Policy rules on the lab subscription

Quick mode
  - resource providers registered (Cognitive Services, Search, Container Apps, Registry, Storage)
  - create a resource group
  - create a storage account (shared keys off), grant yourself a data role, write and read a blob
  - validate, without creating, an Azure OpenAI account, a free AI Search service, a free
    Document Intelligence resource, a container registry and a Container Apps environment
    (this catches blocked regions, blocked SKUs and Azure Policy denials at no cost)
Full mode adds, for real
  - Azure OpenAI account + a small chat model deployment + one keyless chat call
  - container registry, Container Apps environment and a hello-world container app reached over HTTPS
  - with --include-free-tiers: a free AI Search service and a free Document Intelligence resource
    (only one free one of each is allowed per subscription, so this is skipped if one already exists)

Everything is keyless (your az login) and tagged purpose=readiness-test. The resource group is deleted
at the end even if a check fails (use --keep to inspect it). Cognitive Services resources are purged
after deletion so they do not block names or quota. Costs are a few rupees at most for a full run.
"""
from __future__ import annotations

import argparse
import json
import os
import random
import re
import shutil
import string
import subprocess
import sys
import tempfile
import time
import urllib.request
from pathlib import Path

TAG = "purpose=readiness-test"
results: list[tuple[str, str, str, str]] = []
CHAT_MODEL = ("gpt-4o-mini", "2024-07-18")  # small, widely available; override with --model name:version


def record(area: str, check: str, status: str, detail: str = "") -> None:
    results.append((area, check, status, detail))
    print(f"  {status:<4}  {area:<10} {check:<42} {detail}", flush=True)


def is_set(v) -> bool:
    return bool(v) and "<" not in str(v)


def find_az() -> str | None:
    exe = shutil.which("az") or shutil.which("az.cmd")
    if exe:
        return exe
    for base in (os.getenv("ProgramFiles"), os.getenv("ProgramFiles(x86)"),
                 os.path.join(os.getenv("LOCALAPPDATA", ""), "Programs")):
        if base:
            cand = os.path.join(base, "Microsoft SDKs", "Azure", "CLI2", "wbin", "az.cmd")
            if os.path.exists(cand):
                return cand
    return None


def az(*args: str, timeout: int = 600) -> tuple[bool, object]:
    exe = find_az()
    if not exe:
        return False, "Azure CLI not found. Close ALL VS Code windows and reopen VS Code."
    env = dict(os.environ, AZURE_EXTENSION_USE_DYNAMIC_INSTALL="yes_without_prompt")
    try:
        p = subprocess.run([exe, *args, "-o", "json", "--only-show-errors"], capture_output=True,
                           text=True, timeout=timeout, env=env)
    except subprocess.TimeoutExpired:
        return False, "timed out"
    if p.returncode != 0:
        err = (p.stderr or p.stdout)
        if any(code in err for code in ("AADSTS50076", "AADSTS50079", "AADSTS50158", "interaction_required")):
            return False, ("The lab tenant requires MFA, and this sign-in did not include it. Run step 2 again"
                           " (2-azure-login, without -UsePassword) and complete MFA in the sign-in window.")
        lines = [l for l in (p.stderr or p.stdout).strip().splitlines() if l.strip()]
        msg = next((l for l in lines if "Code:" in l or "Message:" in l or "ERROR" in l), lines[-1] if lines else "")
        return False, (msg or f"exit code {p.returncode}").replace("ERROR: ", "")[:200]
    try:
        return True, json.loads(p.stdout) if p.stdout.strip() else {}
    except json.JSONDecodeError:
        return True, p.stdout.strip()


def retry(fn, seconds: int = 180, every: int = 15):
    """Data-plane roles take a few minutes to apply. Retry until they do."""
    end = time.time() + seconds
    while True:
        ok, out = fn()
        if ok or time.time() > end:
            return ok, out
        time.sleep(every)


def suffix(n: int = 6) -> str:
    return "".join(random.choices(string.ascii_lowercase + string.digits, k=n))


# --- Steps -----------------------------------------------------------------
def signed_in(c: dict) -> dict | None:
    ok, acct = az("account", "show")
    if not ok:
        record("sign-in", "Azure CLI signed in", "FAIL", "Run step 2 (2-azure-login).")
        return None
    user = acct.get("user", {}).get("name", "?")
    if is_set(c.get("lab_username")) and user.lower() != c["lab_username"].lower():
        record("sign-in", "Signed in as the lab user", "FAIL", f"Expected {c['lab_username']}. Run step 2.")
        return None
    if is_set(c.get("subscription_id")) and acct.get("id") != c["subscription_id"]:
        record("sign-in", "Lab subscription selected", "FAIL", "Run step 2 again.")
        return None
    record("sign-in", "Lab account and subscription", "PASS", acct.get("name", ""))
    return acct


def my_object_id() -> str | None:
    ok, me = az("ad", "signed-in-user", "show")
    return me.get("id") if ok and isinstance(me, dict) else None


def grant(role: str, scope: str, oid: str | None, upn: str) -> bool:
    who = ["--assignee-object-id", oid, "--assignee-principal-type", "User"] if oid else ["--assignee", upn]
    ok, out = az("role", "assignment", "create", "--role", role, "--scope", scope, *who)
    if ok or "already exists" in str(out).lower():
        record("rbac", f"Grant yourself {role}", "PASS")
        return True
    record("rbac", f"Grant yourself {role}", "WARN",
           "Your lab account cannot assign roles. The programme coordinator must grant data roles. " + str(out)[:80])
    return False


def check_providers() -> None:
    for ns in ("Microsoft.CognitiveServices", "Microsoft.Search", "Microsoft.App",
               "Microsoft.ContainerRegistry", "Microsoft.Storage", "Microsoft.OperationalInsights"):
        ok, st = az("provider", "show", "--namespace", ns, "--query", "registrationState")
        state = st if ok else str(st)
        if ok and state == "Registered":
            record("providers", ns, "PASS")
            continue
        ok2, out = az("provider", "register", "--namespace", ns, "--wait", timeout=300)
        record("providers", ns, "PASS" if ok2 else "FAIL",
               "registered now" if ok2 else f"{state}. Cannot register: ask your programme coordinator. {out}"[:160])


def storage_roundtrip(rg: str, loc: str, oid: str | None, upn: str) -> None:
    name = "strdy" + suffix(10)
    ok, sa = az("storage", "account", "create", "-g", rg, "-n", name, "-l", loc, "--sku", "Standard_LRS",
                "--kind", "StorageV2", "--allow-shared-key-access", "false", "--min-tls-version", "TLS1_2",
                "--tags", TAG)
    record("storage", "Create storage account (no keys)", "PASS" if ok else "FAIL", name if ok else str(sa))
    if not ok:
        return
    granted = grant("Storage Blob Data Contributor", sa["id"], oid, upn)
    if not granted:
        record("storage", "Write and read a blob", "SKIP", "needs the data role above")
        return
    common = ["--account-name", name, "--auth-mode", "login"]
    ok, out = retry(lambda: az("storage", "container", "create", "-n", "readiness", *common))
    if not ok:
        record("storage", "Create container (keyless)", "FAIL", str(out))
        return
    with tempfile.TemporaryDirectory() as d:
        src = Path(d, "hello.txt"); src.write_text("readiness test", encoding="utf-8")
        ok, out = retry(lambda: az("storage", "blob", "upload", "-c", "readiness", "-n", "hello.txt",
                                   "-f", str(src), "--overwrite", *common))
        if ok:
            dst = Path(d, "back.txt")
            ok, out = az("storage", "blob", "download", "-c", "readiness", "-n", "hello.txt", "-f", str(dst), *common)
            ok = ok and dst.read_text(encoding="utf-8") == "readiness test"
    record("storage", "Write and read a blob (keyless)", "PASS" if ok else "FAIL", "" if ok else str(out))


def policy_reasons(err: str) -> list[str]:
    """Pull the policy names and their allowed values out of a policy-violation error."""
    reasons: list[str] = []
    start = err.find("{")
    try:
        body = json.loads(err[start:]) if start >= 0 else {}
    except json.JSONDecodeError:
        body = {}
    def walk(node):
        if isinstance(node, dict):
            if node.get("type") == "PolicyViolation" and isinstance(node.get("info"), dict):
                info = node["info"]
                name = info.get("policyDefinitionDisplayName") or info.get("policyAssignmentDisplayName") or "policy"
                params = info.get("policyAssignmentParameters") or {}
                allowed = "; ".join(f"{k}={v.get('value') if isinstance(v, dict) else v}" for k, v in params.items())
                reasons.append(name + (f"  [{allowed}]" if allowed else ""))
            for v in node.values():
                walk(v)
        elif isinstance(node, list):
            for v in node:
                walk(v)
    walk(body)
    if not reasons:
        reasons += re.findall(r"policyDefinitionDisplayName[\\\"': ]+([^\\\"',]+)", err)
    return list(dict.fromkeys(reasons))


def validate(rg: str, area: str, label: str, resource: dict) -> None:
    tpl = {"$schema": "https://schema.management.azure.com/schemas/2019-04-01/deploymentTemplate.json#",
           "contentVersion": "1.0.0.0", "resources": [resource]}
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as f:
        json.dump(tpl, f); path = f.name
    try:
        exe = find_az()
        p = subprocess.run([exe, "deployment", "group", "validate", "-g", rg, "--template-file", path,
                            "-o", "json", "--only-show-errors"], capture_output=True, text=True, timeout=300)
    finally:
        os.unlink(path)
    if p.returncode == 0:
        record(area, f"Allowed: {label}", "PASS", "validated, not created")
        return
    err = (p.stderr or p.stdout)
    reasons = policy_reasons(err)
    if reasons:
        record(area, f"Allowed: {label}", "FAIL", "blocked by Azure Policy on the lab subscription")
        for r in reasons:
            print(f"{'':18}policy: {r}"[:400], flush=True)
    else:
        lines = [l for l in err.strip().splitlines() if l.strip()]
        record(area, f"Allowed: {label}", "FAIL", (lines[-1] if lines else "validation failed")[:200])


def validations(rg: str, loc: str) -> None:
    tags = {"purpose": "readiness-test"}
    cog = lambda kind, sku: {"type": "Microsoft.CognitiveServices/accounts", "apiVersion": "2023-05-01",
                             "name": f"rdy{kind.lower()[:6]}{suffix()}", "location": loc, "tags": tags,
                             "kind": kind, "sku": {"name": sku},
                             "properties": {"customSubDomainName": f"rdy{kind.lower()[:6]}{suffix()}",
                                            "disableLocalAuth": True}}
    validate(rg, "models", "Azure OpenAI account", cog("OpenAI", "S0"))
    validate(rg, "docs", "Document Intelligence (F0)", cog("FormRecognizer", "F0"))
    validate(rg, "search", "AI Search (free tier)",
             {"type": "Microsoft.Search/searchServices", "apiVersion": "2023-11-01", "name": "rdysrch" + suffix(),
              "location": loc, "tags": tags, "sku": {"name": "free"}})
    validate(rg, "deploy", "Container registry (Basic)",
             {"type": "Microsoft.ContainerRegistry/registries", "apiVersion": "2023-07-01", "name": "rdyacr" + suffix(10),
              "location": loc, "tags": tags, "sku": {"name": "Basic"}, "properties": {"adminUserEnabled": False}})
    validate(rg, "deploy", "Container Apps environment",
             {"type": "Microsoft.App/managedEnvironments", "apiVersion": "2024-03-01", "name": "rdy-env-" + suffix(),
              "location": loc, "tags": tags, "properties": {}})


def full_openai(rg: str, loc: str, oid: str | None, upn: str, model: tuple[str, str], created: list) -> None:
    name = "rdy-aoai-" + suffix()
    ok, acc = az("cognitiveservices", "account", "create", "-g", rg, "-n", name, "-l", loc, "--kind", "OpenAI",
                 "--sku", "S0", "--custom-domain", name, "--tags", TAG, "--yes")
    record("models", "Create Azure OpenAI account", "PASS" if ok else "FAIL", name if ok else str(acc))
    if not ok:
        return
    created.append(name)
    az("resource", "update", "--ids", acc["id"], "--set", "properties.disableLocalAuth=true")
    ok, out = az("cognitiveservices", "account", "deployment", "create", "-g", rg, "-n", name,
                 "--deployment-name", "chat", "--model-name", model[0], "--model-version", model[1],
                 "--model-format", "OpenAI", "--sku-name", "GlobalStandard", "--sku-capacity", "1")
    record("models", f"Deploy {model[0]}", "PASS" if ok else "FAIL",
           "" if ok else str(out) + "  (quota or region: try --location or --model)")
    if not ok:
        return
    if not grant("Cognitive Services OpenAI User", acc["id"], oid, upn):
        record("models", "Keyless chat call", "SKIP", "needs the data role above")
        return
    endpoint = acc.get("properties", {}).get("endpoint", f"https://{name}.openai.azure.com/").rstrip("/")
    body = json.dumps({"messages": [{"role": "user", "content": "Reply with the single word: ready"}],
                       "max_tokens": 5})
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as f:
        f.write(body); path = f.name
    try:
        ok, out = retry(lambda: az("rest", "--method", "post", "--resource", "https://cognitiveservices.azure.com",
                                   "--url", f"{endpoint}/openai/deployments/chat/chat/completions?api-version=2024-10-21",
                                   "--body", f"@{path}", "--headers", "Content-Type=application/json"), seconds=300)
    finally:
        os.unlink(path)
    reply = out["choices"][0]["message"]["content"] if ok and isinstance(out, dict) and out.get("choices") else ""
    record("models", "Keyless chat call", "PASS" if ok else "FAIL", reply.strip()[:30] if ok else str(out))


def full_containers(rg: str, loc: str) -> None:
    acr = "rdyacr" + suffix(10)
    ok, out = az("acr", "create", "-g", rg, "-n", acr, "-l", loc, "--sku", "Basic", "--tags", TAG)
    record("deploy", "Create container registry", "PASS" if ok else "FAIL", acr if ok else str(out))
    env = "rdy-env-" + suffix()
    ok, out = az("containerapp", "env", "create", "-g", rg, "-n", env, "-l", loc,
                 "--logs-destination", "none", "--tags", TAG, timeout=900)
    record("deploy", "Create Container Apps environment", "PASS" if ok else "FAIL", env if ok else str(out))
    if not ok:
        return
    app = "rdy-app-" + suffix()
    ok, out = az("containerapp", "create", "-g", rg, "-n", app, "--environment", env,
                 "--image", "mcr.microsoft.com/k8se/quickstart:latest", "--ingress", "external",
                 "--target-port", "80", "--system-assigned", "--tags", TAG, timeout=900)
    record("deploy", "Create container app (managed identity)", "PASS" if ok else "FAIL", app if ok else str(out))
    if not ok:
        return
    fqdn = out.get("properties", {}).get("configuration", {}).get("ingress", {}).get("fqdn")
    status = "no address"
    for _ in range(12):
        try:
            with urllib.request.urlopen(f"https://{fqdn}", timeout=15) as r:
                status = r.status
                break
        except Exception as e:  # noqa: BLE001 - first requests often fail while the app starts
            status = type(e).__name__
            time.sleep(10)
    record("deploy", "App answers over HTTPS", "PASS" if status == 200 else "FAIL", f"https://{fqdn}  ({status})")


def full_free_tiers(rg: str, loc: str, created: list) -> None:
    ok, existing = az("search", "service", "list", "--query", "[?sku.name=='free'].name")
    if ok and existing:
        record("search", "Create free AI Search", "SKIP", f"one already exists ({existing[0]}); only one allowed")
    else:
        name = "rdysrch" + suffix()
        ok, out = az("search", "service", "create", "-g", rg, "-n", name, "-l", loc, "--sku", "free",
                     "--tags", TAG, timeout=900)
        record("search", "Create free AI Search", "PASS" if ok else "FAIL", name if ok else str(out))
    ok, existing = az("cognitiveservices", "account", "list",
                      "--query", "[?kind=='FormRecognizer' && sku.name=='F0'].name")
    if ok and existing:
        record("docs", "Create free Document Intelligence", "SKIP", f"one already exists ({existing[0]})")
        return
    name = "rdy-docs-" + suffix()
    ok, out = az("cognitiveservices", "account", "create", "-g", rg, "-n", name, "-l", loc, "--kind",
                 "FormRecognizer", "--sku", "F0", "--custom-domain", name, "--tags", TAG, "--yes")
    record("docs", "Create free Document Intelligence", "PASS" if ok else "FAIL", name if ok else str(out))
    if ok:
        created.append(name)


def delete_group(rg: str, loc: str, cognitive: list, wait: bool) -> None:
    print(f"\nCleaning up: deleting resource group {rg} ...", flush=True)
    args = ["group", "delete", "-n", rg, "--yes"] + ([] if wait else ["--no-wait"])
    ok, out = az(*args, timeout=1800)
    record("cleanup", "Delete test resource group", "PASS" if ok else "FAIL",
           ("deleted" if wait else "deletion started") if ok else f"{out}. Run again with --cleanup.")
    for name in cognitive:  # soft-deleted accounts keep names and quota until purged
        ok, out = az("cognitiveservices", "account", "purge", "-l", loc, "-g", rg, "-n", name)
        record("cleanup", f"Purge {name}", "PASS" if ok else "WARN", "" if ok else str(out))


def cleanup_leftovers() -> int:
    ok, groups = az("group", "list", "--tag", TAG, "--query", "[].name")
    if not ok:
        print(f"Could not list resource groups: {groups}")
        return 1
    if not groups:
        print("No test resource groups left. Nothing to delete.")
        return 0
    for g in groups:
        print(f"Deleting {g} ...", flush=True)
        ok, out = az("group", "delete", "-n", g, "--yes", "--no-wait")
        print("  started" if ok else f"  failed: {out}")
    ok, deleted = az("cognitiveservices", "account", "list-deleted")
    for d in (deleted or []) if ok else []:
        if d.get("name", "").startswith("rdy-"):
            rg = d["id"].split("/resourceGroups/")[1].split("/")[0]
            az("cognitiveservices", "account", "purge", "-l", d["location"], "-g", rg, "-n", d["name"])
            print(f"  purged {d['name']}")
    return 0


ARM = "https://management.azure.com"


def arm_get(resource_id: str, api: str = "2023-04-01") -> tuple[bool, object]:
    return az("rest", "--method", "get", "--url", f"{ARM}{resource_id}?api-version={api}")


def rule_summary(node, out: list[str], depth: int = 0) -> None:
    """Collect the field conditions (type, sku, location, kind) from a policy rule."""
    if depth > 8:
        return
    if isinstance(node, dict):
        field = node.get("field")
        if isinstance(field, str):
            for op in ("in", "notIn", "equals", "notEquals", "like", "notLike", "contains"):
                if op in node:
                    val = node[op]
                    out.append(f"{field} {op} {json.dumps(val)[:600]}")
        for v in node.values():
            rule_summary(v, out, depth + 1)
    elif isinstance(node, list):
        for v in node:
            rule_summary(v, out, depth + 1)


def show_definition(def_id: str, values: dict, indent: str = "    ") -> None:
    ok, d = arm_get(def_id)
    if not ok:
        print(f"{indent}{def_id.split('/')[-1]}: cannot read ({d})")
        return
    props = d.get("properties", {})
    rule = props.get("policyRule", {})
    effect = rule.get("then", {}).get("effect", "")
    if isinstance(effect, str) and effect.startswith("[parameters("):
        key = effect.split("'")[1]
        effect = values.get(key, props.get("parameters", {}).get(key, {}).get("defaultValue", effect))
    print(f"{indent}- {props.get('displayName') or d.get('name')}  (effect: {effect})")
    for k, v in values.items():
        print(f"{indent}    {k}: {json.dumps(v)[:600]}")
    conds: list[str] = []
    rule_summary(rule.get("if", {}), conds)
    for c in dict.fromkeys(conds):
        print(f"{indent}    rule: {c}")


def list_policies() -> int:
    ok, items = az("policy", "assignment", "list", "--disable-scope-strict-match")
    if not ok:
        print(f"Could not list policy assignments: {items}")
        return 1
    print(f"{len(items)} policy assignment(s) apply to this subscription:\n")
    for it in items:
        print(f"- {it.get('displayName') or it.get('name')}  ({it.get('enforcementMode', 'Default')})")
        params = {k: (v.get("value") if isinstance(v, dict) else v) for k, v in (it.get("parameters") or {}).items()}
        def_id = it.get("policyDefinitionId", "")
        print(f"    definition: {def_id}")
        if "/policySetDefinitions/" in def_id:
            ok, ps = arm_get(def_id)
            if not ok:
                print(f"    cannot read the initiative: {ps}")
                continue
            set_params = ps.get("properties", {}).get("parameters", {})
            members = ps.get("properties", {}).get("policyDefinitions", [])
            print(f"    initiative with {len(members)} policies:")
            for m in members:
                vals = {}
                for k, v in (m.get("parameters") or {}).items():
                    val = v.get("value") if isinstance(v, dict) else v
                    if isinstance(val, str) and val.startswith("[parameters("):
                        key = val.split("'")[1]
                        val = params.get(key, set_params.get(key, {}).get("defaultValue", val))
                    vals[k] = val
                show_definition(m.get("policyDefinitionId", ""), vals, "      ")
        elif def_id:
            show_definition(def_id, params)
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--config", default=str(Path(__file__).resolve().parent / "lab-config.json"))
    ap.add_argument("--location", help="Azure region (default: 'location' in lab-config.json, else eastus2)")
    ap.add_argument("--full", action="store_true", help="really create the AI and container resources (10-15 min)")
    ap.add_argument("--include-free-tiers", action="store_true",
                    help="with --full, also create a free AI Search and a free Document Intelligence resource")
    ap.add_argument("--model", default=":".join(CHAT_MODEL), help="chat model as name:version for --full")
    ap.add_argument("--keep", action="store_true", help="do not delete the test resource group at the end")
    ap.add_argument("--cleanup", action="store_true", help="delete test resource groups left by earlier runs")
    ap.add_argument("--policies", action="store_true",
                    help="list the Azure Policy assignments on the subscription (allowed regions, SKUs, services)")
    a = ap.parse_args()

    path = Path(a.config)
    c = json.loads(path.read_text(encoding="utf-8-sig")) if path.exists() else {}
    exe = find_az()
    if exe and not (shutil.which("az") or shutil.which("az.cmd")):
        os.environ["PATH"] = os.path.dirname(exe) + os.pathsep + os.environ.get("PATH", "")
    if a.cleanup:
        return cleanup_leftovers()
    if a.policies:
        return list_policies()

    loc = a.location or (c.get("location") if is_set(c.get("location")) else "eastus2")
    mode = "full" if a.full else "quick"
    print(f"Test provisioning ({mode} mode) in {loc}. Everything is created in a temporary resource group"
          f" and deleted at the end{' (unless --keep)' if not a.keep else ' -- KEEP is set'}.\n")
    acct = signed_in(c)
    if not acct:
        return 1
    upn = acct["user"]["name"]
    oid = my_object_id()

    check_providers()
    user_tag = "".join(ch for ch in upn.split("@")[0].lower() if ch.isalnum())[:12] or "user"
    rg = f"rg-readiness-{user_tag}-{suffix(4)}"
    ok, out = az("group", "create", "-n", rg, "-l", loc, "--tags", TAG)
    record("azure", "Create resource group", "PASS" if ok else "FAIL", rg if ok else str(out))
    if not ok:
        return finish()

    cognitive: list[str] = []
    try:
        storage_roundtrip(rg, loc, oid, upn)
        validations(rg, loc)
        if a.full:
            name, _, version = a.model.partition(":")
            full_openai(rg, loc, oid, upn, (name, version or CHAT_MODEL[1]), cognitive)
            full_containers(rg, loc)
            if a.include_free_tiers:
                full_free_tiers(rg, loc, cognitive)
    except KeyboardInterrupt:
        print("\nInterrupted.")
    finally:
        if a.keep:
            print(f"\n--keep is set: {rg} was NOT deleted. Remove it later with --cleanup.")
        else:
            delete_group(rg, loc, cognitive, wait=bool(cognitive))
    return finish()


def finish() -> int:
    fails = [r for r in results if r[2] == "FAIL"]
    warns = [r for r in results if r[2] == "WARN"]
    print()
    if fails:
        print(f"{len(fails)} check(s) failed. Send the FAIL lines (never a token or password) to your programme coordinator.")
        return 1
    print("You can create what the labs need." + (f" {len(warns)} warning(s)." if warns else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
