"""Chunking rules. By structure first (headings), fixed size with overlap as the fallback.

Every chunk keeps the heading it sits under: a clause without its heading is lost.
"""
from __future__ import annotations

import re
from dataclasses import dataclass

HEADING = re.compile(r"^(#{1,4})\s+(.+?)\s*$", re.M)


@dataclass
class Chunk:
    section: str
    text: str


def split_by_headings(markdown: str) -> list[tuple[str, str]]:
    """Returns (heading, body) pairs. Text before the first heading gets 'Preamble'."""
    parts: list[tuple[str, str]] = []
    matches = list(HEADING.finditer(markdown))
    if not matches:
        return [("Document", markdown.strip())] if markdown.strip() else []
    if matches[0].start() > 0 and markdown[: matches[0].start()].strip():
        parts.append(("Preamble", markdown[: matches[0].start()].strip()))
    for i, m in enumerate(matches):
        end = matches[i + 1].start() if i + 1 < len(matches) else len(markdown)
        body = markdown[m.end():end].strip()
        if body:
            parts.append((m.group(2).strip(), body))
    return parts


def fixed_size(text: str, size: int, overlap: int) -> list[str]:
    if len(text) <= size:
        return [text]
    out, start = [], 0
    while start < len(text):
        end = min(len(text), start + size)
        # Prefer to end on a sentence or line break near the limit.
        cut = max(text.rfind(". ", start, end), text.rfind("\n", start, end))
        if cut > start + size // 2 and end < len(text):
            end = cut + 1
        out.append(text[start:end].strip())
        if end >= len(text):
            break
        start = max(end - overlap, start + 1)
    return [c for c in out if c]


def chunk_document(markdown: str, size: int = 1800, overlap: int = 200) -> list[Chunk]:
    chunks: list[Chunk] = []
    for heading, body in split_by_headings(markdown):
        for piece in fixed_size(body, size, overlap):
            chunks.append(Chunk(section=heading, text=f"{heading}\n{piece}"))
    return chunks
