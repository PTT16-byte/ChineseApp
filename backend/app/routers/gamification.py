from datetime import date, datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import (
    User,
    UserDailyQuestClaim,
    UserInventory,
    UserLessonProgress,
    UserSrsCard,
)
from app.security import get_current_user

router = APIRouter(prefix="/v1", tags=["gamification"])

SHOP_CATALOG = {
    "streak_freeze": {
        "item_code": "streak_freeze",
        "name": "Băng bảo vệ Streak",
        "description": "Tự động giữ chuỗi ngày học nếu bạn bỏ lỡ 1 ngày.",
        "price_coins": 50,
    },
    "double_xp": {
        "item_code": "double_xp",
        "name": "Tăng tốc x2 XP (30 phút)",
        "description": "Nhân đôi điểm XP cho tất cả bài học hoàn thành.",
        "price_coins": 80,
    },
}


class BuyItemRequest(BaseModel):
    item_code: str


def _compute_today_quests(db: Session, user: User) -> list[dict]:
    today_str = date.today().isoformat()
    start_of_day = datetime.now(timezone.utc).replace(hour=0, minute=0, second=0, microsecond=0)

    lessons_today = (
        db.scalar(
            select(func.count(UserLessonProgress.id)).where(
                UserLessonProgress.user_id == user.id,
                UserLessonProgress.updated_at >= start_of_day,
            )
        )
        or 0
    )
    srs_today = (
        db.scalar(
            select(func.count(UserSrsCard.id)).where(
                UserSrsCard.user_id == user.id,
                UserSrsCard.updated_at >= start_of_day,
            )
        )
        or 0
    )
    claimed_codes = set(
        db.scalars(
            select(UserDailyQuestClaim.quest_code).where(
                UserDailyQuestClaim.user_id == user.id,
                UserDailyQuestClaim.quest_date == today_str,
            )
        ).all()
    )

    xp_progress = min(40, lessons_today * 20 + srs_today * 5)
    return [
        {
            "quest_code": "complete_1_lesson",
            "title": "Hoàn thành 1 bài học",
            "progress": min(1, lessons_today),
            "target": 1,
            "reward_coins": 15,
            "claimed": "complete_1_lesson" in claimed_codes,
        },
        {
            "quest_code": "earn_40_xp",
            "title": "Đạt 40 điểm XP hôm nay",
            "progress": xp_progress,
            "target": 40,
            "reward_coins": 20,
            "claimed": "earn_40_xp" in claimed_codes,
        },
        {
            "quest_code": "review_5_srs",
            "title": "Ôn tập 5 thẻ từ vựng SRS",
            "progress": min(5, srs_today),
            "target": 5,
            "reward_coins": 15,
            "claimed": "review_5_srs" in claimed_codes,
        },
    ]


@router.get("/quests/today")
def get_today_quests(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return {
        "date": date.today().isoformat(),
        "coins": user.coins,
        "quests": _compute_today_quests(db, user),
    }


@router.post("/quests/{quest_code}/claim")
def claim_daily_quest(
    quest_code: str,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    quests = {q["quest_code"]: q for q in _compute_today_quests(db, user)}
    q = quests.get(quest_code)
    if not q:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Quest not found")
    if q["claimed"]:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Reward already claimed")
    if q["progress"] < q["target"]:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Quest not completed yet")

    today_str = date.today().isoformat()
    db.add(
        UserDailyQuestClaim(
            user_id=user.id,
            quest_date=today_str,
            quest_code=quest_code,
            reward_coins=q["reward_coins"],
        )
    )
    user.coins += q["reward_coins"]
    db.commit()
    db.refresh(user)
    return {"claimed": True, "reward_coins": q["reward_coins"], "coins": user.coins}


@router.get("/shop/items")
def get_shop_items(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    inv_rows = db.scalars(select(UserInventory).where(UserInventory.user_id == user.id)).all()
    inv_map = {r.item_code: r.quantity for r in inv_rows}
    items = []
    for code, meta in SHOP_CATALOG.items():
        items.append({**meta, "owned": inv_map.get(code, 0)})
    return {"coins": user.coins, "items": items}


@router.post("/shop/buy")
def buy_shop_item(
    body: BuyItemRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    meta = SHOP_CATALOG.get(body.item_code)
    if not meta:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Item not found")
    price = meta["price_coins"]
    if user.coins < price:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Không đủ Xu để mua vật phẩm này")

    user.coins -= price
    inv = db.scalar(
        select(UserInventory).where(
            UserInventory.user_id == user.id,
            UserInventory.item_code == body.item_code,
        )
    )
    if inv is None:
        inv = UserInventory(user_id=user.id, item_code=body.item_code, quantity=1)
        db.add(inv)
    else:
        inv.quantity += 1

    db.commit()
    db.refresh(user)
    return {"ok": True, "item_code": body.item_code, "owned": inv.quantity, "coins": user.coins}


@router.get("/streak/calendar")
def get_streak_calendar(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    rows = db.scalars(
        select(UserLessonProgress.completed_at).where(UserLessonProgress.user_id == user.id)
    ).all()
    studied_dates = sorted({dt.date().isoformat() for dt in rows if dt is not None})
    if user.last_study_date and user.last_study_date not in studied_dates:
        studied_dates.append(user.last_study_date)
        studied_dates.sort()
    return {
        "streak_days": user.streak_days,
        "last_study_date": user.last_study_date,
        "studied_dates": studied_dates,
    }
