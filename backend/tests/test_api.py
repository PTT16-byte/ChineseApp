import asyncio
import os
from pathlib import Path

import httpx

_tmp_db = Path(__file__).resolve().parent.parent / "test_chinese_app.db"
if _tmp_db.exists():
    _tmp_db.unlink()
os.environ["DATABASE_URL"] = f"sqlite:///{_tmp_db.as_posix()}"
os.environ["AUTO_SEED_HSK1"] = "true"

from app.database import Base, SessionLocal, engine  # noqa: E402
from app.main import app  # noqa: E402
from app.seed import seed_initial_data  # noqa: E402


async def _run_e2e():
    Base.metadata.create_all(bind=engine)
    db = SessionLocal()
    try:
        seed_initial_data(db)
    finally:
        db.close()

    transport = httpx.ASGITransport(app=app)
    async with httpx.AsyncClient(transport=transport, base_url="http://test") as client:
        # 1. Health check
        r = await client.get("/health")
        assert r.status_code == 200
        assert r.json()["status"] == "ok"

        # 2. Guest login
        r = await client.post("/v1/auth/guest", json={"display_name": "Operator", "ui_lang": "vi"})
        assert r.status_code == 200
        tokens = r.json()
        headers = {"Authorization": f"Bearer {tokens['access_token']}"}
        assert tokens["user"]["tier"] == "free"

        # 3. Fetch full 10-unit HSK1 course tree
        r = await client.get("/v1/courses/course_hsk1_vi/tree", headers=headers)
        assert r.status_code == 200
        tree = r.json()
        assert len(tree["sections"]) == 2
        total_units = sum(len(s["units"]) for s in tree["sections"])
        assert total_units == 10

        # 4. Free lesson accessible with audio_url, premium unit 10 gated (403)
        r = await client.get("/v1/lessons/unit_1_greetings_l1", headers=headers)
        assert r.status_code == 200
        qs = r.json()["questions"]
        assert len(qs) == 5
        assert qs[0]["audio_url"].startswith("/static/audio/")

        r = await client.get("/v1/lessons/unit_10_daily_life_l1", headers=headers)
        assert r.status_code == 403

        # 5. Offline-first batch sync push
        r = await client.post(
            "/v1/sync/push",
            headers=headers,
            json={
                "lessons": [{"lesson_id": "unit_1_greetings_l1", "accuracy": 1.0, "xp_earned": 20}],
                "srs_reviews": [{"vocab_id": "v_1_1", "rating": 3}],
                "study_date": "2026-12-04",
            },
        )
        assert r.status_code == 200
        sync_res = r.json()
        assert "unit_1_greetings_l1" in sync_res["completed_lesson_ids"]
        assert sync_res["user"]["xp"] == 25

        # 6. Billing unlocks premium unit 10
        r = await client.post(
            "/v1/billing/verify",
            headers=headers,
            json={"provider": "google_play", "product_id": "premium_1m", "purchase_token": "gp_tok_v120"},
        )
        assert r.status_code == 200
        assert (await client.get("/v1/lessons/unit_10_daily_life_l1", headers=headers)).status_code == 200

        # 7. Full 150 HSK1 vocab & 20 Hanzi
        vocabs = (await client.get("/v1/vocab?hsk_level=1")).json()
        assert len(vocabs) == 150
        assert vocabs[0]["audio_url"].startswith("/static/audio/")
        assert len((await client.get("/v1/hanzi?hsk_level=1")).json()) == 20


def test_full_end_to_end_flow():
    asyncio.run(_run_e2e())
