"""Turn a file into markdown text. Read a sample of the output with your own eyes before indexing."""
from __future__ import annotations

from pathlib import Path

from .settings import settings


def parse_file(path: Path) -> str:
    suffix = path.suffix.lower()
    if suffix in {".md", ".txt"}:
        return path.read_text(encoding="utf-8")
    if suffix == ".pdf" or suffix in {".png", ".jpg", ".jpeg", ".tif", ".tiff", ".docx"}:
        if settings.doc_intelligence_endpoint:
            return _document_intelligence(path)
        if suffix == ".pdf":
            return _pypdf(path)
        raise ValueError(f"{path.name}: set DOCUMENT_INTELLIGENCE_ENDPOINT to parse this file type")
    raise ValueError(f"{path.name}: unsupported file type")


def _document_intelligence(path: Path) -> str:
    """Layout-aware parsing: keeps tables and headings, reads scans with OCR."""
    from azure.ai.documentintelligence import DocumentIntelligenceClient
    from azure.ai.documentintelligence.models import DocumentContentFormat

    from .clients import doc_intelligence_credential

    client = DocumentIntelligenceClient(settings.doc_intelligence_endpoint, doc_intelligence_credential())
    with path.open("rb") as f:
        poller = client.begin_analyze_document("prebuilt-layout", body=f,
                                               output_content_format=DocumentContentFormat.MARKDOWN)
    return poller.result().content or ""


def _pypdf(path: Path) -> str:
    """Fallback for text PDFs only: tables run together and scans return nothing."""
    from pypdf import PdfReader

    return "\n\n".join((page.extract_text() or "") for page in PdfReader(str(path)).pages)
