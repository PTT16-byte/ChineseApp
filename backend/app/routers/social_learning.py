from datetime import datetime, timezone
import random

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field
from sqlalchemy import func, select
from sqlalchemy.orm import Session, selectinload

from app.database import get_db
from app.models import (
    CommentLike,
    Lesson,
    QuestionComment,
    QuestionReport,
    Unit,
    User,
    UserLessonProgress,
    UserMistake,
    UserSrsCard,
    UserUnitMastery,
)
from app.schemas import QuestionOut
from app.security import get_current_user

router = APIRouter(prefix="/v1", tags=["social-learning"])


# ---------------------------------------------------------------------------
# 1. QUESTION COMMENTS & REPORTS (CommentsActivity)
# ---------------------------------------------------------------------------

class CommentCreate(BaseModel):
    content: str = Field(min_length=1, max_length=600)


class ReportCreate(BaseModel):
    reason: str = Field(min_length=2, max_length=400)


@router.get("/questions/{question_id}/comments")
def list_question_comments(question_id: str, db: Session = Depends(get_db)):
    rows = db.scalars(
        select(QuestionComment)
        .where(QuestionComment.question_id == question_id)
        .order_by(QuestionComment.likes.desc(), QuestionComment.created_at.desc())
        .limit(50)
    ).all()
    return [
        {
            "id": c.id,
            "question_id": c.question_id,
            "author_name": c.author_name,
            "content": c.content,
            "likes": c.likes,
            "created_at": c.created_at.isoformat(),
        }
        for c in rows
    ]


