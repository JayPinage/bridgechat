"""Business logic for messages."""

from __future__ import annotations

from fastapi import HTTPException, status

from app.repositories.chat_repository import ChatRepository
from app.repositories.message_repository import MessageRepository
from app.services.chat_service import ChatService


class MessageService:
    def __init__(self) -> None:
        self.message_repo = MessageRepository()
        self.chat_repo = ChatRepository()
        self.chat_service = ChatService()

    async def get_messages(
        self,
        chat_id: str,
        user_id: str,
        before: str | None = None,
        limit: int = 30,
    ) -> dict:
        await self.chat_service.verify_membership(chat_id, user_id)
        items, next_cursor, has_more = await self.message_repo.get_paginated(
            chat_id=chat_id,
            before_id=before,
            limit=limit,
        )
        return {
            "items": items,
            "next_cursor": next_cursor,
            "has_more": has_more,
        }

    async def send_message(
        self,
        chat_id: str,
        sender_id: str,
        content: str,
        message_type: str = "text",
        media_url: str | None = None,
        temp_id: str | None = None,
        initial_status: str = "sent",
    ) -> dict:
        chat = await self.chat_service.verify_membership(chat_id, sender_id)

        if message_type == "text" and not content.strip():
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Text message content cannot be empty",
            )
        if message_type == "image" and not media_url:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail="Image message requires media_url",
            )

        message = await self.message_repo.create(
            chat_id=chat_id,
            sender_id=sender_id,
            content=content.strip() if content else "",
            message_type=message_type,
            media_url=media_url,
            temp_id=temp_id,
            status=initial_status,
        )

        other_participants = [
            uid for uid in chat["participants"] if uid != sender_id
        ]
        await self.chat_repo.update_last_message(
            chat_id=chat_id,
            message=message,
            increment_unread_for=other_participants,
        )
        return message

    async def mark_read(self, chat_id: str, reader_id: str) -> list[str]:
        await self.chat_service.verify_membership(chat_id, reader_id)
        updated_ids = await self.message_repo.mark_chat_messages_read(
            chat_id=chat_id,
            reader_id=reader_id,
        )
        await self.chat_repo.reset_unread(chat_id, reader_id)
        if updated_ids:
            await self.chat_repo.update_last_message_status(chat_id, "read")
        return updated_ids
