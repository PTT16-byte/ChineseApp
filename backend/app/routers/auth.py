from datetime import datetime, timedelta, timezone
import random

import httpx
from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.config import settings
from app.database import get_db
from app.models import PasswordResetCode, RefreshToken, User
from app.schemas import (
    AuthTokenResponse,
    GuestAuthRequest,
    LoginRequest,
    RefreshRequest,
    RegisterRequest,
    UserOut,
)
from app.security import (
    create_access_token,
    create_refresh_token_raw,
    get_current_user,
    hash_password,
    hash_token,
    verify_password,
)

router = APIRouter(prefix="/v1/auth", tags=["auth"])


def _issue_tokens(db: Session, user: User) -> AuthTokenResponse:
    access = create_access_token(user.id)
    raw_refresh, token_hash, expires_at = create_refresh_token_raw()
    db.add(RefreshToken(user_id=user.id, token_hash=token_hash, expires_at=expires_at))
    db.commit()
    db.refresh(user)
    return AuthTokenResponse(
        access_token=access,
        refresh_token=raw_refresh,
        user=UserOut.model_validate(user),
    )


@router.post("/guest", response_model=AuthTokenResponse)
def guest_login(body: GuestAuthRequest, db: Session = Depends(get_db)):
    user = User(display_name=body.display_name, ui_lang=body.ui_lang, is_guest=True)
    db.add(user)
    db.flush()
    return _issue_tokens(db, user)


@router.post("/register", response_model=AuthTokenResponse, status_code=status.HTTP_201_CREATED)
def register(body: RegisterRequest, db: Session = Depends(get_db)):
    email_norm = body.email.strip().lower()
    existing = db.scalar(select(User).where(User.email == email_norm))
    if existing:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Email already registered")
    user = User(
        email=email_norm,
        password_hash=hash_password(body.password),
        display_name=body.display_name,
        ui_lang=body.ui_lang,
        is_guest=False,
    )
    db.add(user)
    db.flush()
    return _issue_tokens(db, user)


@router.post("/login", response_model=AuthTokenResponse)
def login(body: LoginRequest, db: Session = Depends(get_db)):
    email_norm = body.email.strip().lower()
    user = db.scalar(select(User).where(User.email == email_norm))
    if not user or not user.password_hash or not verify_password(body.password, user.password_hash):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid email or password")
    return _issue_tokens(db, user)


@router.post("/refresh", response_model=AuthTokenResponse)
def refresh_token(body: RefreshRequest, db: Session = Depends(get_db)):
    hashed = hash_token(body.refresh_token)
    rt = db.scalar(select(RefreshToken).where(RefreshToken.token_hash == hashed, RefreshToken.revoked.is_(False)))
    now = datetime.now(timezone.utc)
    if not rt or rt.expires_at.replace(tzinfo=timezone.utc) < now:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid or expired refresh token")
    rt.revoked = True
    user = db.get(User, rt.user_id)
    if not user:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="User not found")
    return _issue_tokens(db, user)


@router.get("/me", response_model=UserOut)
def get_me(user: User = Depends(get_current_user)):
    return UserOut.model_validate(user)


class UpdateProfileRequest(BaseModel):
    display_name: str = Field(min_length=1, max_length=120)


class ChangePasswordRequest(BaseModel):
    old_password: str = Field(min_length=1)
    new_password: str = Field(min_length=6, max_length=128)


class ForgotPasswordRequest(BaseModel):
    email: str


class ResetPasswordRequest(BaseModel):
    email: str
    code: str
    new_password: str = Field(min_length=6, max_length=128)


