"""Add retrieval to your Session 3 app with two lines in app/main.py:

    from app.rag_api import router as rag_router
    app.include_router(rag_router)

In Session 4 the caller's access groups come in the request, to keep the lab simple.
In Session 11 they come from the caller's Entra ID token instead. Never trust a client-sent group list in production.
"""
from __future__ import annotations

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, Field

from .rag import GroundedAnswer, answer

router = APIRouter()


class AskRequest(BaseModel):
    question: str = Field(min_length=3, max_length=2000)
    access_groups: list[str] = Field(min_length=1, max_length=20)
    mode: str = Field(default="hybrid", pattern="^(keyword|vector|hybrid)$")


@router.post("/ask", response_model=GroundedAnswer)
def ask(req: AskRequest) -> GroundedAnswer:
    try:
        return answer(req.question, req.access_groups, req.mode)
    except ValueError as e:
        raise HTTPException(status_code=400, detail=str(e)) from e
