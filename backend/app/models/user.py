"""User-related Pydantic schemas."""

from __future__ import annotations

from datetime import datetime

from pydantic import BaseModel, EmailStr, Field


# ── Request schemas ──────────────────────────────────────────────────────────
class UserRegisterRequest(BaseModel):
    email: EmailStr
    username: str = Field(min_length=3, max_length=30, pattern=r"^[a-zA-Z0-9_]+$")
    password: str = Field(min_length=8, max_length=128)
    display_name: str = Field(min_length=1, max_length=50)


class UserLoginRequest(BaseModel):
    email: EmailStr
    password: str


# ── Response schemas ─────────────────────────────────────────────────────────
class UserResponse(BaseModel):
    id: str
    email: str
    username: str
    display_name: str
    avatar_url: str | None = None
    is_online: bool = False
    last_seen: datetime | None = None
    created_at: datetime


class UserSearchResponse(BaseModel):
    id: str
    username: str
    display_name: str
    avatar_url: str | None = None
    is_online: bool = False


# ── Internal DB document helper ──────────────────────────────────────────────
class UserInDB(BaseModel):
    """Represents the full user document as stored in MongoDB."""

    id: str
    email: str
    username: str
    display_name: str
    hashed_password: str
    avatar_url: str | None = None
    is_online: bool = False
    last_seen: datetime | None = None
    created_at: datetime
