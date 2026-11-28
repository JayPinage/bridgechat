"""MongoDB access layer for refresh tokens."""

from __future__ import annotations

from datetime import datetime, timedelta, timezone

from bson import ObjectId

from app.core.config import settings
from app.core.database import get_database



class TokenRepository:
    """Encapsulates all MongoDB operations for the `refresh_tokens` collection."""

    def _collection(self):
        return get_database().refresh_tokens

    async def create(self, user_id: str, token_hash: str) -> dict:
        doc = {
            "user_id": user_id,
            "token_hash": token_hash,
            "expires_at": datetime.now(timezone.utc)
            + timedelta(days=settings.refresh_token_expire_days),
            "created_at": datetime.now(timezone.utc),
        }
        result = await self._collection().insert_one(doc)
        doc["id"] = str(result.inserted_id)
        return doc

    async def find_by_user_id(self, user_id: str) -> list[dict]:
        cursor = self._collection().find({"user_id": user_id})
        docs: list[dict] = []
        async for doc in cursor:
            doc["id"] = str(doc.pop("_id"))
            docs.append(doc)
        return docs

    async def delete_by_user_id(self, user_id: str) -> int:
        """Delete **all** refresh tokens for a user (logout from all devices)."""
        result = await self._collection().delete_many({"user_id": user_id})
        return result.deleted_count

    async def delete_one(self, token_id: str) -> bool:
        result = await self._collection().delete_one({"_id": ObjectId(token_id)})
        return result.deleted_count > 0

    async def delete_by_hash(self, user_id: str, token_hash: str) -> bool:
        """Delete a specific refresh token by its hash."""
        result = await self._collection().delete_one(
            {"user_id": user_id, "token_hash": token_hash}
        )
        return result.deleted_count > 0
