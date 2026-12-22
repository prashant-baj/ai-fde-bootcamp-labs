"""Runs without Azure.  pytest -q"""
from pathlib import Path

from app.rag import NOT_FOUND, ModelAnswer, check_citations
from retrieval.chunking import chunk_document, fixed_size
from retrieval.ingest import build_records
from retrieval.search import Passage, access_filter

DOCS = Path(__file__).resolve().parent.parent / "data" / "docs"


def _p(n, doc="MSA-Acme-2025.md"):
    return Passage(n=n, source_document=doc, section="7.2 Late delivery credit", version="v3", content="...", score=1.0)


def test_chunks_keep_their_heading():
    chunks = chunk_document("# A\nalpha text\n## B\nbeta text")
    assert [c.section for c in chunks] == ["A", "B"]
    assert chunks[1].text.startswith("B\n")


def test_fixed_size_overlaps_and_covers_text():
    text = "Sentence one. " * 300
    parts = fixed_size(text, 500, 100)
    assert len(parts) > 1 and all(len(p) <= 500 for p in parts)


def test_sample_documents_ingest_dry():
    records, problems = build_records(DOCS)
    assert not problems
    assert {r["access_group"] for r in records} == {"acct-acme", "all-agents"}
    assert len({r["id"] for r in records}) == len(records)


def test_access_filter_rejects_injection():
    assert access_filter(["acct-acme", "x' or 1 eq 1"]) == "search.in(access_group, 'acct-acme', ',')"


def test_answer_without_valid_citation_is_withheld():
    res = check_citations(ModelAnswer(found=True, answer="48 hours", citations=[9]), [_p(1)])
    assert res.found is False and res.answer == NOT_FOUND


def test_not_found_is_honest():
    res = check_citations(ModelAnswer(found=False, answer="", citations=[]), [_p(1)])
    assert res.answer == NOT_FOUND


def test_valid_citation_is_mapped():
    res = check_citations(ModelAnswer(found=True, answer="A credit applies.", citations=[1]), [_p(1)])
    assert res.found and res.citations[0].source_document == "MSA-Acme-2025.md"
