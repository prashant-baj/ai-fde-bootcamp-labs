"""Retrieval settings from .env or environment variables. Keyless by default.

The *_KEY values are used only when set: by the deployed app (Container App secrets) and for
Document Intelligence, which has no role yet. Never in code or commits."""
from __future__ import annotations

import os
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

from . import dns_fallback  # noqa: E402  safety net for a stale DNS cache; see the module

dns_fallback.install()

try:  # read .env from the project folder, so `python -m retrieval.ingest` works like the app
    from dotenv import load_dotenv

    load_dotenv(ROOT / ".env")
except ImportError:
    pass


def _secret(name: str) -> str:
    """A "<...>" placeholder counts as not set."""
    v = os.getenv(name, "")
    return "" if v.startswith("<") else v


@dataclass(frozen=True)
class RetrievalSettings:
    openai_endpoint: str = os.getenv("AZURE_OPENAI_ENDPOINT", "")
    chat_deployment: str = os.getenv("AZURE_OPENAI_CHAT_DEPLOYMENT", "")
    embedding_deployment: str = os.getenv("AZURE_OPENAI_EMBEDDING_DEPLOYMENT", "")
    # Leave empty to use the model's default size. text-embedding-3 models accept smaller sizes,
    # which saves index storage (useful on the Free tier).
    embedding_dimensions: int | None = int(os.getenv("EMBEDDING_DIMENSIONS")) if os.getenv("EMBEDDING_DIMENSIONS") else None
    api_version: str = os.getenv("AZURE_OPENAI_API_VERSION", "2025-04-01-preview")
    search_endpoint: str = os.getenv("AZURE_SEARCH_ENDPOINT", "")
    index_name: str = os.getenv("AZURE_SEARCH_INDEX", "group-index")
    doc_intelligence_endpoint: str = os.getenv("DOCUMENT_INTELLIGENCE_ENDPOINT", "")
    openai_key: str = _secret("AZURE_OPENAI_API_KEY")
    search_key: str = _secret("AZURE_SEARCH_KEY")
    doc_intelligence_key: str = _secret("DOCUMENT_INTELLIGENCE_KEY")
    chunk_chars: int = int(os.getenv("CHUNK_CHARS", "1800"))
    chunk_overlap: int = int(os.getenv("CHUNK_OVERLAP", "200"))
    top_k: int = int(os.getenv("TOP_K", "5"))


settings = RetrievalSettings()
