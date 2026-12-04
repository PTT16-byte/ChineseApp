from datetime import date, datetime, timedelta, timezone

from fastapi import APIRouter, Depends
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Lesson, User, UserLessonProgress, UserSrsCard, VocabItem
from app.schemas import SyncPullResponse, SyncPushRequest, UserOut
from app.security import get_current_user
from app.srs import compute_next_srs

router = APIRouter(prefix="/v1/sync", tags=["sync"])


def _update_streak(user: User, study_date_str: str | None) -> None:
    today_str = study_date_str or date.today().isoformat()
    if user.last_study_date == today_str:
        return
    if user.last_study_date:
        try:
            prev = date.fromisoformat(user.last_study_date)
            curr = date.fromisoformat(today_str)
            if curr == prev + timedelta(days=1):
                user.streak_days += 1
            elif curr > prev + timedelta(days=1):
                user.streak_days = 1
        except ValueError:
            user.streak_days = 1
    else:
        user.streak_days = 1
    user.last_study_date = today_str


@router.post("/push", response_model=SyncPullResponse)
def push_offline_sync(
    body: SyncPushRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Receive batched offline progress & SRS reviews from SQLite sync_queue."""
    studied_anything = False

    for item in body.lessons:
        if db.get(Lesson, item.lesson_id) is None:
            continue
        studied_anything = True
        prog = db.scalar(
            select(UserLessonProgress).where(
                UserLessonProgress.user_id == user.id,
                UserLessonProgress.lesson_id == item.lesson_id,
            )
        )
        if prog is None:
            prog = UserLessonProgress(
                user_id=user.id,
                lesson_id=item.lesson_id,
                status=item.status,
                best_accuracy=item.accuracy,
                attempts=1,
                completed_at=item.completed_at or datetime.now(timezone.utc),
            )
            db.add(prog)
            user.xp += item.xp_earned
            user.coins += 5
        else:
            prog.attempts += 1
            prog.status = item.status
            if item.accuracy > prog.best_accuracy:
                prog.best_accuracy = item.accuracy
            user.xp += max(5, item.xp_earned // 2)

    for rev in body.srs_reviews:
        if db.get(VocabItem, rev.vocab_id) is None:
            continue
        studied_anything = True
        card = db.scalar(
            select(UserSrsCard).where(
                UserSrsCard.user_id == user.id,
                UserSrsCard.vocab_id == rev.vocab_id,
            )
        )
        if card is None:
            card = UserSrsCard(
                user_id=user.id,
                vocab_id=rev.vocab_id,
                ease_factor=2.5,
                interval_days=0,
                repetitions=0,
                lapses=0,
            )
            db.add(card)
        ef, interval, reps, lapses, due_at = compute_next_srs(
            card.ease_factor, card.interval_days, card.repetitions, card.lapses, rev.rating
        )
        card.ease_factor = ef
        card.interval_days = interval
        card.repetitions = reps
        card.lapses = lapses
        card.due_at = due_at
        user.xp += 5

    if studied_anything:
        _update_streak(user, body.study_date)

    db.commit()
    db.refresh(user)
    return _build_pull_response(db, user)


@router.get("/pull", response_model=SyncPullResponse)
def pull_sync_state(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return _build_pull_response(db, user)


def _build_pull_response(db: Session, user: User) -> SyncPullResponse:
    now = datetime.now(timezone.utc)
    completed_ids = list(
        db.scalars(
            select(UserLessonProgress.lesson_id).where(
                UserLessonProgress.user_id == user.id,
                UserLessonProgress.status == "completed",
            )
        ).all()
    )
    due_count = (
        db.scalar(
            select(func.count(UserSrsCard.id)).where(
                UserSrsCard.user_id == user.id,
                UserSrsCard.due_at <= now,
            )
        )
        or 0
    )
    return SyncPullResponse(
        server_time=now,
        user=UserOut.model_validate(user),
        completed_lesson_ids=completed_ids,
        due_srs_count=due_count,
    )
