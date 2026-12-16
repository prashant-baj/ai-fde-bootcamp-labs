"""A small HTTP API around the triage flow. Run locally with:
    uvicorn app.main:app --reload
"""
from __future__ import annotations

from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field

from .config import settings
from .schema import Triage
from .triage import triage

app = FastAPI(title="Triage endpoint", version="0.1.0")


class TriageRequest(BaseModel):
    customer_id: str = Field(min_length=1, max_length=64)
    email_text: str = Field(min_length=1, max_length=8000)


class TriageResponse(BaseModel):
    triage: Triage
    prompt_version: str
    input_tokens: int
    output_tokens: int
    model_calls: int


@app.get("/health")
def health() -> dict:
    return {"status": "ok", "prompt_version": settings.prompt_version}


@app.post("/triage", response_model=TriageResponse)
def triage_email(req: TriageRequest) -> TriageResponse:
    try:
        result, usage = triage(req.email_text, req.customer_id)
    except RuntimeError as e:  # configuration problems
        raise HTTPException(status_code=500, detail=str(e)) from e
    return TriageResponse(
        triage=result,
        prompt_version=settings.prompt_version,
        input_tokens=sum(u["input_tokens"] or 0 for u in usage),
        output_tokens=sum(u["output_tokens"] or 0 for u in usage),
        model_calls=len(usage),
    )
