"""MongoDB access layer for users."""

from __future__ import annotations

from datetime import datetime, timezone

from bson import ObjectId

from app.core.database import get_database


class UserRepository:
    """Encapsulates all direct MongoDB operations for the `users` collection."""

    def _collection(self):
        return get_database().users

    # ── Helpers ──────────────────────────────────────────────────────────
    @staticmethod
    def _doc_to_dict(doc: dict) -> dict:
        """Normalise a raw Mongo document – map `_id` → `id` as str."""
        if doc is None:
            return None  # type: ignore[return-value]
        doc["id"] = str(doc.pop("_id"))
        return doc

    # ── CRUD ─────────────────────────────────────────────────────────────
    async def create(
        self,
        email: str,
        username: str,
        display_name: str,
        hashed_password: str,
    ) -> dict:
        doc = {
            "email": email,
            "username": username,
            "display_name": display_name,
            "hashed_password": hashed_password,
            "avatar_url": None,
            "is_online": False,
            "last_seen": None,
            "created_at": datetime.now(timezone.utc),
        }
        result = await self._collection().insert_one(doc)
        doc["_id"] = result.inserted_id
        return self._doc_to_dict(doc)

    async def find_by_id(self, user_id: str) -> dict | None:
        if not ObjectId.is_valid(user_id):
            return None
        doc = await self._collection().find_one({"_id": ObjectId(user_id)})
        return self._doc_to_dict(doc) if doc else None

    async def find_by_email(self, email: str) -> dict | None:
        doc = await self._collection().find_one({"email": email})
        return self._doc_to_dict(doc) if doc else None

    async def find_by_username(self, username: str) -> dict | None:
        doc = await self._collection().find_one({"username": username})
        return self._doc_to_dict(doc) if doc else None

    async def search_by_username(self, query: str, limit: int = 20) -> list[dict]:
        cursor = self._collection().find(
            {"username": {"$regex": query, "$options": "i"}},
        ).limit(limit)
        return [self._doc_to_dict(doc) async for doc in cursor]

    async def set_online(self, user_id: str, online: bool) -> None:
        update: dict = {"$set": {"is_online": online}}
        if not online:
            update["$set"]["last_seen"] = datetime.now(timezone.utc)
        await self._collection().update_one(
            {"_id": ObjectId(user_id)},
            update,
        )
