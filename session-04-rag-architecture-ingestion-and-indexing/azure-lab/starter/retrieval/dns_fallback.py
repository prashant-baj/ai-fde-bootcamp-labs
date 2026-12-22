"""Safety net for a stale DNS cache. Loaded automatically by retrieval/settings.py.

A laptop or router that looked up an Azure name before the resource existed can keep answering
"does not exist" for a while, and clearing that cache needs administrator rights. azure-up gives
every new resource a fresh name so this should not happen. If it still does, this module asks
public DNS over HTTPS for the address and connects to it. TLS still checks the certificate
against the real name, so this changes where we look up the address, not who we trust.

Only Azure AI service names are affected. Everything else uses the normal resolver.
"""
from __future__ import annotations

import json
import socket
import urllib.request

AZURE_SUFFIXES = (".openai.azure.com", ".search.windows.net", ".cognitiveservices.azure.com")
_original = socket.getaddrinfo
_cache: dict[str, list[str]] = {}


def public_lookup(host: str) -> list[str]:
    """IPv4 addresses for host from public DNS over HTTPS, or [] if none."""
    if host in _cache:
        return _cache[host]
    for url in (f"https://dns.google/resolve?name={host}&type=A",
                f"https://cloudflare-dns.com/dns-query?name={host}&type=A"):
        try:
            req = urllib.request.Request(url, headers={"accept": "application/dns-json"})
            with urllib.request.urlopen(req, timeout=5) as r:
                data = json.load(r)
            ips = [a["data"] for a in data.get("Answer", []) if a.get("type") == 1]
            if ips:
                _cache[host] = ips
                return ips
        except Exception:  # try the next service
            continue
    return []


def _getaddrinfo(host, port, family=0, type=0, proto=0, flags=0):
    try:
        return _original(host, port, family, type, proto, flags)
    except socket.gaierror:
        if not isinstance(host, str) or not host.lower().endswith(AZURE_SUFFIXES):
            raise
        ips = public_lookup(host)
        if not ips:
            raise
        if isinstance(port, str):
            port = int(port) if port.isdigit() else socket.getservbyname(port)
        print(f"[dns-fallback] {host}: this laptop's DNS has no answer; using public DNS ({ips[0]})", flush=True)
        return [(socket.AF_INET, type or socket.SOCK_STREAM, proto or socket.IPPROTO_TCP, "", (ip, port or 0)) for ip in ips]


def install() -> None:
    if socket.getaddrinfo is not _getaddrinfo:
        socket.getaddrinfo = _getaddrinfo
