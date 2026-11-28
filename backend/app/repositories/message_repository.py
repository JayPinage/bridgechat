"""MongoDB access layer for messages."""

from __future__ import annotations

from datetime import datetime, timezone

from bson import ObjectId

from app.core.database import get_database


class MessageRepository:
    """Encapsulates all MongoDB operations for the `messages` collection."""

    def _collection(self):
        return get_database().messages

    @staticmethod
    def _doc_to_dict(doc: dict) -> dict:
        doc["id"] = str(doc.pop("_id"))
        return doc

    async def create(
        self,
        chat_id: str,
        sender_id: str,
        content: str,
        message_type: str = "text",
        media_url: str | None = None,
        temp_id: str | None = None,
        status: str = "sent",
    ) -> dict:
        now = datetime.now(timezone.utc)
        doc = {
            "chat_id": chat_id,
            "sender_id": sender_id,
            "content": content,
            "message_type": message_type,
            "media_url": media_url,
            "status": status,
            "temp_id": temp_id,
            "created_at": now,
        }
        result = await self._collection().insert_one(doc)
        doc["_id"] = result.inserted_id
        return self._doc_to_dict(doc)

    async def find_by_id(self, message_id: str) -> dict | None:
        if not ObjectId.is_valid(message_id):
            return None
        doc = await self._collection().find_one({"_id": ObjectId(message_id)})
        return self._doc_to_dict(doc) if doc else None

    async def get_paginated(
        self,
        chat_id: str,
        before_id: str | None = None,
        limit: int = 30,
    ) -> tuple[list[dict], str | None, bool]:
        """Cursor-based pagination ordered newest-first.

        Returns `(items, next_cursor, has_more)`.
        """
        query: dict = {"chat_id": chat_id}
        if before_id:
            if not ObjectId.is_valid(before_id):
                return [], None, False
            query["_id"] = {"$lt": ObjectId(before_id)}

        cursor = (
            self._collection()
            .find(query)
            .sort("_id", -1)
            .limit(limit + 1)
        )
        docs = [self._doc_to_dict(doc) async for doc in cursor]

        has_more = len(docs) > limit
        items = docs[:limit]
        next_cursor = items[-1]["id"] if has_more and items else None
        return items, next_cursor, has_more

    async def update_status(self, message_id: str, status: str) -> None:
        if not ObjectId.is_valid(message_id):
            return
        await self._collection().update_one(
            {"_id": ObjectId(message_id)},
            {"$set": {"status": status}},
        )

    async def mark_chat_messages_read(self, chat_id: str, reader_id: str) -> list[str]:
        """Mark all unread messages from other users in `chat_id` as `read`.

        Returns the list of updated message IDs.
        """
        query = {
            "chat_id": chat_id,
            "sender_id": {"$ne": reader_id},
            "status": {"$ne": "read"},
        }
        cursor = self._collection().find(query, {"_id": 1})
        ids = [str(doc["_id"]) async for doc in cursor]
        if ids:
            object_ids = [ObjectId(mid) for mid in ids]
            await self._collection().update_many(
                {"_id": {"$in": object_ids}},
                {"$set": {"status": "read"}},
            )
        return ids
