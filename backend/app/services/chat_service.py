"""Business logic for chats."""

from __future__ import annotations

from fastapi import HTTPException, status

from app.repositories.chat_repository import ChatRepository
from app.repositories.user_repository import UserRepository


class ChatService:
    def __init__(self) -> None:
        self.chat_repo = ChatRepository()
        self.user_repo = UserRepository()

    async def verify_membership(self, chat_id: str, user_id: str) -> dict:
        """Ensure chat exists and `user_id` is a participant."""
        chat = await self.chat_repo.find_by_id(chat_id)
        if chat is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Chat not found",
            )
        if user_id not in chat["participants"]:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="You do not have access to this chat",
            )
        return chat

    async def create_or_get_direct_chat(
        self,
        current_user_id: str,
        target_user_id: str,
    ) -> dict:
        if current_user_id == target_user_id:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Cannot create a chat with yourself",
            )

        target_user = await self.user_repo.find_by_id(target_user_id)
        if target_user is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Target user not found",
            )

        existing = await self.chat_repo.find_direct_chat(
            current_user_id, target_user_id
        )
        if existing is not None:
            return await self._hydrate_chat(existing, current_user_id)

        created = await self.chat_repo.create_direct_chat(
            current_user_id, target_user_id
        )
        return await self._hydrate_chat(created, current_user_id)

    async def list_user_chats(self, current_user_id: str) -> list[dict]:
        chats = await self.chat_repo.get_user_chats(current_user_id)
        return [await self._hydrate_chat(c, current_user_id) for c in chats]

    async def _hydrate_chat(self, chat: dict, current_user_id: str) -> dict:
        participants = []
        for uid in chat["participants"]:
            user = await self.user_repo.find_by_id(uid)
            if user:
                participants.append(
                    {
                        "id": user["id"],
                        "username": user["username"],
                        "display_name": user["display_name"],
                        "avatar_url": user.get("avatar_url"),
                        "is_online": user.get("is_online", False),
                        "last_seen": user.get("last_seen"),
                    }
                )

        unread_counts = chat.get("unread_counts") or {}
        return {
            "id": chat["id"],
            "participants": participants,
            "last_message": chat.get("last_message"),
            "unread_count": unread_counts.get(current_user_id, 0),
            "created_at": chat["created_at"],
            "updated_at": chat["updated_at"],
        }
