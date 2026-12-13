"""Step 3 of 3: test access to every Azure capability the labs use.

Run after step 2 (you are signed in with your vLabs lab account):

    python -m venv .venv
    .venv\\Scripts\\activate            (Windows)   or   source .venv/bin/activate
    pip install -r readiness/requirements.txt
    python readiness/3-check-azure-access.py
    python readiness/3-check-azure-access.py --only devops,search      # re-test some areas
    python readiness/3-check-azure-access.py --write-tests             # also prove create rights

Settings come from readiness/lab-config.json. Any value left as <...> is skipped.
Every check is keyless (your az login). No key or token is read, stored or printed.
"""
from __future__ import annotations

import argparse
import io
import json
import logging
import os
import shutil
import subprocess
import sys
import uuid
from pathlib import Path

COGNITIVE_SCOPE = "https://cognitiveservices.azure.com/.default"
logging.getLogger("azure").setLevel(logging.CRITICAL)  # keep the report readable
results: list[tuple[str, str, str, str]] = []  # (area, check, status, detail)


def record(area: str, check: str, status: str, detail: str = "") -> None:
    results.append((area, check, status, detail))
    print(f"  {status:<4}  {area:<10} {check:<34} {detail}", flush=True)


def is_set(v) -> bool:
    return bool(v) and "<" not in str(v)


def find_az() -> str | None:
    exe = shutil.which("az") or shutil.which("az.cmd")
    if exe:
        return exe
    # VS Code terminals keep the PATH from when VS Code started; look in the standard places too.
    for base in (os.getenv("ProgramFiles"), os.getenv("ProgramFiles(x86)"),
                 os.path.join(os.getenv("LOCALAPPDATA", ""), "Programs")):
        if base:
            cand = os.path.join(base, "Microsoft SDKs", "Azure", "CLI2", "wbin", "az.cmd")
            if os.path.exists(cand):
                return cand
    return None


def az(*args: str, timeout: int = 120) -> tuple[bool, object]:
    exe = find_az()
    if not exe:
        return False, "Azure CLI not found. If 'az' works in another terminal, close ALL VS Code windows and reopen VS Code."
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
        msg = (p.stderr or p.stdout).strip().splitlines()
        return False, (msg[-1] if msg else f"exit code {p.returncode}")[:160]
    try:
        return True, json.loads(p.stdout) if p.stdout.strip() else {}
    except json.JSONDecodeError:
        return True, p.stdout.strip()


def short(e: Exception) -> str:
    text = str(e).strip().splitlines()
    return f"{type(e).__name__}: {text[0][:140] if text else ''}"


# --- Checks ----------------------------------------------------------------
def check_signin(c: dict) -> bool:
    ok, acct = az("account", "show")
    if not ok:
        record("sign-in", "Azure CLI signed in", "FAIL", "Run step 2 (2-azure-login).")
        return False
    user = acct.get("user", {}).get("name", "?")
    record("sign-in", "Azure CLI signed in", "PASS", user)
    if is_set(c.get("subscription_id")):
        same = acct.get("id") == c["subscription_id"]
        record("sign-in", "Lab subscription selected", "PASS" if same else "FAIL",
               acct.get("name", "") if same else "Run step 2 again: wrong subscription selected.")
    if is_set(c.get("lab_username")):
        same_user = user.lower() == c["lab_username"].lower()
        record("sign-in", "Signed in as the lab user", "PASS" if same_user else "FAIL",
               "" if same_user else f"Expected {c['lab_username']}. Run 'az logout' and repeat step 2.")
    elif is_set(c.get("expected_user_domain")):
        lab = user.lower().endswith("@" + c["expected_user_domain"].lower())
        record("sign-in", "Signed in with the lab account", "PASS" if lab else "FAIL",
               "" if lab else "This looks like a work account. Run 'az logout' and repeat step 2.")
    return True


def check_resource_group(c: dict) -> None:
    if not is_set(c.get("resource_group")):
        return record("azure", "Resource group", "SKIP", "resource_group not set")
    ok, rg = az("group", "show", "--name", c["resource_group"])
    record("azure", "Resource group readable", "PASS" if ok else "FAIL",
           rg.get("location", "") if ok else str(rg))


