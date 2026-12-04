from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path

from fastapi import APIRouter, Depends, HTTPException, Query, status
from fastapi.responses import FileResponse
from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session, selectinload

from app.database import get_db
from app.models import (
    Course,
    HanziChar,
    Lesson,
    Question,
    Section,
    Unit,
    User,
    UserLessonProgress,
    VocabItem,
)
from app.schemas import (
    CourseSummaryOut,
    CourseTreeOut,
    HanziOut,
    LessonDetailOut,
    LessonSummaryOut,
    QuestionOut,
    SectionOut,
    UnitOut,
    VocabOut,
)
from app.security import get_current_user

router = APIRouter(prefix="/v1", tags=["courses"])

_AUDIO_DIR = Path(__file__).resolve().parent.parent.parent / "static" / "audio"
_TTS_VOICE = "zh-CN-XiaoxiaoNeural"


def _has_active_premium(user: User) -> bool:
    if user.tier == "free":
        return False
    if user.tier_expires_at is None:
        return True
    exp = user.tier_expires_at
    if exp.tzinfo is None:
        exp = exp.replace(tzinfo=timezone.utc)
    return exp > datetime.now(timezone.utc)


@router.get("/courses", response_model=list[CourseSummaryOut])
def list_courses(ui_lang: str = Query(default="vi"), db: Session = Depends(get_db)):
    rows = db.scalars(
        select(Course)
        .where(Course.is_published.is_(True), Course.ui_lang == ui_lang)
        .order_by(Course.order_index)
    ).all()
    return [CourseSummaryOut.model_validate(r) for r in rows]


