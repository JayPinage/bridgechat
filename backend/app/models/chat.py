"""Chat-related Pydantic schemas."""

from __future__ import annotations

from datetime import datetime

from pydantic import BaseModel, Field


class CreateChatRequest(BaseModel):
    participant_id: str = Field(min_length=1)


class ChatParticipantResponse(BaseModel):
    id: str
    username: str
    display_name: str
    avatar_url: str | None = None
    is_online: bool = False
    last_seen: datetime | None = None


class LastMessagePreview(BaseModel):
    id: str
    sender_id: str
    content: str
    message_type: str = "text"
    status: str = "sent"
    created_at: datetime


class ChatResponse(BaseModel):
    id: str
    participants: list[ChatParticipantResponse]
    last_message: LastMessagePreview | None = None
    unread_count: int = 0
    created_at: datetime
    updated_at: datetime