@router.post("/questions/{question_id}/comments")
def add_question_comment(
    question_id: str,
    body: CommentCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    c = QuestionComment(
        question_id=question_id,
        user_id=user.id,
        author_name=user.display_name or "Học viên",
        content=body.content.strip(),
    )
    db.add(c)
    db.commit()
    db.refresh(c)
    return {
        "id": c.id,
        "question_id": c.question_id,
        "author_name": c.author_name,
        "content": c.content,
        "likes": c.likes,
        "created_at": c.created_at.isoformat(),
    }


@router.post("/comments/{comment_id}/like")
def like_comment(
    comment_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    c = db.get(QuestionComment, comment_id)
    if not c:
        raise HTTPException(status_code=404, detail="Comment not found")

    existing = db.scalar(
        select(CommentLike).where(
            CommentLike.comment_id == c.id,
            CommentLike.user_id == user.id,
        )
    )
    if existing:
        db.delete(existing)
        liked = False
    else:
        db.add(CommentLike(comment_id=c.id, user_id=user.id))
        liked = True

    db.flush()
    total_likes = (
        db.scalar(
            select(func.count(CommentLike.id)).where(CommentLike.comment_id == c.id)
        )
        or 0
    )
    c.likes = int(total_likes)
    db.add(c)
    db.commit()
    return {"id": c.id, "likes": c.likes, "liked": liked}


@router.post("/questions/{question_id}/report")
def report_question(
    question_id: str,
    body: ReportCreate,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    r = QuestionReport(
        question_id=question_id,
        user_id=user.id,
        reason=body.reason.strip(),
    )
    db.add(r)
    db.commit()
    return {"ok": True, "message": "Cảm ơn bạn đã báo lỗi! Đội ngũ đã ghi nhận."}


# ---------------------------------------------------------------------------
# 2. UNIT SHORTCUT (TEST OUT) & LEGENDARY GOLD CHALLENGE
# ---------------------------------------------------------------------------

class ChallengeCompleteRequest(BaseModel):
    mode: str = "shortcut"  # shortcut | legendary
    accuracy: float = Field(ge=0.0, le=1.0)


@router.get("/units/mastery")
def get_units_mastery(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    rows = db.scalars(
        select(UserUnitMastery).where(UserUnitMastery.user_id == user.id)
    ).all()
    return [
        {
            "unit_id": m.unit_id,
            "shortcut_passed": m.shortcut_passed,
            "legendary_level": m.legendary_level,
        }
        for m in rows
    ]


@router.get("/units/{unit_id}/challenge")
def get_unit_challenge(
    unit_id: str,
    mode: str = Query(default="shortcut"),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    unit = db.scalar(
        select(Unit)
        .where(Unit.id == unit_id)
        .options(selectinload(Unit.lessons).selectinload(Lesson.questions))
    )
    if not unit:
        raise HTTPException(status_code=404, detail="Unit not found")

    pool = []
    for les in unit.lessons:
        for q in les.questions:
            if q.question_type != "word_card":
                pool.append(q)
    if not pool:
        for les in unit.lessons:
            pool.extend(les.questions)

    random.shuffle(pool)
    selected = pool[:6]
    return {
        "unit_id": unit.id,
        "unit_title": unit.title,
        "mode": mode,
        "pass_threshold": 0.85 if mode == "legendary" else 0.80,
        "xp_reward": 80 if mode == "legendary" else 50,
        "questions": [QuestionOut.model_validate(q) for q in selected],
    }


@router.post("/units/{unit_id}/complete-challenge")
def complete_unit_challenge(
    unit_id: str,
    body: ChallengeCompleteRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    unit = db.scalar(
        select(Unit).where(Unit.id == unit_id).options(selectinload(Unit.lessons))
    )
    if not unit:
        raise HTTPException(status_code=404, detail="Unit not found")

    threshold = 0.85 if body.mode == "legendary" else 0.80
    passed = body.accuracy >= threshold
    if not passed:
        return {
            "passed": False,
            "message": f"Cần đạt tối thiểu {int(threshold * 100)}% để vượt qua thử thách!",
            "xp_gained": 0,
            "coins_gained": 0,
        }

    mastery = db.scalar(
        select(UserUnitMastery).where(
            UserUnitMastery.user_id == user.id,
            UserUnitMastery.unit_id == unit.id,
        )
    )
    if not mastery:
        mastery = UserUnitMastery(user_id=user.id, unit_id=unit.id)

    now = datetime.now(timezone.utc)
    completed_lesson_ids: list[str] = []

    if body.mode == "legendary":
        mastery.legendary_level = max(1, (mastery.legendary_level or 0) + 1)
        xp_gain, coin_gain = 80, 30
    else:
        mastery.shortcut_passed = True
        xp_gain, coin_gain = 50, 15
        for les in unit.lessons:
            completed_lesson_ids.append(les.id)
            prog = db.scalar(
                select(UserLessonProgress).where(
                    UserLessonProgress.user_id == user.id,
                    UserLessonProgress.lesson_id == les.id,
                )
            )
            if not prog:
                db.add(
                    UserLessonProgress(
                        user_id=user.id,
                        lesson_id=les.id,
                        status="completed",
                        best_accuracy=body.accuracy,
                        attempts=1,
                        completed_at=now,
                    )
                )

    user.xp = (user.xp or 0) + xp_gain
    user.coins = (user.coins or 0) + coin_gain
    db.add_all([mastery, user])
    db.commit()

    return {
        "passed": True,
        "mode": body.mode,
        "legendary_level": mastery.legendary_level,
        "completed_lesson_ids": completed_lesson_ids,
        "xp_gained": xp_gain,
        "coins_gained": coin_gain,
        "total_xp": user.xp,
        "total_coins": user.coins,
    }


# ---------------------------------------------------------------------------
# 3. 4-SKILL RADAR / PIE CHART STATS (AllSkillPieActivity)
# ---------------------------------------------------------------------------

@router.get("/profile/skills")
def get_profile_skills(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    lessons_done = (
        db.scalar(
            select(func.count(UserLessonProgress.id)).where(
                UserLessonProgress.user_id == user.id
            )
        )
        or 0
    )
    avg_acc = (
        db.scalar(
            select(func.avg(UserLessonProgress.best_accuracy)).where(
                UserLessonProgress.user_id == user.id
            )
        )
        or 0.75
    )
    srs_mastered = (
        db.scalar(
            select(func.count(UserSrsCard.id)).where(
                UserSrsCard.user_id == user.id,
                UserSrsCard.repetitions >= 1,
            )
        )
        or 0
    )
    legendary_units = (
        db.scalar(
            select(func.count(UserUnitMastery.id)).where(
                UserUnitMastery.user_id == user.id,
                UserUnitMastery.legendary_level >= 1,
            )
        )
        or 0
    )

    xp = user.xp or 0
    # Compute 0-100 scores for 4 skills from real learning activity
    listening = min(100, int(20 + lessons_done * 6 + (xp // 40) + legendary_units * 8))
    speaking = min(100, int(15 + lessons_done * 5 + (xp // 50) + legendary_units * 10))
    reading = min(100, int(25 + lessons_done * 7 + srs_mastered * 3 + legendary_units * 6))
    writing = min(100, int(18 + lessons_done * 4 + srs_mastered * 4 + int(avg_acc * 15)))

    return {
        "listening": listening,
        "speaking": speaking,
        "reading": reading,
        "writing": writing,
        "overall": round((listening + speaking + reading + writing) / 4),
        "lessons_completed": lessons_done,
        "srs_cards_reviewed": srs_mastered,
        "legendary_units": legendary_units,
        "avg_accuracy": round(float(avg_acc) * 100),
    }


# ---------------------------------------------------------------------------
# 4. DIFFICULT KP / USER MISTAKES TRACKER (DifficultKpListActivity)
# ---------------------------------------------------------------------------

class MistakeRecordRequest(BaseModel):
    hanzi: str = Field(min_length=1, max_length=128)
    pinyin: str = ""
    meaning_vi: str = ""


@router.get("/practice/mistakes")
def list_user_mistakes(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    rows = db.scalars(
        select(UserMistake)
        .where(UserMistake.user_id == user.id)
        .order_by(UserMistake.wrong_count.desc(), UserMistake.last_wrong_at.desc())
        .limit(60)
    ).all()
    return [
        {
            "id": m.id,
            "hanzi": m.hanzi,
            "pinyin": m.pinyin,
            "meaning_vi": m.meaning_vi,
            "wrong_count": m.wrong_count,
            "last_wrong_at": m.last_wrong_at.isoformat(),
        }
        for m in rows
    ]


@router.post("/practice/mistake")
def record_user_mistake(
    body: MistakeRecordRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    hanzi = body.hanzi.strip()
    existing = db.scalar(
        select(UserMistake).where(
            UserMistake.user_id == user.id,
            UserMistake.hanzi == hanzi,
        )
    )
    now = datetime.now(timezone.utc)
    if existing:
        existing.wrong_count = (existing.wrong_count or 0) + 1
        if body.pinyin.strip():
            existing.pinyin = body.pinyin.strip()
        if body.meaning_vi.strip():
            existing.meaning_vi = body.meaning_vi.strip()
        existing.last_wrong_at = now
        db.add(existing)
    else:
        db.add(
            UserMistake(
                user_id=user.id,
                hanzi=hanzi,
                pinyin=body.pinyin.strip(),
                meaning_vi=body.meaning_vi.strip(),
                wrong_count=1,
                last_wrong_at=now,
            )
        )
    db.commit()
    return {"ok": True}


@router.delete("/practice/mistakes/{mistake_id}")
def resolve_user_mistake(
    mistake_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    m = db.scalar(
        select(UserMistake).where(
            UserMistake.id == mistake_id,
            UserMistake.user_id == user.id,
        )
    )
    if not m:
        raise HTTPException(status_code=404, detail="Mistake not found")
    db.delete(m)
    db.commit()
    return {"ok": True}
