"""Azure OpenAI client.

Keyless by default: DefaultAzureCredential uses your `az login` sign-in locally, and the
app's managed identity in Azure Container Apps. Same code, no secret anywhere.

Temporary fallback for session 3: if AZURE_OPENAI_API_KEY is set (in .env locally, as a
Container App secret in Azure), the client uses the key instead and warns on every start.
Remove the key as soon as your sign-in has the Cognitive Services OpenAI User role.
"""
from __future__ import annotations

import logging
from functools import lru_cache

from openai import AzureOpenAI

from .config import settings

COGNITIVE_SCOPE = "https://cognitiveservices.azure.com/.default"
log = logging.getLogger("llm")


@lru_cache(maxsize=1)
def get_client() -> AzureOpenAI:
    if not settings.openai_endpoint or not settings.chat_deployment:
        raise RuntimeError("Set AZURE_OPENAI_ENDPOINT and AZURE_OPENAI_CHAT_DEPLOYMENT (see .env.example).")
    if settings.api_key:
        log.warning("Using an API key for Azure OpenAI. Temporary: switch to keyless once the role is assigned.")
        print("WARNING: using an API key for Azure OpenAI (temporary). Remove AZURE_OPENAI_API_KEY once the role is assigned.")
        return AzureOpenAI(
            azure_endpoint=settings.openai_endpoint,
            api_key=settings.api_key,
            api_version=settings.api_version,
        )
    from azure.identity import DefaultAzureCredential, get_bearer_token_provider

    token_provider = get_bearer_token_provider(DefaultAzureCredential(), COGNITIVE_SCOPE)
    return AzureOpenAI(
        azure_endpoint=settings.openai_endpoint,
        azure_ad_token_provider=token_provider,
        api_version=settings.api_version,
    )
