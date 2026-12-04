from datetime import datetime
from typing import Any
from pydantic import BaseModel, Field


# --- Auth ---
class GuestAuthRequest(BaseModel):
    display_name: str = "Học viên mới"
    ui_lang: str = "vi"


class RegisterRequest(BaseModel):
    email: str = Field(min_length=5, max_length=255)
    password: str = Field(min_length=6, max_length=128)
    display_name: str = "Học viên"
    ui_lang: str = "vi"


class LoginRequest(BaseModel):
    email: str
    password: str


class RefreshRequest(BaseModel):
    refresh_token: str


class UserOut(BaseModel):
    id: str
    email: str | None
    display_name: str
    is_guest: bool
    ui_lang: str
    xp: int
    coins: int
    streak_days: int
    last_study_date: str | None
    tier: str
    tier_expires_at: datetime | None

    model_config = {"from_attributes": True}


class AuthTokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    user: UserOut


# --- Curriculum ---
class QuestionOut(BaseModel):
    id: str
    q_type: str
    prompt_zh: str
    prompt_pinyin: str
    prompt_vi: str
    audio_url: str | None
    payload: dict[str, Any]
    order_index: int

    model_config = {"from_attributes": True}


class LessonSummaryOut(BaseModel):
    id: str
    title: str
    lesson_type: str
    xp_reward: int
    order_index: int
    completed: bool = False


class UnitOut(BaseModel):
    id: str
    title: str
    subtitle: str
    icon_key: str
    is_premium: bool
    order_index: int
    lessons: list[LessonSummaryOut] = []


class SectionOut(BaseModel):
    id: str
    title: str
    level_badge: str
    order_index: int
    units: list[UnitOut] = []


class CourseSummaryOut(BaseModel):
    id: str
    slug: str
    title: str
    description: str
    ui_lang: str
    level: str

    model_config = {"from_attributes": True}


class CourseTreeOut(CourseSummaryOut):
    sections: list[SectionOut] = []


class LessonDetailOut(BaseModel):
    id: str
    unit_id: str
    title: str
    lesson_type: str
    xp_reward: int
    is_premium: bool
    questions: list[QuestionOut]


class VocabOut(BaseModel):
    id: str
    hanzi: str
    pinyin: str
    meaning_vi: str
    meaning_en: str
    hsk_level: int
    example_zh: str
    example_pinyin: str
    example_vi: str
    audio_url: str | None

    model_config = {"from_attributes": True}


class HanziOut(BaseModel):
    char: str
    pinyin: str
    meaning_vi: str
    meaning_en: str = ""
    radical: str
    stroke_count: int
    hsk_level: int
    decomposition: str
    stroke_hints: list[str]
    svg_strokes: list[str] = []
    medians: list[list[list[float]]] = []

    model_config = {"from_attributes": True}


# --- SRS ---
class SrsCardOut(BaseModel):
    vocab: VocabOut
    ease_factor: float
    interval_days: int
    repetitions: int
    lapses: int
    due_at: datetime


class SrsReviewRequest(BaseModel):
    vocab_id: str
    rating: int = Field(ge=1, le=4)


class SrsReviewResponse(BaseModel):
    vocab_id: str
    ease_factor: float
    interval_days: int
    repetitions: int
    lapses: int
    due_at: datetime


# --- Offline-First Sync ---
class LessonProgressItem(BaseModel):
    lesson_id: str
    status: str = "completed"
    accuracy: float = Field(default=1.0, ge=0.0, le=1.0)
    xp_earned: int = Field(default=20, ge=0)
    completed_at: datetime | None = None


class SrsSyncItem(BaseModel):
    vocab_id: str
    rating: int = Field(ge=1, le=4)


class SyncPushRequest(BaseModel):
    lessons: list[LessonProgressItem] = []
    srs_reviews: list[SrsSyncItem] = []
    study_date: str | None = None  # YYYY-MM-DD


class SyncPullResponse(BaseModel):
    server_time: datetime
    user: UserOut
    completed_lesson_ids: list[str]
    due_srs_count: int


# --- Billing ---
class PlanOut(BaseModel):
    product_id: str
    tier: str
    name: str
    duration_days: int
    price_vnd: int


class VerifyPurchaseRequest(BaseModel):
    provider: str = Field(pattern="^(google_play|vietqr|stripe)$")
    product_id: str
    purchase_token: str = Field(min_length=6)


class EntitlementOut(BaseModel):
    tier: str
    is_premium: bool
    expires_at: datetime | None
