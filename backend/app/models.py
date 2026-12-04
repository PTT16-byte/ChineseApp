from datetime import datetime, timezone
from typing import Any
import uuid

from sqlalchemy import (
    Boolean,
    DateTime,
    Float,
    ForeignKey,
    Integer,
    JSON,
    String,
    Text,
    UniqueConstraint,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base


def utcnow() -> datetime:
    return datetime.now(timezone.utc)


def new_uuid() -> str:
    return str(uuid.uuid4())


class User(Base):
    __tablename__ = "users"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=new_uuid)
    email: Mapped[str | None] = mapped_column(String(255), unique=True, index=True, nullable=True)
    password_hash: Mapped[str | None] = mapped_column(String(255), nullable=True)
    display_name: Mapped[str] = mapped_column(String(120), default="Learner")
    is_guest: Mapped[bool] = mapped_column(Boolean, default=True)
    ui_lang: Mapped[str] = mapped_column(String(10), default="vi")
    xp: Mapped[int] = mapped_column(Integer, default=0)
    coins: Mapped[int] = mapped_column(Integer, default=50)
    streak_days: Mapped[int] = mapped_column(Integer, default=0)
    last_study_date: Mapped[str | None] = mapped_column(String(10), nullable=True)
    tier: Mapped[str] = mapped_column(String(20), default="free")  # free | premium | premium_plus
    tier_expires_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, onupdate=utcnow)


class RefreshToken(Base):
    __tablename__ = "refresh_tokens"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=new_uuid)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    token_hash: Mapped[str] = mapped_column(String(128), unique=True, index=True)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    revoked: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)


class Course(Base):
    __tablename__ = "courses"

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    slug: Mapped[str] = mapped_column(String(64), unique=True, index=True)
    title: Mapped[str] = mapped_column(String(200))
    description: Mapped[str] = mapped_column(Text, default="")
    ui_lang: Mapped[str] = mapped_column(String(10), default="vi")
    level: Mapped[str] = mapped_column(String(32), default="HSK1")
    order_index: Mapped[int] = mapped_column(Integer, default=0)
    is_published: Mapped[bool] = mapped_column(Boolean, default=True)

    sections: Mapped[list["Section"]] = relationship(
        back_populates="course", cascade="all, delete-orphan", order_by="Section.order_index"
    )


class Section(Base):
    __tablename__ = "sections"

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    course_id: Mapped[str] = mapped_column(ForeignKey("courses.id", ondelete="CASCADE"), index=True)
    title: Mapped[str] = mapped_column(String(200))
    level_badge: Mapped[str] = mapped_column(String(64), default="HSK1")
    order_index: Mapped[int] = mapped_column(Integer, default=0)

    course: Mapped["Course"] = relationship(back_populates="sections")
    units: Mapped[list["Unit"]] = relationship(
        back_populates="section", cascade="all, delete-orphan", order_by="Unit.order_index"
    )


class Unit(Base):
    __tablename__ = "units"

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    section_id: Mapped[str] = mapped_column(ForeignKey("sections.id", ondelete="CASCADE"), index=True)
    title: Mapped[str] = mapped_column(String(200))
    subtitle: Mapped[str] = mapped_column(String(300), default="")
    icon_key: Mapped[str] = mapped_column(String(64), default="book")
    is_premium: Mapped[bool] = mapped_column(Boolean, default=False)
    order_index: Mapped[int] = mapped_column(Integer, default=0)

    section: Mapped["Section"] = relationship(back_populates="units")
    lessons: Mapped[list["Lesson"]] = relationship(
        back_populates="unit", cascade="all, delete-orphan", order_by="Lesson.order_index"
    )


class Lesson(Base):
    __tablename__ = "lessons"

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    unit_id: Mapped[str] = mapped_column(ForeignKey("units.id", ondelete="CASCADE"), index=True)
    title: Mapped[str] = mapped_column(String(200))
    lesson_type: Mapped[str] = mapped_column(String(32), default="standard")  # standard | story | review | hanzi
    xp_reward: Mapped[int] = mapped_column(Integer, default=20)
    order_index: Mapped[int] = mapped_column(Integer, default=0)

    unit: Mapped["Unit"] = relationship(back_populates="lessons")
    questions: Mapped[list["Question"]] = relationship(
        back_populates="lesson", cascade="all, delete-orphan", order_by="Question.order_index"
    )


