"""Look inside your index: what ingestion actually stored in Azure AI Search.

    python -m retrieval.inspect_index                                   # index, fields, chunks per document
    python -m retrieval.inspect_index --chunk MSA-Acme-2025.md 2         # one chunk: labels, text, its vector
    python -m retrieval.inspect_index --ask "credit for a late delivery?" --groups acct-acme,all-agents

Read-only: it changes nothing in the index. Keyless, with your az login, like the rest of retrieval/.
"""
from __future__ import annotations

import argparse
import math

from .clients import index_client, search_client
from .ingest import chunk_id
from .search import access_filter, hybrid_search
from .settings import settings


def _mb(n: int | None) -> str:
    return "?" if n is None else f"{n / 1024 / 1024:.2f} MB"


def show_index() -> None:
    name = settings.index_name
    idx = index_client().get_index(name)
    stats = index_client().get_index_statistics(name)
    print(f"\n== Index {name} on {settings.search_endpoint}")
    print(f"   documents (chunks): {stats.get('document_count')}   storage: {_mb(stats.get('storage_size'))}"
          f"   of which vectors: {_mb(stats.get('vector_index_size'))}")

    print("\n== Fields: what each one is for")
    print(f"   {'field':18} {'type':28} {'key':4} {'search':7} {'filter':7} {'facet':6} {'return':7} dims")
    for f in idx.fields:
        flag = lambda v: "yes" if v else ""  # noqa: E731
        t = str(f.type).replace("SearchFieldDataType.", "Edm.").replace("Edm.STRING", "Edm.String")
        print(f"   {f.name:18} {t:28} {flag(f.key):4} {flag(f.searchable):7} {flag(f.filterable):7}"
              f" {flag(f.facetable):6} {flag(not f.hidden):7} {f.vector_search_dimensions or ''}")

    vs = idx.vector_search
    if vs and vs.algorithms:
        a = vs.algorithms[0]
        p = getattr(a, "parameters", None)
        extra = ""
        if p is not None:
            extra = f"  m={p.m}  efConstruction={p.ef_construction}  efSearch={p.ef_search}  metric={p.metric}"
        print(f"\n== Vector search: {a.kind}{extra}")
        print("   HNSW is a graph of nearest neighbours: approximate, fast, and built when documents are uploaded.")

    res = search_client().search(search_text="*", facets=["source_document,count:100"], top=0)
    facets = res.get_facets() or {}
    print("\n== Chunks per document")
    for f in facets.get("source_document", []):
        print(f"   {f['count']:4}  {f['value']}")


def show_chunk(source: str, i: int) -> None:
    key = chunk_id(source, i)
    doc = search_client().get_document(key=key)
    vec = doc.pop("content_vector", None)
    print(f"\n== Chunk {i} of {source}   (id {key})")
    for k in ("source_document", "section", "version", "effective_date", "document_type", "owner", "access_group"):
        print(f"   {k:16} {doc.get(k)}")
    print("\n   content:")
    for line in str(doc.get("content", "")).splitlines()[:12]:
        print(f"     {line}")
    if vec:
        norm = math.sqrt(sum(x * x for x in vec))
        head = ", ".join(f"{x:.4f}" for x in vec[:8])
        print(f"\n   content_vector: {len(vec)} numbers, length {norm:.3f}")
        print(f"     [{head}, ... {len(vec) - 8} more]")
        print("   Same model, same space: your question becomes 512 numbers too, and search looks for the nearest.")
    else:
        print("\n   content_vector is not returned (the field is hidden).")


def show_ask(question: str, groups: list[str]) -> None:
    print(f"\n== \"{question}\"")
    print(f"   filter applied by Azure AI Search before ranking: {access_filter(groups)}")
    for p in hybrid_search(question, groups, top=4):
        print(f"   [{p.n}] {p.score:.4f}  {p.source_document} · {p.section} · {p.version}")
    print("   Try the same question with only the wider group (e.g. --groups all-agents): restricted chunks never appear.")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--chunk", nargs=2, metavar=("SOURCE", "N"), help="show one chunk, e.g. MSA-Acme-2025.md 2")
    ap.add_argument("--ask", metavar="QUESTION", help="run one filtered hybrid search and list what came back")
    ap.add_argument("--groups", default="all-agents", help="comma-separated access groups for --ask")
    a = ap.parse_args()
    if a.chunk:
        show_chunk(a.chunk[0], int(a.chunk[1]))
    elif a.ask:
        show_ask(a.ask, [g.strip() for g in a.groups.split(",") if g.strip()])
    else:
        show_index()


if __name__ == "__main__":
    main()
