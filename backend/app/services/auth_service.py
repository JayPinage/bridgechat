"""Business logic for authentication."""

from __future__ import annotations

from fastapi import HTTPException, status

from app.core.security import (
    create_access_token,
    create_refresh_token,
    decode_refresh_token,
    hash_password,
    hash_token,
    verify_password,
    verify_token_hash,
)
from app.repositories.token_repository import TokenRepository
from app.repositories.user_repository import UserRepository


class AuthService:
    """Stateless service – every method receives its dependencies."""

    def __init__(self) -> None:
        self.user_repo = UserRepository()
        self.token_repo = TokenRepository()

    # ── Register ─────────────────────────────────────────────────────────
    async def register(
        self,
        email: str,
        username: str,
        display_name: str,
        password: str,
    ) -> dict:
        # Check duplicates
        if await self.user_repo.find_by_email(email):
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Email already registered",
            )
        if await self.user_repo.find_by_username(username):
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Username already taken",
            )

        hashed = hash_password(password)
        user = await self.user_repo.create(
            email=email,
            username=username,
            display_name=display_name,
            hashed_password=hashed,
        )
        return await self._generate_tokens(user)

    # ── Login ────────────────────────────────────────────────────────────
    async def login(self, email: str, password: str) -> dict:
        user = await self.user_repo.find_by_email(email)
        if user is None or not verify_password(password, user["hashed_password"]):
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid email or password",
            )
        return await self._generate_tokens(user)

    # ── Refresh ──────────────────────────────────────────────────────────
    async def refresh(self, refresh_token_raw: str) -> dict:
        payload = decode_refresh_token(refresh_token_raw)
        user_id: str = payload["sub"]

        # Verify the token exists in DB (hash-match)
        stored_tokens = await self.token_repo.find_by_user_id(user_id)
        matched_token: dict | None = None
        token_hash = hash_token(refresh_token_raw)
        for t in stored_tokens:
            if t["token_hash"] == token_hash:
                matched_token = t
                break

        if matched_token is None:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Refresh token not recognised – please log in again",
            )

        # Rotate: delete the old token, issue a new pair
        await self.token_repo.delete_by_hash(user_id, matched_token["token_hash"])

        user = await self.user_repo.find_by_id(user_id)
        if user is None:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="User not found",
            )
        return await self._generate_tokens(user)

    # ── Logout ───────────────────────────────────────────────────────────
    async def logout(self, user_id: str) -> None:
        """Revoke all refresh tokens for the user."""
        await self.token_repo.delete_by_user_id(user_id)

    # ── Private helpers ──────────────────────────────────────────────────
    async def _generate_tokens(self, user: dict) -> dict:
        access = create_access_token(user["id"])
        refresh = create_refresh_token(user["id"])

        # Store hashed refresh token (SHA-256, not bcrypt)
        await self.token_repo.create(
            user_id=user["id"],
            token_hash=hash_token(refresh),
        )

        return {
            "access_token": access,
            "refresh_token": refresh,
            "token_type": "bearer",
            "user": {
                "id": user["id"],
                "email": user["email"],
                "username": user["username"],
                "display_name": user["display_name"],
                "avatar_url": user.get("avatar_url"),
                "is_online": user.get("is_online", False),
                "last_seen": user.get("last_seen"),
                "created_at": user["created_at"],
            },
        }
