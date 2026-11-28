"""Message-related Pydantic schemas."""

from __future__ import annotations

from datetime import datetime
from enum import Enum

from pydantic import BaseModel, Field


class MessageType(str, Enum):
    TEXT = "text"
    IMAGE = "image"


class MessageStatus(str, Enum):
    SENT = "sent"
    DELIVERED = "delivered"
    READ = "read"


class SendMessageRequest(BaseModel):
    content: str = Field(default="", max_length=4000)
    message_type: MessageType = MessageType.TEXT
    media_url: str | None = None
    temp_id: str | None = None


class MessageResponse(BaseModel):
    id: str
    chat_id: str
    sender_id: str
    content: str
    message_type: MessageType = MessageType.TEXT
    media_url: str | None = None
    status: MessageStatus = MessageStatus.SENT
    temp_id: str | None = None
    created_at: datetime


class PaginatedMessagesResponse(BaseModel):
    items: list[MessageResponse]
    next_cursor: str | None = None
    has_more: bool = False


class ImageUploadResponse(BaseModel):
    url: str
    filename: str
    size_bytes: int
    content_type: str
