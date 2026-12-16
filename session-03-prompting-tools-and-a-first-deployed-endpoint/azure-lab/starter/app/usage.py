"""One JSON line per model call. In February you cost your solution from this log."""
from __future__ import annotations

import json
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

from .config import settings


def log_call(*, model: str, usage, latency_ms: int, tool_calls: int, valid_output: bool | None,
             request_id: str) -> dict:
    record = {
        "timestamp": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "request_id": request_id,
        "prompt_version": settings.prompt_version,
        "model": model,
        "input_tokens": getattr(usage, "prompt_tokens", None),
        "output_tokens": getattr(usage, "completion_tokens", None),
        "latency_ms": latency_ms,
        "tool_calls": tool_calls,
        "valid_output": valid_output,
    }
    line = json.dumps(record)
    print(line, file=sys.stdout, flush=True)  # stdout reaches Container Apps logs
    try:
        path = Path(settings.usage_log_path)
        path.parent.mkdir(parents=True, exist_ok=True)
        with path.open("a", encoding="utf-8") as f:
            f.write(line + "\n")
    except OSError:
        pass  # the stdout copy is enough in a container
    return record


class Timer:
    def __enter__(self):
        self.start = time.perf_counter()
        return self

    def __exit__(self, *exc):
        self.ms = int((time.perf_counter() - self.start) * 1000)
