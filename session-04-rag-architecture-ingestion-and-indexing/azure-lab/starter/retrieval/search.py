"""Hybrid search with security trimming. The filter runs before the prompt is built:
a passage the caller may not open never reaches the model."""
from __future__ import annotations

import re
from dataclasses import dataclass

from azure.search.documents.models import VectorizedQuery

from .clients import embed, search_client
from .settings import settings

SAFE_GROUP = re.compile(r"^[A-Za-z0-9_\-]{1,64}$")


@dataclass
class Passage:
    n: int
    source_document: str
    section: str
    version: str
    content: str
    score: float


def access_filter(groups: list[str]) -> str:
    safe = [g for g in groups if SAFE_GROUP.match(g)]
    if not safe:
        raise ValueError("caller has no valid access groups")
    return "search.in(access_group, '{}', ',')".format(",".join(safe))


def hybrid_search(question: str, groups: list[str], top: int | None = None, mode: str = "hybrid") -> list[Passage]:
    """mode: 'keyword', 'vector' or 'hybrid'. Session 5 compares them on your golden set."""
    k = top or settings.top_k
    kwargs = {"filter": access_filter(groups), "top": k,
              "select": ["source_document", "section", "version", "content"]}
    if mode in ("vector", "hybrid"):
        vec, _ = embed([question])
        kwargs["vector_queries"] = [VectorizedQuery(vector=vec[0], k_nearest_neighbors=k, fields="content_vector")]
    text = question if mode in ("keyword", "hybrid") else None
    results = search_client().search(search_text=text, **kwargs)
    return [Passage(n=i + 1, source_document=r["source_document"], section=r["section"], version=r.get("version", ""),
                    content=r["content"], score=r["@search.score"]) for i, r in enumerate(results)]
