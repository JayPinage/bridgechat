"""Token-related Pydantic schemas."""

from __future__ import annotations

from datetime import datetime

from pydantic import BaseModel


# ── Request schemas ──────────────────────────────────────────────────────────
class RefreshTokenRequest(BaseModel):
    refresh_token: str


# ── Response schemas ─────────────────────────────────────────────────────────
class TokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"


class MessageResponse(BaseModel):
    """Generic single-message response."""
    message: str


# ── Internal DB document ────────────────────────────────────────────────────
class RefreshTokenInDB(BaseModel):
    id: str
    user_id: str
    token_hash: str
    expires_at: datetime
    created_at: datetime
