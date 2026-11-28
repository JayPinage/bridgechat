"""Business logic for user operations."""

from __future__ import annotations

from app.repositories.user_repository import UserRepository


class UserService:
    def __init__(self) -> None:
        self.user_repo = UserRepository()

    async def get_profile(self, user: dict) -> dict:
        """Return sanitised public profile from the authenticated user dict."""
        return {
            "id": user["id"],
            "email": user["email"],
            "username": user["username"],
            "display_name": user["display_name"],
            "avatar_url": user.get("avatar_url"),
            "is_online": user.get("is_online", False),
            "last_seen": user.get("last_seen"),
            "created_at": user["created_at"],
        }

    async def search_users(self, query: str, current_user_id: str) -> list[dict]:
        """Search users by username, excluding the caller."""
        users = await self.user_repo.search_by_username(query)
        return [
            {
                "id": u["id"],
                "username": u["username"],
                "display_name": u["display_name"],
                "avatar_url": u.get("avatar_url"),
                "is_online": u.get("is_online", False),
            }
            for u in users
            if u["id"] != current_user_id
        ]
