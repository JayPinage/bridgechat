"""MongoDB access layer for chats."""

from __future__ import annotations

from datetime import datetime, timezone

from bson import ObjectId

from app.core.database import get_database


class ChatRepository:
    """Encapsulates all MongoDB operations for the `chats` collection."""

    def _collection(self):
        return get_database().chats

    @staticmethod
    def _doc_to_dict(doc: dict) -> dict:
        doc["id"] = str(doc.pop("_id"))
        return doc

    async def find_by_id(self, chat_id: str) -> dict | None:
        if not ObjectId.is_valid(chat_id):
            return None
        doc = await self._collection().find_one({"_id": ObjectId(chat_id)})
        return self._doc_to_dict(doc) if doc else None

    async def find_direct_chat(self, user_id_1: str, user_id_2: str) -> dict | None:
        """Return existing 1-to-1 chat between two users, if any."""
        sorted_ids = sorted([user_id_1, user_id_2])
        doc = await self._collection().find_one(
            {"participants": sorted_ids, "is_group": {"$ne": True}}
        )
        return self._doc_to_dict(doc) if doc else None

    async def create_direct_chat(self, user_id_1: str, user_id_2: str) -> dict:
        sorted_ids = sorted([user_id_1, user_id_2])
        now = datetime.now(timezone.utc)
        doc = {
            "participants": sorted_ids,
            "is_group": False,
            "last_message": None,
            "unread_counts": {user_id_1: 0, user_id_2: 0},
            "created_at": now,
            "updated_at": now,
        }
        result = await self._collection().insert_one(doc)
        doc["_id"] = result.inserted_id
        return self._doc_to_dict(doc)

    async def get_user_chats(self, user_id: str) -> list[dict]:
        cursor = (
            self._collection()
            .find({"participants": user_id})
            .sort("updated_at", -1)
        )
        return [self._doc_to_dict(doc) async for doc in cursor]

    async def update_last_message(
        self,
        chat_id: str,
        message: dict,
        increment_unread_for: list[str],
    ) -> None:
        now = message["created_at"]
        last_msg_preview = {
            "id": message["id"],
            "sender_id": message["sender_id"],
            "content": (
                message["content"]
                if message.get("message_type", "text") == "text"
                else "📷 Photo"
            ),
            "message_type": message.get("message_type", "text"),
            "status": message.get("status", "sent"),
            "created_at": now,
        }
        update_ops: dict = {
            "$set": {
                "last_message": last_msg_preview,
                "updated_at": now,
            }
        }
        if increment_unread_for:
            update_ops["$inc"] = {
                f"unread_counts.{uid}": 1 for uid in increment_unread_for
            }
        await self._collection().update_one(
            {"_id": ObjectId(chat_id)},
            update_ops,
        )

    async def reset_unread(self, chat_id: str, user_id: str) -> None:
        await self._collection().update_one(
            {"_id": ObjectId(chat_id)},
            {"$set": {f"unread_counts.{user_id}": 0}},
        )

    async def update_last_message_status(self, chat_id: str, status: str) -> None:
        await self._collection().update_one(
            {"_id": ObjectId(chat_id), "last_message": {"$ne": None}},
            {"$set": {"last_message.status": status}},
        )
