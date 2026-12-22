"""The search tool: the caller's access comes from code, never from the model. Runs without Azure."""
import json

import pytest

from app import search_tool
from retrieval.search import Passage


def _fake_search(seen):
    def fake(query, groups, top=None, mode="hybrid"):
        seen.append(groups)
        return [Passage(n=1, source_document="MSA-Acme-2025.md", section="7.2 Late delivery credit",
                        version="v3", content="A credit applies.", score=1.0)]
    return fake


def test_groups_come_from_the_caller_not_the_model(monkeypatch):
    seen = []
    monkeypatch.setattr(search_tool, "hybrid_search", _fake_search(seen))
    out = search_tool.search_documents("late delivery credit", "CUST-ACME")
    assert seen == [["acct-acme", "all-agents"]]
    assert out["passages"][0]["source"] == "MSA-Acme-2025.md"


def test_unknown_caller_reads_nothing(monkeypatch):
    seen = []
    monkeypatch.setattr(search_tool, "hybrid_search", _fake_search(seen))
    assert search_tool.search_documents("late delivery credit", "CUST-NOBODY")["error"] == "not_permitted"
    assert seen == []


def test_bad_query_is_refused():
    assert search_tool.search_documents("", "CUST-ACME")["error"] == "invalid_argument"


def test_search_failure_is_returned_as_data(monkeypatch):
    def broken(*a, **k):
        raise ConnectionError("down")
    monkeypatch.setattr(search_tool, "hybrid_search", broken)
    assert search_tool.search_documents("late delivery credit", "CUST-ACME")["error"] == "search_unavailable"


def test_tool_is_registered_and_ignores_extra_arguments(monkeypatch):
    """In your project, after the tool is wired into app/tools.py: the model cannot pass its own
    access groups. Skipped in the starter folder, which has no app/tools.py."""
    tools = pytest.importorskip("app.tools", reason="run in your project folder, where app/tools.py exists")
    seen = []
    monkeypatch.setattr(search_tool, "hybrid_search", _fake_search(seen))
    assert "search_documents" in [t["function"]["name"] for t in tools.TOOL_DEFINITIONS]
    args = json.dumps({"query": "late delivery credit", "access_groups": ["everything"]})
    tools.run_tool("search_documents", args, "CUST-ACME")
    assert seen == [["acct-acme", "all-agents"]]
