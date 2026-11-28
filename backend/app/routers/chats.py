"""Chat & message REST endpoints."""

from __future__ import annotations

from fastapi import APIRouter, Depends, Query, status

from app.core.security import get_current_user
from app.models.chat import ChatResponse, CreateChatRequest
from app.models.message import (
    MessageResponse,
    PaginatedMessagesResponse,
    SendMessageRequest,
)
from app.models.token import MessageResponse as SimpleMessageResponse
from app.services.chat_service import ChatService
from app.services.message_service import MessageService

router = APIRouter(prefix="/chats", tags=["chats"])


def _chat_service() -> ChatService:
    return ChatService()


def _message_service() -> MessageService:
    return MessageService()


@router.post("", response_model=ChatResponse, status_code=status.HTTP_201_CREATED)
async def create_or_get_chat(
    body: CreateChatRequest,
    current_user: dict = Depends(get_current_user),
    svc: ChatService = Depends(_chat_service),
):
    return await svc.create_or_get_direct_chat(
        current_user_id=current_user["id"],
        target_user_id=body.participant_id,
    )


@router.get("", response_model=list[ChatResponse])
async def list_chats(
    current_user: dict = Depends(get_current_user),
    svc: ChatService = Depends(_chat_service),
):
    return await svc.list_user_chats(current_user_id=current_user["id"])


@router.get("/{chat_id}/messages", response_model=PaginatedMessagesResponse)
async def get_chat_messages(
    chat_id: str,
    before: str | None = Query(default=None),
    limit: int = Query(default=30, ge=1, le=100),
    current_user: dict = Depends(get_current_user),
    svc: MessageService = Depends(_message_service),
):
    return await svc.get_messages(
        chat_id=chat_id,
        user_id=current_user["id"],
        before=before,
        limit=limit,
    )


@router.post(
    "/{chat_id}/messages",
    response_model=MessageResponse,
    status_code=status.HTTP_201_CREATED,
)
async def send_message(
    chat_id: str,
    body: SendMessageRequest,
    current_user: dict = Depends(get_current_user),
    svc: MessageService = Depends(_message_service),
):
    return await svc.send_message(
        chat_id=chat_id,
        sender_id=current_user["id"],
        content=body.content,
        message_type=body.message_type.value,
        media_url=body.media_url,
        temp_id=body.temp_id,
    )


@router.post("/{chat_id}/read", response_model=SimpleMessageResponse)
async def mark_chat_read(
    chat_id: str,
    current_user: dict = Depends(get_current_user),
    svc: MessageService = Depends(_message_service),
):
    await svc.mark_read(chat_id=chat_id, reader_id=current_user["id"])
    return SimpleMessageResponse(message="Messages marked as read")