@router.get("/courses/{course_id}/tree", response_model=CourseTreeOut)
def get_course_tree(
    course_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    course = db.scalar(
        select(Course)
        .where(Course.id == course_id)
        .options(
            selectinload(Course.sections)
            .selectinload(Section.units)
            .selectinload(Unit.lessons)
        )
    )
    if not course:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Course not found")

    completed_ids = set(
        db.scalars(
            select(UserLessonProgress.lesson_id).where(
                UserLessonProgress.user_id == user.id,
                UserLessonProgress.status == "completed",
            )
        ).all()
    )

    sections_out: list[SectionOut] = []
    for sec in course.sections:
        units_out: list[UnitOut] = []
        for unit in sec.units:
            lessons_out = [
                LessonSummaryOut(
                    id=les.id,
                    title=les.title,
                    lesson_type=les.lesson_type,
                    xp_reward=les.xp_reward,
                    order_index=les.order_index,
                    completed=les.id in completed_ids,
                )
                for les in unit.lessons
            ]
            units_out.append(
                UnitOut(
                    id=unit.id,
                    title=unit.title,
                    subtitle=unit.subtitle,
                    icon_key=unit.icon_key,
                    is_premium=False,
                    order_index=unit.order_index,
                    lessons=lessons_out,
                )
            )
        sections_out.append(
            SectionOut(
                id=sec.id,
                title=sec.title,
                level_badge=sec.level_badge,
                order_index=sec.order_index,
                units=units_out,
            )
        )

    return CourseTreeOut(
        id=course.id,
        slug=course.slug,
        title=course.title,
        description=course.description,
        ui_lang=course.ui_lang,
        level=course.level,
        sections=sections_out,
    )


@router.get("/lessons/{lesson_id}", response_model=LessonDetailOut)
def get_lesson_detail(
    lesson_id: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    lesson = db.scalar(
        select(Lesson)
        .where(Lesson.id == lesson_id)
        .options(selectinload(Lesson.unit), selectinload(Lesson.questions))
    )
    if not lesson:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Lesson not found")

    # VIP paywall temporarily disabled — all HSK 1-6 lessons unlocked
    return LessonDetailOut(
        id=lesson.id,
        unit_id=lesson.unit_id,
        title=lesson.title,
        lesson_type=lesson.lesson_type,
        xp_reward=lesson.xp_reward,
        is_premium=False,
        questions=[QuestionOut.model_validate(q) for q in lesson.questions],
    )


@router.get("/vocab", response_model=list[VocabOut])
def list_vocab(
    hsk_level: int | None = Query(default=None, ge=1, le=6),
    q: str | None = Query(default=None, max_length=64),
    limit: int = Query(default=200, ge=1, le=1000),
    offset: int = Query(default=0, ge=0),
    db: Session = Depends(get_db),
):
    stmt = select(VocabItem)
    if hsk_level is not None:
        stmt = stmt.where(VocabItem.hsk_level == hsk_level)
    if q:
        like = f"%{q.strip()}%"
        stmt = stmt.where(
            or_(
                VocabItem.hanzi.ilike(like),
                VocabItem.pinyin.ilike(like),
                VocabItem.meaning_vi.ilike(like),
                VocabItem.meaning_en.ilike(like),
            )
        )
    rows = db.scalars(stmt.offset(offset).limit(limit)).all()
    return [VocabOut.model_validate(v) for v in rows]


_MMAH_GRAPHICS: dict[str, tuple[list[str], list[list[list[float]]]]] | None = None


def _get_mmah_graphics(char: str) -> tuple[list[str], list[list[list[float]]]]:
    global _MMAH_GRAPHICS
    if _MMAH_GRAPHICS is None:
        _MMAH_GRAPHICS = {}
        gpath = Path(__file__).resolve().parent.parent.parent / "data_raw" / "mmah_graphics.txt"
        if gpath.is_file():
            try:
                with gpath.open("r", encoding="utf-8") as f:
                    for line in f:
                        line = line.strip()
                        if not line:
                            continue
                        obj = json.loads(line)
                        ch = obj.get("character")
                        if ch:
                            _MMAH_GRAPHICS[ch] = (
                                obj.get("strokes", []),
                                obj.get("medians", []),
                            )
            except Exception:
                pass
    return _MMAH_GRAPHICS.get(char, ([], []))


def _to_hanzi_out(h: HanziChar, include_medians: bool = True) -> HanziOut:
    out = HanziOut.model_validate(h)
    if include_medians or not out.svg_strokes:
        strokes, medians = _get_mmah_graphics(h.char)
        if not out.svg_strokes and strokes:
            out.svg_strokes = strokes
        if include_medians and medians:
            out.medians = medians
    return out


@router.get("/hanzi", response_model=list[HanziOut])
def list_hanzi(
    hsk_level: int | None = Query(default=None, ge=0, le=6),
    q: str | None = Query(default=None, max_length=32),
    include_medians: bool = Query(default=True),
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
    db: Session = Depends(get_db),
):
    stmt = select(HanziChar)
    if hsk_level is not None:
        stmt = stmt.where(HanziChar.hsk_level == hsk_level)
    if q:
        like = f"%{q.strip()}%"
        stmt = stmt.where(
            or_(
                HanziChar.char.ilike(like),
                HanziChar.pinyin.ilike(like),
                HanziChar.meaning_vi.ilike(like),
                HanziChar.meaning_en.ilike(like),
            )
        )
    rows = db.scalars(stmt.offset(offset).limit(limit)).all()
    with_med = include_medians and limit <= 60
    return [_to_hanzi_out(h, include_medians=with_med) for h in rows]


@router.get("/hanzi/{char}", response_model=HanziOut)
def get_hanzi_detail(char: str, db: Session = Depends(get_db)):
    row = db.get(HanziChar, char)
    if not row:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Hanzi not found")
    return _to_hanzi_out(row, include_medians=True)


@router.get("/audio/tts", tags=["audio"])
async def on_demand_tts(text: str = Query(min_length=1, max_length=120)):
    """Serve cached MP3 if present, otherwise synthesize once (edge-tts -> Google TTS fallback) and cache permanently."""
    from urllib.parse import quote
    import httpx

    clean = text.strip()
    fname = hashlib.md5(clean.encode("utf-8")).hexdigest()[:12] + ".mp3"
    _AUDIO_DIR.mkdir(parents=True, exist_ok=True)
    fpath = _AUDIO_DIR / fname
    if not fpath.exists() or fpath.stat().st_size < 300:
        synthesized = False
        try:
            import edge_tts

            comm = edge_tts.Communicate(clean, _TTS_VOICE)
            await comm.save(str(fpath))
            synthesized = fpath.exists() and fpath.stat().st_size >= 300
        except Exception:
            synthesized = False

        if not synthesized:
            url = (
                "https://translate.google.com/translate_tts"
                f"?ie=UTF-8&client=tw-ob&tl=zh-CN&q={quote(clean)}"
            )
            async with httpx.AsyncClient(timeout=10.0) as client:
                resp = await client.get(url, headers={"User-Agent": "Mozilla/5.0"})
                if resp.status_code != 200 or len(resp.content) < 300:
                    raise HTTPException(status_code=502, detail="TTS provider unavailable")
                fpath.write_bytes(resp.content)

    return FileResponse(path=str(fpath), media_type="audio/mpeg", filename=fname)


@router.get("/stats/db", tags=["system"])
def get_db_stats(db: Session = Depends(get_db)):
    vocab_by_hsk = dict(
        db.execute(
            select(VocabItem.hsk_level, func.count(VocabItem.id)).group_by(VocabItem.hsk_level)
        ).all()
    )
    return {
        "courses": db.scalar(select(func.count(Course.id))) or 0,
        "sections": db.scalar(select(func.count(Section.id))) or 0,
        "units": db.scalar(select(func.count(Unit.id))) or 0,
        "lessons": db.scalar(select(func.count(Lesson.id))) or 0,
        "questions": db.scalar(select(func.count(Question.id))) or 0,
        "vocab_total": db.scalar(select(func.count(VocabItem.id))) or 0,
        "vocab_by_hsk": {f"HSK{k}": v for k, v in sorted(vocab_by_hsk.items())},
        "hanzi_total": db.scalar(select(func.count(HanziChar.char))) or 0,
    }