def check_models(c: dict) -> None:
    if not is_set(c.get("openai_endpoint")):
        return record("models", "Foundry / Azure OpenAI", "SKIP", "openai_endpoint not set")
    from azure.identity import AzureCliCredential, get_bearer_token_provider
    from openai import AzureOpenAI

    client = AzureOpenAI(azure_endpoint=c["openai_endpoint"], api_version=c.get("api_version") or "2024-10-21",
                         azure_ad_token_provider=get_bearer_token_provider(AzureCliCredential(), COGNITIVE_SCOPE))
    if is_set(c.get("chat_deployment")):
        try:
            r = client.chat.completions.create(model=c["chat_deployment"], max_tokens=5,
                                               messages=[{"role": "user", "content": "Reply with: ready"}])
            record("models", "Chat model call (keyless)", "PASS",
                   f"{r.usage.prompt_tokens} in / {r.usage.completion_tokens} out tokens")
        except Exception as e:  # noqa: BLE001
            record("models", "Chat model call (keyless)", "FAIL", short(e))
        try:
            schema = {"name": "probe", "strict": True, "schema": {"type": "object", "additionalProperties": False,
                      "required": ["ok"], "properties": {"ok": {"type": "boolean"}}}}
            tool = [{"type": "function", "function": {"name": "noop", "description": "unused",
                     "parameters": {"type": "object", "properties": {}}}}]
            r = client.chat.completions.create(model=c["chat_deployment"], max_tokens=20, tools=tool,
                                               response_format={"type": "json_schema", "json_schema": schema},
                                               messages=[{"role": "user", "content": "Return ok true."}])
            json.loads(r.choices[0].message.content or "{}")
            record("models", "Structured output + tools", "PASS", "needed from session 3")
        except Exception as e:  # noqa: BLE001
            record("models", "Structured output + tools", "FAIL", "Model or API version lacks support: " + short(e))
    else:
        record("models", "Chat model call", "SKIP", "chat_deployment not set")
    if is_set(c.get("embedding_deployment")):
        try:
            r = client.embeddings.create(model=c["embedding_deployment"], input=["readiness"])
            record("models", "Embedding model call", "PASS", f"{len(r.data[0].embedding)} dimensions")
        except Exception as e:  # noqa: BLE001
            record("models", "Embedding model call", "FAIL", short(e))
    else:
        record("models", "Embedding model call", "SKIP", "embedding_deployment not set (needed from session 4)")


def check_search(c: dict, write: bool) -> None:
    if not is_set(c.get("search_endpoint")):
        return record("search", "Azure AI Search", "SKIP", "search_endpoint not set")
    from azure.identity import AzureCliCredential
    from azure.search.documents.indexes import SearchIndexClient

    ic = SearchIndexClient(c["search_endpoint"], AzureCliCredential())
    try:
        names = list(ic.list_index_names())
        record("search", "List indexes (keyless)", "PASS", f"{len(names)} index(es)")
    except Exception as e:  # noqa: BLE001
        return record("search", "List indexes (keyless)", "FAIL",
                      "Needs a Search role and role-based access enabled: " + short(e))
    if write:
        from azure.search.documents.indexes.models import SearchFieldDataType, SearchIndex, SimpleField

        name = f"readiness-{uuid.uuid4().hex[:8]}"
        try:
            ic.create_index(SearchIndex(name=name, fields=[SimpleField(name="id", type=SearchFieldDataType.String, key=True)]))
            ic.delete_index(name)
            record("search", "Create and delete an index", "PASS", "you can build your own index")
        except Exception as e:  # noqa: BLE001
            record("search", "Create and delete an index", "FAIL", short(e))


def check_document_intelligence(c: dict) -> None:
    if not is_set(c.get("document_intelligence_endpoint")):
        return record("docs", "Document Intelligence", "SKIP", "document_intelligence_endpoint not set")
    try:
        from azure.ai.documentintelligence import DocumentIntelligenceClient
        from azure.identity import AzureCliCredential
        from pypdf import PdfWriter

        buf = io.BytesIO()
        w = PdfWriter(); w.add_blank_page(width=200, height=200); w.write(buf)
        client = DocumentIntelligenceClient(c["document_intelligence_endpoint"], AzureCliCredential())
        client.begin_analyze_document("prebuilt-read", body=io.BytesIO(buf.getvalue())).result()
        record("docs", "Analyse a document (keyless)", "PASS", "prebuilt-read")
    except Exception as e:  # noqa: BLE001
        record("docs", "Analyse a document (keyless)", "FAIL", short(e))


def check_storage(c: dict) -> None:
    if not (is_set(c.get("storage_account")) and is_set(c.get("storage_container"))):
        return record("storage", "Case documents in Blob Storage", "SKIP", "storage_account/container not set")
    try:
        from azure.identity import AzureCliCredential
        from azure.storage.blob import BlobServiceClient

        svc = BlobServiceClient(f"https://{c['storage_account']}.blob.core.windows.net", AzureCliCredential())
        blobs = list(svc.get_container_client(c["storage_container"]).list_blobs(results_per_page=50))
        record("storage", "List case documents (keyless)", "PASS", f"{len(blobs)} file(s)")
    except Exception as e:  # noqa: BLE001
        record("storage", "List case documents (keyless)", "FAIL", "Needs Storage Blob Data Reader: " + short(e))


