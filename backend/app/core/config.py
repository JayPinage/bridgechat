"""Application configuration loaded from environment variables."""

from __future__ import annotations

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Central app settings – every value can be overridden via env vars or `.env`.

    Uses the `CHAT_` prefix so system env vars like DEBUG don't collide.
    """

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        env_prefix="CHAT_",
        case_sensitive=False,
    )

    # ── MongoDB ──────────────────────────────────────────────────────────
    mongodb_uri: str = "mongodb://localhost:27017"
    mongodb_db_name: str = "chat_app"

    # ── JWT ──────────────────────────────────────────────────────────────
    jwt_secret_key: str = Field(
        default="dev-secret-key-change-in-production-min-32-chars!!",
        min_length=32,
    )
    jwt_refresh_secret_key: str = Field(
        default="dev-refresh-secret-key-change-in-production-32!!",
        min_length=32,
    )
    jwt_algorithm: str = "HS256"
    access_token_expire_minutes: int = 15
    refresh_token_expire_days: int = 7

    # ── CORS ─────────────────────────────────────────────────────────────
    cors_origins: list[str] = [
        "http://localhost:3000",
        "http://localhost:8080",
        "http://10.0.2.2:8000",
    ]

    # ── Server ───────────────────────────────────────────────────────────
    host: str = "0.0.0.0"
    port: int = 8000
    debug: bool = False

    # ── Uploads ──────────────────────────────────────────────────────────
    upload_dir: str = "uploads"
    max_upload_size_mb: int = 10


settings = Settings()  # type: ignore[call-arg]
