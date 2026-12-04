from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles

from sqlalchemy import text

from app.config import settings
from app.database import Base, SessionLocal, engine
from app.routers import ai_games, auth, billing, content, courses, gamification, social_learning, srs, sync
from app.seed import seed_initial_data
from app.seed_phase5 import seed_phase5_content


def _ensure_postgres_columns():
    if not str(engine.url).startswith("postgresql"):
        return
    stmts = [
        "ALTER TABLE hanzi_chars ADD COLUMN IF NOT EXISTS meaning_en TEXT DEFAULT ''",
        "ALTER TABLE hanzi_chars ADD COLUMN IF NOT EXISTS svg_strokes JSON DEFAULT '[]'::json",
        "ALTER TABLE hanzi_chars ALTER COLUMN char TYPE VARCHAR(8)",
        "ALTER TABLE hanzi_chars ALTER COLUMN pinyin TYPE VARCHAR(64)",
        "ALTER TABLE hanzi_chars ALTER COLUMN radical TYPE VARCHAR(16)",
        "ALTER TABLE hanzi_chars ALTER COLUMN decomposition TYPE VARCHAR(128)",
        "ALTER TABLE hanzi_chars ALTER COLUMN meaning_vi TYPE TEXT",
        "ALTER TABLE vocab_items ALTER COLUMN pinyin TYPE VARCHAR(256)",
        "ALTER TABLE vocab_items ALTER COLUMN meaning_vi TYPE TEXT",
        "ALTER TABLE vocab_items ALTER COLUMN meaning_en TYPE TEXT",
    ]
    with engine.begin() as conn:
        for s in stmts:
            conn.execute(text(s))


@asynccontextmanager
async def lifespan(_app: FastAPI):
    Base.metadata.create_all(bind=engine)
    _ensure_postgres_columns()
    if settings.auto_seed_hsk1:
        db = SessionLocal()
        try:
            seed_initial_data(db)
            seed_phase5_content(db)
        finally:
            db.close()
    yield


app = FastAPI(
    title="Chinese Learning App API",
    version="1.2.0",
    description="Offline-First Chinese Learning Backend (Auth, 150-word HSK1, Mandarin Audio, SM-2 SRS, Sync, Billing).",
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

_static_dir = Path(__file__).resolve().parent.parent / "static"
_static_dir.mkdir(parents=True, exist_ok=True)
app.mount("/static", StaticFiles(directory=str(_static_dir)), name="static")

app.include_router(auth.router)
app.include_router(courses.router)
app.include_router(srs.router)
app.include_router(sync.router)
app.include_router(billing.router)
app.include_router(gamification.router)
app.include_router(content.router)
app.include_router(ai_games.router)
app.include_router(social_learning.router)


@app.get("/health", tags=["system"])
def healthcheck():
    return {"status": "ok", "service": "chinese-app-api", "version": "1.7.0"}