class Question(Base):
    __tablename__ = "questions"

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    lesson_id: Mapped[str] = mapped_column(ForeignKey("lessons.id", ondelete="CASCADE"), index=True)
    q_type: Mapped[str] = mapped_column(String(32))  # multiple_choice | pinyin_match | sentence_build | translate
    prompt_zh: Mapped[str] = mapped_column(String(500), default="")
    prompt_pinyin: Mapped[str] = mapped_column(String(500), default="")
    prompt_vi: Mapped[str] = mapped_column(String(500), default="")
    audio_url: Mapped[str | None] = mapped_column(String(500), nullable=True)
    payload: Mapped[dict[str, Any]] = mapped_column(JSON, default=dict)
    order_index: Mapped[int] = mapped_column(Integer, default=0)

    lesson: Mapped["Lesson"] = relationship(back_populates="questions")


class VocabItem(Base):
    __tablename__ = "vocab_items"

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    hanzi: Mapped[str] = mapped_column(String(64), index=True)
    pinyin: Mapped[str] = mapped_column(String(256))
    meaning_vi: Mapped[str] = mapped_column(Text, default="")
    meaning_en: Mapped[str] = mapped_column(Text, default="")
    hsk_level: Mapped[int] = mapped_column(Integer, default=1, index=True)
    example_zh: Mapped[str] = mapped_column(String(500), default="")
    example_pinyin: Mapped[str] = mapped_column(String(500), default="")
    example_vi: Mapped[str] = mapped_column(String(500), default="")
    audio_url: Mapped[str | None] = mapped_column(String(500), nullable=True)


class HanziChar(Base):
    __tablename__ = "hanzi_chars"

    char: Mapped[str] = mapped_column(String(8), primary_key=True)
    pinyin: Mapped[str] = mapped_column(String(64), default="")
    meaning_vi: Mapped[str] = mapped_column(Text, default="")
    meaning_en: Mapped[str] = mapped_column(Text, default="")
    radical: Mapped[str] = mapped_column(String(16), default="")
    stroke_count: Mapped[int] = mapped_column(Integer, default=1)
    hsk_level: Mapped[int] = mapped_column(Integer, default=0, index=True)
    decomposition: Mapped[str] = mapped_column(String(128), default="")
    stroke_hints: Mapped[list[str]] = mapped_column(JSON, default=list)
    svg_strokes: Mapped[list[str]] = mapped_column(JSON, default=list)


class UserLessonProgress(Base):
    __tablename__ = "user_lesson_progress"
    __table_args__ = (UniqueConstraint("user_id", "lesson_id", name="uq_user_lesson"),)

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=new_uuid)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    lesson_id: Mapped[str] = mapped_column(ForeignKey("lessons.id", ondelete="CASCADE"), index=True)
    status: Mapped[str] = mapped_column(String(20), default="completed")  # in_progress | completed
    best_accuracy: Mapped[float] = mapped_column(Float, default=1.0)
    attempts: Mapped[int] = mapped_column(Integer, default=1)
    completed_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, onupdate=utcnow)


class UserSrsCard(Base):
    __tablename__ = "user_srs_cards"
    __table_args__ = (UniqueConstraint("user_id", "vocab_id", name="uq_user_vocab_srs"),)

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=new_uuid)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    vocab_id: Mapped[str] = mapped_column(ForeignKey("vocab_items.id", ondelete="CASCADE"), index=True)
    ease_factor: Mapped[float] = mapped_column(Float, default=2.5)
    interval_days: Mapped[int] = mapped_column(Integer, default=0)
    repetitions: Mapped[int] = mapped_column(Integer, default=0)
    lapses: Mapped[int] = mapped_column(Integer, default=0)
    due_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, index=True)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, onupdate=utcnow)


class SubscriptionReceipt(Base):
    __tablename__ = "subscription_receipts"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=new_uuid)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    provider: Mapped[str] = mapped_column(String(32))  # google_play | vietqr | stripe
    product_id: Mapped[str] = mapped_column(String(128))
    purchase_token: Mapped[str] = mapped_column(String(512), unique=True)
    status: Mapped[str] = mapped_column(String(32), default="active")
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)


