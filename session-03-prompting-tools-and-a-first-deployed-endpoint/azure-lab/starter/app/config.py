"""Settings from environment variables.

Keyless by default. AZURE_OPENAI_API_KEY is a temporary fallback for session 3 only,
while the lab accounts wait for their model role: it lives in .env, never in code.
"""
from __future__ import annotations

import os
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

try:  # read .env from the starter folder, so plain `uvicorn app.main:app` works
    from dotenv import load_dotenv

    load_dotenv(ROOT / ".env")
except ImportError:  # python-dotenv not installed: use --env-file or set the variables yourself
    pass


@dataclass(frozen=True)
class Settings:
    openai_endpoint: str = os.getenv("AZURE_OPENAI_ENDPOINT", "")
    chat_deployment: str = os.getenv("AZURE_OPENAI_CHAT_DEPLOYMENT", "")
    # Temporary: remove once the role is assigned. A "<...>" placeholder counts as not set.
    api_key: str = "" if os.getenv("AZURE_OPENAI_API_KEY", "").startswith("<") else os.getenv("AZURE_OPENAI_API_KEY", "")
    api_version: str = os.getenv("AZURE_OPENAI_API_VERSION", "2025-04-01-preview")
    prompt_version: str = os.getenv("PROMPT_VERSION", "v1")
    usage_log_path: str = os.getenv("USAGE_LOG_PATH", str(ROOT / "logs" / "usage.jsonl"))
    status_data_path: str = os.getenv("STATUS_DATA_PATH", str(ROOT / "data" / "shipments.json"))
    max_tool_rounds: int = int(os.getenv("MAX_TOOL_ROUNDS", "3"))


settings = Settings()
