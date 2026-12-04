import os
from dataclasses import dataclass
from pathlib import Path


def _load_dotenv() -> None:
    for candidate in (Path(".env"), Path("../.env")):
        if candidate.is_file():
            for line in candidate.read_text(encoding="utf-8").splitlines():
                line = line.strip()
                if not line or line.startswith("#") or "=" not in line:
                    continue
                k, v = line.split("=", 1)
                os.environ.setdefault(k.strip(), v.strip())
            break


_load_dotenv()


@dataclass(frozen=True)
class Settings:
    database_url: str = os.getenv("DATABASE_URL", "sqlite:///./chinese_app_local.db")
    jwt_secret: str = os.getenv(
        "JWT_SECRET",
        "dev_secret_change_in_production_64_chars_minimum_length_123456",
    )
    jwt_access_expire_minutes: int = int(os.getenv("JWT_ACCESS_EXPIRE_MINUTES", "60"))
    jwt_refresh_expire_days: int = int(os.getenv("JWT_REFRESH_EXPIRE_DAYS", "30"))
    auto_seed_hsk1: bool = os.getenv("AUTO_SEED_HSK1", "true").lower() in ("1", "true", "yes")
    llm_base_url: str = os.getenv("LLM_BASE_URL", "https://api.openai.com/v1").rstrip("/")
    llm_api_key: str = os.getenv("LLM_API_KEY", "").strip()
    llm_model: str = os.getenv("LLM_MODEL", "gpt-4o-mini").strip()
    llm_timeout_seconds: int = int(os.getenv("LLM_TIMEOUT_SECONDS", "20"))
    google_client_id: str = os.getenv("GOOGLE_CLIENT_ID", "").strip()


settings = Settings()
