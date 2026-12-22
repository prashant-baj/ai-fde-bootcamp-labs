"""Clients for Azure OpenAI and Azure AI Search. Keyless by default.

On the laptop: keyless for the model and search, with your az login (azure-up writes no keys).
In the deployed app: AZURE_OPENAI_API_KEY and AZURE_SEARCH_KEY, set by the pipeline as Container
App secrets, because the app has no az login and lab accounts cannot give it a role.
Document Intelligence uses its key from .env: there is no role for it yet. Never commit keys.
"""
from __future__ import annotations

from functools import lru_cache

from azure.core.credentials import AzureKeyCredential
from azure.identity import DefaultAzureCredential, get_bearer_token_provider
from azure.search.documents import SearchClient
from azure.search.documents.indexes import SearchIndexClient
from openai import AzureOpenAI

from .settings import settings

COGNITIVE_SCOPE = "https://cognitiveservices.azure.com/.default"


@lru_cache(maxsize=1)
def credential():
    return DefaultAzureCredential()


def _search_credential():
    return AzureKeyCredential(settings.search_key) if settings.search_key else credential()


def doc_intelligence_credential():
    return AzureKeyCredential(settings.doc_intelligence_key) if settings.doc_intelligence_key else credential()


@lru_cache(maxsize=1)
def openai_client() -> AzureOpenAI:
    if not settings.openai_endpoint:
        raise RuntimeError("Set AZURE_OPENAI_ENDPOINT.")
    if settings.openai_key:
        return AzureOpenAI(azure_endpoint=settings.openai_endpoint, api_key=settings.openai_key,
                           api_version=settings.api_version)
    return AzureOpenAI(azure_endpoint=settings.openai_endpoint,
                       azure_ad_token_provider=get_bearer_token_provider(credential(), COGNITIVE_SCOPE),
                       api_version=settings.api_version)


def index_client() -> SearchIndexClient:
    if not settings.search_endpoint:
        raise RuntimeError("Set AZURE_SEARCH_ENDPOINT.")
    return SearchIndexClient(settings.search_endpoint, _search_credential())


def search_client() -> SearchClient:
    if not settings.search_endpoint:
        raise RuntimeError("Set AZURE_SEARCH_ENDPOINT.")
    return SearchClient(settings.search_endpoint, settings.index_name, _search_credential())


def embed(texts: list[str]) -> tuple[list[list[float]], int]:
    """Returns vectors and the tokens used (for the ingestion cost log)."""
    kwargs = {"model": settings.embedding_deployment, "input": texts}
    if settings.embedding_dimensions:
        kwargs["dimensions"] = settings.embedding_dimensions
    r = openai_client().embeddings.create(**kwargs)
    return [d.embedding for d in r.data], getattr(r.usage, "total_tokens", 0)
