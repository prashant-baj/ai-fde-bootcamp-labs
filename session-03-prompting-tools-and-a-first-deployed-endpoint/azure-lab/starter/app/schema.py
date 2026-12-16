"""The output contract. The model is held to TRIAGE_JSON_SCHEMA (strict mode);
code still validates with the Pydantic model, because a valid shape can hold a wrong answer."""
from __future__ import annotations

from enum import Enum
from typing import Optional

from pydantic import BaseModel, Field


class Category(str, Enum):
    STATUS = "STATUS"
    CLAIM = "CLAIM"
    DOCUMENT = "DOCUMENT"
    BILLING = "BILLING"
    OTHER = "OTHER"


class Confidence(str, Enum):
    low = "low"
    medium = "medium"
    high = "high"


class Triage(BaseModel):
    category: Category
    needs_human: bool
    reasons: list[str] = Field(min_length=1)
    confidence: Confidence
    consignment_id: Optional[str]
    status_summary: Optional[str]
    draft_reply: str


# Strict-mode JSON schema: every property required, no extras, nullables as type unions.
TRIAGE_JSON_SCHEMA = {
    "name": "triage_v1",
    "strict": True,
    "schema": {
        "type": "object",
        "additionalProperties": False,
        "required": ["category", "needs_human", "reasons", "confidence",
                     "consignment_id", "status_summary", "draft_reply"],
        "properties": {
            "category": {"type": "string", "enum": [c.value for c in Category]},
            "needs_human": {"type": "boolean"},
            "reasons": {"type": "array", "items": {"type": "string"}},
            "confidence": {"type": "string", "enum": [c.value for c in Confidence]},
            "consignment_id": {"type": ["string", "null"]},
            "status_summary": {"type": ["string", "null"]},
            "draft_reply": {"type": "string"},
        },
    },
}
