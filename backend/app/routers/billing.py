from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import SubscriptionReceipt, User
from app.schemas import EntitlementOut, PlanOut, VerifyPurchaseRequest
from app.security import get_current_user

router = APIRouter(prefix="/v1/billing", tags=["billing"])

PLANS: dict[str, PlanOut] = {
    "premium_1m": PlanOut(product_id="premium_1m", tier="premium", name="Premium 1 Tháng", duration_days=30, price_vnd=99000),
    "premium_12m": PlanOut(product_id="premium_12m", tier="premium", name="Premium 1 Năm", duration_days=365, price_vnd=699000),
    "premium_plus_12m": PlanOut(product_id="premium_plus_12m", tier="premium_plus", name="Premium+ 1 Năm (AI + Đọc HSK)", duration_days=365, price_vnd=1199000),
}


@router.get("/plans", response_model=list[PlanOut])
def list_plans():
    return list(PLANS.values())


@router.get("/entitlement", response_model=EntitlementOut)
def get_entitlement(user: User = Depends(get_current_user)):
    now = datetime.now(timezone.utc)
    exp = user.tier_expires_at
    if exp and exp.tzinfo is None:
        exp = exp.replace(tzinfo=timezone.utc)
    is_active = user.tier != "free" and (exp is None or exp > now)
    return EntitlementOut(
        tier=user.tier if is_active else "free",
        is_premium=is_active,
        expires_at=exp if is_active else None,
    )


@router.post("/verify", response_model=EntitlementOut)
def verify_purchase(
    body: VerifyPurchaseRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """
    Server-side entitlement activation endpoint.
    In production, plug Google Play Developer API (androidpublisher v3) or
    VietQR webhook verification before persisting the receipt.
    """
    plan = PLANS.get(body.product_id)
    if not plan:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Unknown product_id")

    existing = db.scalar(
        select(SubscriptionReceipt).where(SubscriptionReceipt.purchase_token == body.purchase_token)
    )
    if existing and existing.user_id != user.id:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Purchase token already claimed")

    now = datetime.now(timezone.utc)
    base_time = user.tier_expires_at if (user.tier_expires_at and user.tier_expires_at.replace(tzinfo=timezone.utc) > now) else now
    if base_time.tzinfo is None:
        base_time = base_time.replace(tzinfo=timezone.utc)
    new_expiry = base_time + timedelta(days=plan.duration_days)

    if not existing:
        db.add(
            SubscriptionReceipt(
                user_id=user.id,
                provider=body.provider,
                product_id=plan.product_id,
                purchase_token=body.purchase_token,
                status="active",
                expires_at=new_expiry,
            )
        )

    user.tier = plan.tier
    user.tier_expires_at = new_expiry
    db.commit()
    db.refresh(user)

    return EntitlementOut(tier=user.tier, is_premium=True, expires_at=user.tier_expires_at)
