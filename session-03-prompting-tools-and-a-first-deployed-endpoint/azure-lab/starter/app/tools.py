"""Tools the model may ASK for. Code checks every argument and runs the tool.

The model never executes anything. This file is where 'the model proposes,
code disposes' happens: argument validation, permission checks, timeouts and
errors returned as data.
"""
from __future__ import annotations

import json
import re
from functools import lru_cache
from pathlib import Path
from typing import Any

from .config import settings

CONSIGNMENT_RE = re.compile(r"^[0-9]{3,8}$")

TOOL_DEFINITIONS = [
    {
        "type": "function",
        "function": {
            "name": "get_shipment_status",
            "description": (
                "Returns the latest known status of ONE consignment: status, last place seen, "
                "the source system and when it was recorded. Use it whenever the email asks "
                "where a consignment is or when it will arrive. Read-only."
            ),
            "parameters": {
                "type": "object",
                "additionalProperties": False,
                "required": ["consignment_id"],
                "properties": {
                    "consignment_id": {"type": "string", "description": "Digits only, e.g. 4471"},
                },
            },
        },
    }
]


@lru_cache(maxsize=1)
def _shipments() -> dict[str, Any]:
    # Session 3 uses a local sample file as the 'mock API'. Replace with a real
    # read-only call to your case's system in your own repository.
    return json.loads(Path(settings.status_data_path).read_text(encoding="utf-8"))


def get_shipment_status(consignment_id: str, caller_customer_id: str) -> dict[str, Any]:
    if not CONSIGNMENT_RE.match(consignment_id or ""):
        return {"error": "invalid_argument", "detail": "consignment_id must be 3-8 digits"}
    record = _shipments().get(consignment_id)
    if record is None:
        return {"error": "not_found", "consignment_id": consignment_id}
    # Permission check in code: a caller only sees their own consignments.
    if record["customer_id"] != caller_customer_id:
        return {"error": "not_permitted", "consignment_id": consignment_id}
    return {k: v for k, v in record.items() if k != "customer_id"}


def run_tool(name: str, raw_arguments: str, caller_customer_id: str) -> dict[str, Any]:
    try:
        args = json.loads(raw_arguments or "{}")
    except json.JSONDecodeError:
        return {"error": "invalid_json_arguments"}
    if name == "get_shipment_status":
        return get_shipment_status(str(args.get("consignment_id", "")), caller_customer_id)
    return {"error": "unknown_tool", "name": name}