def check_containers(c: dict) -> None:
    if is_set(c.get("acr_name")):
        ok, out = az("acr", "show", "--name", c["acr_name"])
        record("deploy", "Container registry readable", "PASS" if ok else "FAIL", out.get("loginServer", "") if ok else str(out))
    else:
        record("deploy", "Container registry", "SKIP", "acr_name not set")
    if is_set(c.get("container_app")) and is_set(c.get("resource_group")):
        ok, app = az("containerapp", "show", "--name", c["container_app"], "--resource-group", c["resource_group"])
        if not ok:
            return record("deploy", "Container App readable", "FAIL", str(app))
        props = app.get("properties", {})
        fqdn = (props.get("configuration") or {}).get("ingress", {}).get("fqdn", "")
        record("deploy", "Container App readable", "PASS", f"{props.get('provisioningState', '')} {fqdn}")
        ident = (app.get("identity") or {}).get("type", "None")
        record("deploy", "Container App has an identity", "PASS" if ident != "None" else "FAIL",
               ident if ident != "None" else "The app cannot reach models keyless. Tell your programme coordinator.")
    else:
        record("deploy", "Container App", "SKIP", "container_app or resource_group not set")


def check_devops(c: dict) -> None:
    org, project = c.get("devops_org_url"), c.get("devops_project")
    if not (is_set(org) and is_set(project)):
        return record("devops", "Azure DevOps", "SKIP", "devops_org_url/project not set")
    ok, ext = az("extension", "show", "--name", "azure-devops")
    if not ok:
        return record("devops", "az devops extension", "FAIL", "Run: az extension add --name azure-devops")
    base = ["--organization", org]
    ok, p = az("devops", "project", "show", "--project", project, *base)
    record("devops", "Project visible", "PASS" if ok else "FAIL",
           p.get("name", "") if ok else "Not a project member, or not signed in with the lab account: " + str(p))
    if not ok:
        return
    if is_set(c.get("devops_repo")):
        ok, r = az("repos", "show", "--repository", c["devops_repo"], "--project", project, *base)
        record("devops", "Group repository visible", "PASS" if ok else "FAIL",
               r.get("remoteUrl", "") if ok else str(r))
    if is_set(c.get("devops_pipeline")):
        ok, pl = az("pipelines", "show", "--name", c["devops_pipeline"], "--project", project, *base)
        record("devops", "Group pipeline visible", "PASS" if ok else "FAIL",
               f"id {pl.get('id')}" if ok else str(pl))
    ok, sc = az("devops", "service-endpoint", "list", "--project", project, *base)
    if ok:
        record("devops", "Service connections visible", "PASS" if sc else "WARN",
               f"{len(sc)} found" if sc else "None visible yet: ask your programme coordinator")
    else:
        record("devops", "Service connections visible", "WARN", "Not visible to you (fine if the programme coordinator manages them)")


AREAS = {"signin", "azure", "models", "search", "docs", "storage", "deploy", "devops"}


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--config", default=str(Path(__file__).resolve().parent / "lab-config.json"))
    ap.add_argument("--only", help="comma-separated areas: " + ",".join(sorted(AREAS)))
    ap.add_argument("--write-tests", action="store_true", help="also create and delete a test search index")
    a = ap.parse_args()

    path = Path(a.config)
    if not path.exists():
        print(f"Missing {path}. Run step 2 (2-azure-login) first: it creates this file. Then fill the remaining values from your vLabs lab details.")
        return 1
    c = json.loads(path.read_text(encoding="utf-8-sig"))  # tolerate the BOM Windows PowerShell writes
    only = set(a.only.split(",")) if a.only else AREAS

    exe = find_az()
    if exe and not (shutil.which("az") or shutil.which("az.cmd")):
        # Make the CLI visible to this process, including AzureCliCredential, which calls 'az' itself.
        os.environ["PATH"] = os.path.dirname(exe) + os.pathsep + os.environ.get("PATH", "")
        print("Note: Azure CLI is installed but not on this terminal's PATH. Using it for this run;"
              " close ALL VS Code windows and reopen VS Code to fix it permanently.\n")
    print("Testing Azure access with your current sign-in. Nothing is changed unless --write-tests is set.\n")
    if not check_signin(c):
        return 1
    if "azure" in only: check_resource_group(c)
    if "models" in only: check_models(c)
    if "search" in only: check_search(c, a.write_tests)
    if "docs" in only: check_document_intelligence(c)
    if "storage" in only: check_storage(c)
    if "deploy" in only: check_containers(c)
    if "devops" in only: check_devops(c)

    fails = [r for r in results if r[2] == "FAIL"]
    warns = [r for r in results if r[2] == "WARN"]
    print()
    if fails:
        print(f"{len(fails)} check(s) failed. Send the FAIL lines (never a token or password) to your programme coordinator.")
        return 1
    print("Azure access ready." + (f" {len(warns)} warning(s)." if warns else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