@router.patch("/profile", response_model=UserOut)
def update_profile(
    body: UpdateProfileRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    user.display_name = body.display_name.strip()
    db.add(user)
    db.commit()
    db.refresh(user)
    return UserOut.model_validate(user)


@router.post("/change-password")
def change_password(
    body: ChangePasswordRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if user.is_guest or not user.password_hash:
        raise HTTPException(status_code=400, detail="Tài khoản Khách chưa có mật khẩu. Hãy đăng ký tài khoản Email trước.")
    if not verify_password(body.old_password, user.password_hash):
        raise HTTPException(status_code=400, detail="Mật khẩu hiện tại không đúng.")
    user.password_hash = hash_password(body.new_password)
    db.add(user)
    db.commit()
    return {"ok": True, "message": "Đổi mật khẩu thành công!"}


@router.post("/forgot-password")
def forgot_password(body: ForgotPasswordRequest, db: Session = Depends(get_db)):
    email_norm = body.email.strip().lower()
    user = db.scalar(select(User).where(User.email == email_norm))
    if not user:
        raise HTTPException(status_code=404, detail="Email chưa được đăng ký trên hệ thống.")
    code = f"{random.randint(100000, 999999)}"
    rec = PasswordResetCode(
        email=email_norm,
        code=code,
        expires_at=datetime.now(timezone.utc) + timedelta(minutes=15),
    )
    db.add(rec)
    db.commit()
    return {
        "ok": True,
        "message": "Đã tạo mã khôi phục OTP (hiệu lực 15 phút).",
        "otp_preview": code,
    }


@router.post("/reset-password")
def reset_password(body: ResetPasswordRequest, db: Session = Depends(get_db)):
    email_norm = body.email.strip().lower()
    now = datetime.now(timezone.utc)
    rec = db.scalar(
        select(PasswordResetCode)
        .where(
            PasswordResetCode.email == email_norm,
            PasswordResetCode.code == body.code.strip(),
            PasswordResetCode.used.is_(False),
        )
        .order_by(PasswordResetCode.created_at.desc())
    )
    if not rec or rec.expires_at.replace(tzinfo=timezone.utc) < now:
        raise HTTPException(status_code=400, detail="Mã OTP không hợp lệ hoặc đã hết hạn.")
    user = db.scalar(select(User).where(User.email == email_norm))
    if not user:
        raise HTTPException(status_code=404, detail="Không tìm thấy tài khoản.")
    rec.used = True
    user.password_hash = hash_password(body.new_password)
    db.add_all([rec, user])
    db.commit()
    return {"ok": True, "message": "Đặt lại mật khẩu thành công! Bạn có thể đăng nhập ngay."}


class GoogleAuthRequest(BaseModel):
    id_token: str | None = None
    access_token: str | None = None
    ui_lang: str = "vi"


@router.get("/google/config")
def google_auth_config():
    return {
        "enabled": bool(settings.google_client_id),
        "web_client_id": settings.google_client_id,
    }


@router.post("/google", response_model=AuthTokenResponse)
def google_login(body: GoogleAuthRequest, db: Session = Depends(get_db)):
    info: dict = {}
    try:
        with httpx.Client(timeout=10.0) as client:
            if body.id_token:
                resp = client.get(
                    "https://oauth2.googleapis.com/tokeninfo",
                    params={"id_token": body.id_token},
                )
                if resp.status_code != 200:
                    raise HTTPException(status_code=401, detail="Google ID token không hợp lệ hoặc đã hết hạn.")
                info = resp.json()
                aud = str(info.get("aud", "")).strip()
                if settings.google_client_id and aud and aud != settings.google_client_id:
                    raise HTTPException(status_code=401, detail="Google OAuth Client ID không khớp với cấu hình server.")
            elif body.access_token:
                resp = client.get(
                    "https://www.googleapis.com/oauth2/v3/userinfo",
                    headers={"Authorization": f"Bearer {body.access_token}"},
                )
                if resp.status_code != 200:
                    raise HTTPException(status_code=401, detail="Google Access token không hợp lệ.")
                info = resp.json()
            else:
                raise HTTPException(status_code=400, detail="Thiếu Google token.")
    except HTTPException:
        raise
    except Exception as exc:
        raise HTTPException(status_code=502, detail=f"Không kết nối được Google OAuth: {exc}")

    email = str(info.get("email", "")).strip().lower()
    email_verified = str(info.get("email_verified", "true")).lower() == "true"

    if not email or not email_verified:
        raise HTTPException(status_code=401, detail="Tài khoản Google chưa xác minh email.")

    display_name = str(info.get("name") or email.split("@")[0]).strip()[:120]
    user = db.scalar(select(User).where(User.email == email))
    if not user:
        user = User(
            email=email,
            password_hash=None,
            display_name=display_name,
            ui_lang=body.ui_lang,
            is_guest=False,
        )
        db.add(user)
        db.flush()
    elif user.is_guest:
        user.is_guest = False
        if not user.display_name or user.display_name == "Học viên":
            user.display_name = display_name
        db.add(user)
        db.flush()

    return _issue_tokens(db, user)
