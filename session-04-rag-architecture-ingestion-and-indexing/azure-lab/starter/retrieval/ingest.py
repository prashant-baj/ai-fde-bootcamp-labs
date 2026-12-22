"""Ingest a folder of documents into your Azure AI Search index.

    python -m retrieval.ingest --source data/docs --recreate
    python -m retrieval.ingest --source data/docs --dry-run      # parse and chunk only, no Azure

Metadata for each file comes from <source>/metadata.json (one entry per file name).
Re-running is safe: the same chunk always gets the same id, so documents are overwritten.
Record the exact command in checkpoint.md: it is how you rebuild the index from scratch.
"""
from __future__ import annotations

import argparse
import base64
import json
import time
from datetime import datetime, timezone
from pathlib import Path

from .chunking import chunk_document
from .parsing import parse_file
from .settings import settings

REQUIRED_META = ["version", "effective_date", "document_type", "owner", "access_group"]


def chunk_id(source: str, i: int) -> str:
    return base64.urlsafe_b64encode(f"{source}#{i}".encode()).decode().rstrip("=")


def load_metadata(source_dir: Path) -> dict:
    meta_path = source_dir / "metadata.json"
    if not meta_path.exists():
        raise SystemExit(f"Missing {meta_path}. Every document needs version, owner and access_group.")
    return json.loads(meta_path.read_text(encoding="utf-8"))


def build_records(source_dir: Path) -> tuple[list[dict], list[str]]:
    meta = load_metadata(source_dir)
    records, problems = [], []
    for path in sorted(p for p in source_dir.iterdir() if p.is_file() and p.name != "metadata.json"):
        m = meta.get(path.name)
        if m is None or any(k not in m for k in REQUIRED_META):
            problems.append(f"{path.name}: missing metadata ({', '.join(REQUIRED_META)})")
            continue
        try:
            text = parse_file(path)
        except Exception as e:  # noqa: BLE001
            problems.append(f"{path.name}: {e}")
            continue
        for i, ch in enumerate(chunk_document(text, settings.chunk_chars, settings.chunk_overlap)):
            records.append({"id": chunk_id(path.name, i), "content": ch.text, "section": ch.section,
                            "source_document": path.name, **{k: str(m[k]) for k in REQUIRED_META}})
    return records, problems


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--source", default="data/docs")
    ap.add_argument("--recreate", action="store_true", help="delete and recreate the index first")
    ap.add_argument("--dry-run", action="store_true", help="parse and chunk only; print a sample")
    ap.add_argument("--batch", type=int, default=16)
    a = ap.parse_args()

    started = time.perf_counter()
    records, problems = build_records(Path(a.source))
    print(f"{len(records)} chunks from {len({r['source_document'] for r in records})} documents")
    for p in problems:
        print("  PROBLEM", p)
    if a.dry_run:
        for r in records[:3]:
            print("-" * 60, f"\n{r['source_document']} · {r['section']}\n{r['content'][:400]}")
        return

    from azure.core.exceptions import ResourceNotFoundError

    from .clients import embed, index_client, search_client
    from .index_schema import build_index

    vectors_probe, _ = embed(["dimension probe"])
    dims = len(vectors_probe[0])
    ic = index_client()
    if a.recreate:
        try:
            ic.delete_index(settings.index_name)
        except ResourceNotFoundError:
            pass
    ic.create_or_update_index(build_index(settings.index_name, dims))

    tokens, sc = 0, search_client()
    for start in range(0, len(records), a.batch):
        batch = records[start:start + a.batch]
        vecs, used = embed([r["content"] for r in batch])
        tokens += used
        for r, v in zip(batch, vecs):
            r["content_vector"] = v
        results = sc.upload_documents(batch)
        failed = [x.key for x in results if not x.succeeded]
        if failed:
            print("  FAILED", failed)

    run = {"timestamp": datetime.now(timezone.utc).isoformat(timespec="seconds"), "index": settings.index_name,
           "documents": len({r['source_document'] for r in records}), "chunks": len(records),
           "embedding_tokens": tokens, "dimensions": dims, "failures": problems,
           "run_seconds": round(time.perf_counter() - started, 1)}
    Path("logs").mkdir(exist_ok=True)
    with open("logs/ingestion.jsonl", "a", encoding="utf-8") as f:
        f.write(json.dumps(run) + "\n")
    print(json.dumps(run, indent=2))


if __name__ == "__main__":
    main()
