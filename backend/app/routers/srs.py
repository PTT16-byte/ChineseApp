from datetime import datetime, timezone
import hashlib

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import User, UserSrsCard, VocabItem
from app.schemas import SrsCardOut, SrsReviewRequest, SrsReviewResponse, VocabOut
from app.security import get_current_user
from app.srs import compute_next_srs

router = APIRouter(prefix="/v1/srs", tags=["srs"])


@router.get("/due", response_model=list[SrsCardOut])
def get_due_cards(
    limit: int = Query(default=20, ge=1, le=100),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    now = datetime.now(timezone.utc)
    existing_cards = db.scalars(
        select(UserSrsCard)
        .where(UserSrsCard.user_id == user.id, UserSrsCard.due_at <= now)
        .order_by(UserSrsCard.due_at)
        .limit(limit)
    ).all()

    results: list[SrsCardOut] = []
    seen_vocab_ids: set[str] = set()

    for card in existing_cards:
        vocab = db.get(VocabItem, card.vocab_id)
        if vocab:
            seen_vocab_ids.add(vocab.id)
            results.append(
                SrsCardOut(
                    vocab=VocabOut.model_validate(vocab),
                    ease_factor=card.ease_factor,
                    interval_days=card.interval_days,
                    repetitions=card.repetitions,
                    lapses=card.lapses,
                    due_at=card.due_at,
                )
            )

    # Top up with unseen HSK1 vocab so new learners always have flashcards ready
    if len(results) < limit:
        all_user_vocab_ids = set(
            db.scalars(select(UserSrsCard.vocab_id).where(UserSrsCard.user_id == user.id)).all()
        )
        exclude_ids = all_user_vocab_ids | seen_vocab_ids
        stmt = select(VocabItem).where(VocabItem.hsk_level == 1)
        if exclude_ids:
            stmt = stmt.where(VocabItem.id.not_in(exclude_ids))
        new_vocabs = db.scalars(stmt.limit(limit - len(results))).all()
        for vocab in new_vocabs:
            results.append(
                SrsCardOut(
                    vocab=VocabOut.model_validate(vocab),
                    ease_factor=2.5,
                    interval_days=0,
                    repetitions=0,
                    lapses=0,
                    due_at=now,
                )
            )

    return results


@router.post("/review", response_model=SrsReviewResponse)
def submit_review(
    body: SrsReviewRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    vocab = db.get(VocabItem, body.vocab_id)
    if not vocab:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Vocab item not found")

    card = db.scalar(
        select(UserSrsCard).where(UserSrsCard.user_id == user.id, UserSrsCard.vocab_id == body.vocab_id)
    )
    if card is None:
        card = UserSrsCard(
            user_id=user.id,
            vocab_id=body.vocab_id,
            ease_factor=2.5,
            interval_days=0,
            repetitions=0,
            lapses=0,
        )
        db.add(card)

    ef, interval, reps, lapses, due_at = compute_next_srs(
        ease_factor=card.ease_factor,
        interval_days=card.interval_days,
        repetitions=card.repetitions,
        lapses=card.lapses,
        rating=body.rating,
    )
    card.ease_factor = ef
    card.interval_days = interval
    card.repetitions = reps
    card.lapses = lapses
    card.due_at = due_at

    user.xp += 5
    db.commit()

    return SrsReviewResponse(
        vocab_id=card.vocab_id,
        ease_factor=card.ease_factor,
        interval_days=card.interval_days,
        repetitions=card.repetitions,
        lapses=card.lapses,
        due_at=card.due_at,
    )


class SrsAddWordRequest(BaseModel):
    hanzi: str = Field(min_length=1, max_length=64)
    pinyin: str = ""
    meaning_vi: str = ""
    hsk_level: int = 1


@router.post("/add-word")
def add_word_to_srs(
    body: SrsAddWordRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    hanzi = body.hanzi.strip()
    vocab = db.scalar(select(VocabItem).where(VocabItem.hanzi == hanzi))
    if not vocab:
        vid = "v_custom_" + hashlib.md5(hanzi.encode("utf-8")).hexdigest()[:10]
        vocab = db.get(VocabItem, vid)
        if not vocab:
            vocab = VocabItem(
                id=vid,
                hanzi=hanzi,
                pinyin=body.pinyin.strip(),
                meaning_vi=body.meaning_vi.strip() or hanzi,
                meaning_en="",
                hsk_level=max(1, min(6, body.hsk_level)),
            )
            db.add(vocab)
            db.flush()

    now = datetime.now(timezone.utc)
    card = db.scalar(
        select(UserSrsCard).where(
            UserSrsCard.user_id == user.id,
            UserSrsCard.vocab_id == vocab.id,
        )
    )
    if card is None:
        card = UserSrsCard(
            user_id=user.id,
            vocab_id=vocab.id,
            ease_factor=2.5,
            interval_days=0,
            repetitions=0,
            lapses=0,
            due_at=now,
        )
        db.add(card)
    else:
        card.due_at = now
        db.add(card)

    db.commit()
    return {
        "ok": True,
        "vocab_id": vocab.id,
        "hanzi": vocab.hanzi,
        "message": f'Đã lưu "{vocab.hanzi}" vào hàng đợi ôn tập SRS!',
    }
