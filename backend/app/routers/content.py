from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import ImmerseDialog, ReadingStory

router = APIRouter(prefix="/v1", tags=["content"])


@router.get("/stories")
def list_stories(
    hsk_level: int | None = Query(default=None, ge=1, le=6),
    db: Session = Depends(get_db),
):
    stmt = select(ReadingStory).order_by(ReadingStory.hsk_level, ReadingStory.id)
    if hsk_level is not None:
        stmt = stmt.where(ReadingStory.hsk_level == hsk_level)
    rows = db.scalars(stmt).all()
    return [
        {
            "id": r.id,
            "hsk_level": r.hsk_level,
            "category": r.category,
            "title_zh": r.title_zh,
            "title_vi": r.title_vi,
            "word_count": r.word_count,
        }
        for r in rows
    ]


@router.get("/stories/{story_id}")
def get_story_detail(story_id: str, db: Session = Depends(get_db)):
    row = db.get(ReadingStory, story_id)
    if not row:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Story not found")
    return {
        "id": row.id,
        "hsk_level": row.hsk_level,
        "category": row.category,
        "title_zh": row.title_zh,
        "title_vi": row.title_vi,
        "word_count": row.word_count,
        "sentences": row.sentences,
        "quiz": row.quiz,
    }


@router.get("/dialogs")
def list_dialogs(
    hsk_level: int | None = Query(default=None, ge=1, le=6),
    db: Session = Depends(get_db),
):
    stmt = select(ImmerseDialog).order_by(ImmerseDialog.hsk_level, ImmerseDialog.id)
    if hsk_level is not None:
        stmt = stmt.where(ImmerseDialog.hsk_level == hsk_level)
    rows = db.scalars(stmt).all()
    return [
        {
            "id": r.id,
            "hsk_level": r.hsk_level,
            "category": r.category,
            "title_zh": r.title_zh,
            "title_vi": r.title_vi,
            "duration_sec": r.duration_sec,
            "lines_count": len(r.lines or []),
        }
        for r in rows
    ]


@router.get("/dialogs/{dialog_id}")
def get_dialog_detail(dialog_id: str, db: Session = Depends(get_db)):
    row = db.get(ImmerseDialog, dialog_id)
    if not row:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Dialog not found")
    return {
        "id": row.id,
        "hsk_level": row.hsk_level,
        "category": row.category,
        "title_zh": row.title_zh,
        "title_vi": row.title_vi,
        "duration_sec": row.duration_sec,
        "lines": row.lines,
    }
