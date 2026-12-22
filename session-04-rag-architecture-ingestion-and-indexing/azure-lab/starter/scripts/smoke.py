"""Smoke test: /health, then every request in smoke.json, against a live URL.

    python scripts/smoke.py https://app-fde-group-a....azurecontainerapps.io

Used by the Smoke stage of azure-pipelines.yml; also runs from a laptop. Exit code 1 if anything fails.
"""
from __future__ import annotations

import json
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def call(url: str, body: dict | None = None, timeout: int = 60) -> tuple[int, str]:
    data = None if body is None else json.dumps(body).encode()
    req = urllib.request.Request(url, data=data, headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return r.status, r.read().decode(errors="replace")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode(errors="replace")


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    base = sys.argv[1].rstrip("/")

    for attempt in range(12):  # a new revision can take a minute to answer
        try:
            status, text = call(f"{base}/health", timeout=15)
            if status == 200:
                print(f"GET /health: ok, prompt {json.loads(text).get('prompt_version', '?')}")
                break
        except Exception as e:  # not up yet
            text = str(e)
        time.sleep(10)
    else:
        print(f"FAIL  /health never answered: {text[:200]}")
        return 1

    failed = 0
    for t in json.loads((ROOT / "smoke.json").read_text(encoding="utf-8")):
        status, text = call(base + t["path"], t.get("body"))
        compact = text.replace(" ", "")
        ok = status == t["expect"] and (not t.get("contains") or t["contains"].replace(" ", "") in compact)
        want = f"status {t['expect']}" + (f" and {t['contains']}" if t.get("contains") else "")
        print(f"{'PASS' if ok else 'FAIL'}  {t.get('name', '')}  {t['path']}: got {status}, expected {want}")
        if not ok:
            failed += 1
            print(f"      the app said: {text[:400]}")
    print("SMOKE PASSED" if not failed else f"SMOKE FAILED: {failed} request(s)")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
