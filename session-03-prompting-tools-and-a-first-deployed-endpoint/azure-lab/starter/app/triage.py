"""The triage flow: prompt + fenced email -> optional tool calls -> validated structured output.

Read this file top to bottom before you change it. The order of checks is the design.
"""
from __future__ import annotations

import json
import re
import uuid
from pathlib import Path

from pydantic import ValidationError

from . import llm
from .config import ROOT, settings
from .schema import TRIAGE_JSON_SCHEMA, Category, Confidence, Triage
from .tools import TOOL_DEFINITIONS, run_tool
from .usage import Timer, log_call

# A control written in code as well as in the prompt: belt and braces.
CLAIM_WORDS = re.compile(r"\b(damage[d]?|crushed|broken|lost|missing|claim|compensation)\b", re.I)


def load_prompt(version: str | None = None) -> str:
    v = version or settings.prompt_version
    return (ROOT / "prompts" / f"{v}.md").read_text(encoding="utf-8")


def fence(email_text: str) -> str:
    # Strip anything that looks like our own fence so the email cannot close it early.
    cleaned = email_text.replace("<email>", "").replace("</email>", "")
    return f"<email>\n{cleaned}\n</email>"


def _fallback(reason: str) -> Triage:
    return Triage(category=Category.OTHER, needs_human=True, reasons=[reason], confidence=Confidence.low,
                  consignment_id=None, status_summary=None,
                  draft_reply="Thank you for your message. A member of our team will reply shortly.")


def triage(email_text: str, customer_id: str) -> tuple[Triage, list[dict]]:
    client = llm.get_client()
    request_id = uuid.uuid4().hex[:12]
    usage_records: list[dict] = []
    messages = [
        {"role": "system", "content": load_prompt()},
        {"role": "user", "content": fence(email_text)},
    ]

    for _round in range(settings.max_tool_rounds + 1):
        with Timer() as t:
            resp = client.chat.completions.create(
                model=settings.chat_deployment,
                messages=messages,
                tools=TOOL_DEFINITIONS,
                response_format={"type": "json_schema", "json_schema": TRIAGE_JSON_SCHEMA},
            )
        msg = resp.choices[0].message
        tool_calls = msg.tool_calls or []

        if tool_calls:
            usage_records.append(log_call(model=settings.chat_deployment, usage=resp.usage, latency_ms=t.ms,
                                          tool_calls=len(tool_calls), valid_output=None, request_id=request_id))
            messages.append({"role": "assistant", "content": msg.content,
                             "tool_calls": [tc.model_dump() if hasattr(tc, "model_dump") else tc for tc in tool_calls]})
            for tc in tool_calls:
                # The model asked. Code decides, checks and runs.
                result = run_tool(tc.function.name, tc.function.arguments, customer_id)
                messages.append({"role": "tool", "tool_call_id": tc.id, "content": json.dumps(result)})
            continue

        # Final answer: validate it in code.
        try:
            result = Triage.model_validate_json(msg.content or "")
            valid = True
        except ValidationError:
            result, valid = None, False
        usage_records.append(log_call(model=settings.chat_deployment, usage=resp.usage, latency_ms=t.ms,
                                      tool_calls=0, valid_output=valid, request_id=request_id))
        if result is None:
            if _round < settings.max_tool_rounds:
                messages.append({"role": "user", "content": "Your last reply did not match the schema. Reply again with valid JSON only."})
                continue
            return _fallback("Output failed validation twice; routed to a person."), usage_records

        # Code-level control: anything that looks like a claim goes to a person.
        if CLAIM_WORDS.search(email_text) and not result.needs_human:
            result.needs_human = True
            result.reasons.append("Code control: claim-related words found; routed to a person.")
        return result, usage_records

    return _fallback("Too many tool rounds; routed to a person."), usage_records
