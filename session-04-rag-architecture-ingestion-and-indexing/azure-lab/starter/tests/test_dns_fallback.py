"""The DNS safety net: only Azure names, only when the laptop's resolver fails. Runs offline."""
import socket

import pytest

from retrieval import dns_fallback


def _broken(*a, **k):
    raise socket.gaierror("stale cache")


def test_azure_name_falls_back_to_public_dns(monkeypatch):
    monkeypatch.setattr(dns_fallback, "_original", _broken)
    monkeypatch.setattr(dns_fallback, "public_lookup", lambda host: ["20.1.2.3"])
    res = dns_fallback._getaddrinfo("srch-x.search.windows.net", 443)
    assert res[0][4] == ("20.1.2.3", 443)


def test_other_names_are_left_alone(monkeypatch):
    monkeypatch.setattr(dns_fallback, "_original", _broken)
    monkeypatch.setattr(dns_fallback, "public_lookup", lambda host: ["1.1.1.1"])
    with pytest.raises(socket.gaierror):
        dns_fallback._getaddrinfo("example.com", 443)


def test_no_public_answer_still_fails(monkeypatch):
    monkeypatch.setattr(dns_fallback, "_original", _broken)
    monkeypatch.setattr(dns_fallback, "public_lookup", lambda host: [])
    with pytest.raises(socket.gaierror):
        dns_fallback._getaddrinfo("aoai-x.openai.azure.com", "https")


def test_installed_by_settings():
    import retrieval.settings  # noqa: F401
    assert socket.getaddrinfo is dns_fallback._getaddrinfo
