"""Run the golden set and score what you can score automatically.

    python -m eval.run_golden --groups acct-acme,all-agents [--mode hybrid]

Automatic checks (Session 4-5):
  - not-in-docs rows pass only if the system says "not found"
  - other rows pass only if a cited passage comes from the expected source document
Whether the answer text is right is judged by a person now, and by an LLM judge in Session 12.
"""
from __future__ import annotations

import argparse
import csv
from datetime import datetime
from pathlib import Path

from app.rag import answer


def expected_doc(source_passage: str) -> str:
    return source_passage.split("·")[0].strip()


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--golden", default="eval/golden-set.csv")
    ap.add_argument("--groups", required=True, help="comma-separated access groups to ask as")
    ap.add_argument("--mode", default="hybrid", choices=["keyword", "vector", "hybrid"])
    a = ap.parse_args()
    groups = [g.strip() for g in a.groups.split(",") if g.strip()]

    rows = list(csv.DictReader(open(a.golden, encoding="utf-8")))
    out, passed, tokens = [], 0, 0
    for r in rows:
        res = answer(r["question"], groups, mode=a.mode)
        tokens += res.input_tokens + res.output_tokens
        cited = [c.source_document for c in res.citations]
        if r["type"].strip() == "not-in-docs":
            ok = not res.found
        else:
            want = expected_doc(r["source_passage"])
            ok = res.found and any(c.startswith(want) or want.startswith(c.rsplit(".", 1)[0]) for c in cited)
        passed += ok
        out.append({**r, "status": "pass" if ok else "fail", "answer": res.answer, "cited": "; ".join(cited)})
        print(f"{'PASS' if ok else 'FAIL'}  {r['id']}  {r['question'][:70]}")

    Path("eval").mkdir(exist_ok=True)
    path = Path("eval") / f"results-{a.mode}-{datetime.now():%Y%m%d-%H%M}.csv"
    with open(path, "w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(out[0].keys()))
        w.writeheader(); w.writerows(out)
    print(f"\n{passed}/{len(rows)} passed ({a.mode}). Tokens used: {tokens}. Results: {path}")


if __name__ == "__main__":
    main()