class UserDailyQuestClaim(Base):
    __tablename__ = "user_daily_quest_claims"
    __table_args__ = (UniqueConstraint("user_id", "quest_date", "quest_code", name="uq_user_quest_day"),)

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=new_uuid)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    quest_date: Mapped[str] = mapped_column(String(10), index=True)  # YYYY-MM-DD
    quest_code: Mapped[str] = mapped_column(String(64))
    reward_coins: Mapped[int] = mapped_column(Integer, default=15)
    claimed_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)


class UserInventory(Base):
    __tablename__ = "user_inventory"
    __table_args__ = (UniqueConstraint("user_id", "item_code", name="uq_user_item"),)

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=new_uuid)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    item_code: Mapped[str] = mapped_column(String(64))
    quantity: Mapped[int] = mapped_column(Integer, default=0)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, onupdate=utcnow)


class ReadingStory(Base):
    __tablename__ = "reading_stories"

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    hsk_level: Mapped[int] = mapped_column(Integer, default=1, index=True)
    category: Mapped[str] = mapped_column(String(64), default="Đời sống")
    title_zh: Mapped[str] = mapped_column(String(200))
    title_vi: Mapped[str] = mapped_column(String(200))
    word_count: Mapped[int] = mapped_column(Integer, default=50)
    sentences: Mapped[list[dict[str, Any]]] = mapped_column(JSON, default=list)
    quiz: Mapped[list[dict[str, Any]]] = mapped_column(JSON, default=list)


class ImmerseDialog(Base):
    __tablename__ = "immerse_dialogs"

    id: Mapped[str] = mapped_column(String(64), primary_key=True)
    hsk_level: Mapped[int] = mapped_column(Integer, default=1, index=True)
    category: Mapped[str] = mapped_column(String(64), default="Giao tiếp")
    title_zh: Mapped[str] = mapped_column(String(200))
    title_vi: Mapped[str] = mapped_column(String(200))
    duration_sec: Mapped[int] = mapped_column(Integer, default=90)
    lines: Mapped[list[dict[str, Any]]] = mapped_column(JSON, default=list)


class QuestionComment(Base):
    __tablename__ = "question_comments"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=new_uuid)
    question_id: Mapped[str] = mapped_column(String(64), index=True)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    author_name: Mapped[str] = mapped_column(String(120), default="Học viên")
    content: Mapped[str] = mapped_column(Text)
    likes: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)


class CommentLike(Base):
    __tablename__ = "comment_likes"
    __table_args__ = (UniqueConstraint("comment_id", "user_id", name="uq_comment_user_like"),)

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=new_uuid)
    comment_id: Mapped[str] = mapped_column(ForeignKey("question_comments.id", ondelete="CASCADE"), index=True)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)


class QuestionReport(Base):
    __tablename__ = "question_reports"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=new_uuid)
    question_id: Mapped[str] = mapped_column(String(64), index=True)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    reason: Mapped[str] = mapped_column(Text)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)


class UserUnitMastery(Base):
    __tablename__ = "user_unit_mastery"
    __table_args__ = (UniqueConstraint("user_id", "unit_id", name="uq_user_unit_mastery"),)

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=new_uuid)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    unit_id: Mapped[str] = mapped_column(ForeignKey("units.id", ondelete="CASCADE"), index=True)
    shortcut_passed: Mapped[bool] = mapped_column(Boolean, default=False)
    legendary_level: Mapped[int] = mapped_column(Integer, default=0)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, onupdate=utcnow)


class PasswordResetCode(Base):
    __tablename__ = "password_reset_codes"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=new_uuid)
    email: Mapped[str] = mapped_column(String(255), index=True)
    code: Mapped[str] = mapped_column(String(10))
    used: Mapped[bool] = mapped_column(Boolean, default=False)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)


class UserMistake(Base):
    __tablename__ = "user_mistakes"
    __table_args__ = (UniqueConstraint("user_id", "hanzi", name="uq_user_mistake_hanzi"),)

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=new_uuid)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    hanzi: Mapped[str] = mapped_column(String(128))
    pinyin: Mapped[str] = mapped_column(String(256), default="")
    meaning_vi: Mapped[str] = mapped_column(Text, default="")
    wrong_count: Mapped[int] = mapped_column(Integer, default=1)
    last_wrong_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, onupdate=utcnow)
