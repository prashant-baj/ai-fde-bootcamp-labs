"""One command to check the whole path to your model, before you run the app.

    python scripts/check_model.py

It reads .env, then checks, in order: the settings, the endpoint's address, your sign-in,
and one small model call. Each failure says what to do next.
"""
from __future__ import annotations

import socket
import sys
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from dotenv import load_dotenv  # noqa: E402

if not (ROOT / ".env").exists():
    sys.exit("FAIL  No .env file. Run scripts\\setup-azure.ps1, or copy .env.example to .env and fill it in.")
load_dotenv(ROOT / ".env", override=True)

from app.config import settings  # noqa: E402  (reads the environment loaded above)


def fail(what: str, todo: str) -> None:
    print(f"FAIL  {what}\n      What to do: {todo}")
    sys.exit(1)


def ok(what: str) -> None:
    print(f"OK    {what}")


# 1. Settings
for name, value in [("AZURE_OPENAI_ENDPOINT", settings.openai_endpoint), ("AZURE_OPENAI_CHAT_DEPLOYMENT", settings.chat_deployment)]:
    if not value or "<" in value or "\\u003c" in value:
        fail(f"{name} is empty or still a placeholder: {value!r}", "put the value printed by setup-azure.ps1 in .env.")
host = urlparse(settings.openai_endpoint).hostname or ""
ok(f"Settings: endpoint {host}, deployment '{settings.chat_deployment}'")
ok("Sign-in mode: " + ("API key from .env (fallback)" if settings.api_key else "keyless, your az login"))

# 2. The endpoint's address
try:
    socket.getaddrinfo(host, 443)
    ok(f"Address found for {host}")
except OSError:
    fail(f"Cannot find the address of {host}",
         "check the endpoint in .env. If it is right, the name may be new: wait 5 minutes and try again, "
         "or run ipconfig /flushdns in a terminal opened with Run as administrator; "
         f"if it still fails, run: nslookup {host} 8.8.8.8  (an answer there means your router's DNS is stale: "
         "wait 15 minutes, restart the router, or use a phone hotspot).")

# 3. Your sign-in (keyless only)
if not settings.api_key:
    try:
        from azure.identity import AzureCliCredential
        AzureCliCredential().get_token("https://cognitiveservices.azure.com/.default")
        ok("Signed in: az login gave a token")
    except Exception as e:  # noqa: BLE001
        msg = str(e)
        if "AADSTS50076" in msg or "multi-factor" in msg.lower():
            fail("Your sign-in needs multi-factor authentication", "az logout, then az login and approve in Microsoft Authenticator.")
        fail(f"No token from az login ({type(e).__name__})", "run az login, choose the lab subscription, then try again.")

# 4. One small model call
from openai import APIConnectionError, AuthenticationError, NotFoundError, PermissionDeniedError  # noqa: E402

from app.llm import get_client  # noqa: E402

try:
    r = get_client().chat.completions.create(
        model=settings.chat_deployment,
        messages=[{"role": "user", "content": "Reply with the single word OK."}],
    )
except NotFoundError:
    fail(f"Deployment '{settings.chat_deployment}' not found on this resource",
         "check AZURE_OPENAI_CHAT_DEPLOYMENT in .env. If you just created it, wait 3 minutes and try again.")
except (AuthenticationError, PermissionDeniedError) as e:
    if settings.api_key:
        fail(f"The API key was refused ({e.status_code})", "copy the key again, or delete the key line to use keyless sign-in.")
    fail(f"Your sign-in may not call this model ({e.status_code})",
         "your lab user needs the Cognitive Services OpenAI User role. Run az logout and az login; "
         "if it still fails, tell your programme coordinator.")
except APIConnectionError as e:
    fail(f"Could not connect to the model ({type(e.__cause__).__name__ if e.__cause__ else 'network'})",
         "check your network; try a phone hotspot.")

answer = (r.choices[0].message.content or "").strip()
u = r.usage
ok(f"Model answered: {answer!r} ({u.prompt_tokens} tokens in, {u.completion_tokens} out)")
print("\nPASS  Your model works. Next: run the app (uvicorn) and call it with scripts\\try.py.")
