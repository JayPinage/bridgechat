"""WebSocket real-time router (/ws?token=<access_token>)."""

from __future__ import annotations

import asyncio
from datetime import datetime, timezone
from typing import Any

from fastapi import APIRouter, HTTPException, Query, WebSocket, WebSocketDisconnect, status

from app.core.security import decode_access_token
from app.repositories.chat_repository import ChatRepository
from app.repositories.user_repository import UserRepository
from app.services.chat_service import ChatService
from app.services.message_service import MessageService
from app.services.ws_manager import connection_manager

router = APIRouter(tags=["websocket"])

HEARTBEAT_INTERVAL_SECONDS = 30


def _serialize_message(msg: dict[str, Any]) -> dict[str, Any]:
    created_at = msg["created_at"]
    return {
        "id": msg["id"],
        "chat_id": msg["chat_id"],
        "sender_id": msg["sender_id"],
        "content": msg["content"],
        "message_type": msg.get("message_type", "text"),
        "media_url": msg.get("media_url"),
        "status": msg.get("status", "sent"),
        "temp_id": msg.get("temp_id"),
        "created_at": created_at.isoformat() if hasattr(created_at, "isoformat") else created_at,
    }


async def _get_peer_user_ids(user_id: str) -> list[str]:
    chat_repo = ChatRepository()
    chats = await chat_repo.get_user_chats(user_id)
    peers: set[str] = set()
    for chat in chats:
        for pid in chat.get("participants", []):
            if pid != user_id:
                peers.add(pid)
    return list(peers)


async def _broadcast_presence(user_id: str, is_online: bool) -> None:
    peers = await _get_peer_user_ids(user_id)
    if not peers:
        return
    last_seen = None if is_online else datetime.now(timezone.utc).isoformat()
    await connection_manager.broadcast_to_users(
        peers,
        {
            "type": "presence",
            "user_id": user_id,
            "is_online": is_online,
            "last_seen": last_seen,
        },
    )


async def _heartbeat_loop(websocket: WebSocket) -> None:
    """Send periodic server ping events so idle connections stay healthy."""
    while True:
        await asyncio.sleep(HEARTBEAT_INTERVAL_SECONDS)
        await websocket.send_json(
            {
                "type": "ping",
                "timestamp": datetime.now(timezone.utc).isoformat(),
            }
        )


@router.websocket("/ws")
async def websocket_endpoint(
    websocket: WebSocket,
    token: str = Query(...),
) -> None:
    # ── Authenticate before accepting ─────────────────────────────────────
    try:
        payload = decode_access_token(token)
        user_id: str | None = payload.get("sub")
        if not user_id:
            await websocket.close(code=status.WS_1008_POLICY_VIOLATION)
            return
        user_repo = UserRepository()
        user = await user_repo.find_by_id(user_id)
        if user is None:
            await websocket.close(code=status.WS_1008_POLICY_VIOLATION)
            return
    except HTTPException:
        await websocket.close(code=status.WS_1008_POLICY_VIOLATION)
        return

    # ── Accept & mark online ──────────────────────────────────────────────
    became_online = await connection_manager.connect(user_id, websocket)
    if became_online:
        await user_repo.set_online(user_id, True)
        await _broadcast_presence(user_id, True)

    heartbeat_task = asyncio.create_task(_heartbeat_loop(websocket))
    chat_service = ChatService()
    message_service = MessageService()

    try:
        while True:
            data = await websocket.receive_json()
            event_type = data.get("type")

            if event_type == "ping":
                await websocket.send_json(
                    {
                        "type": "pong",
                        "timestamp": datetime.now(timezone.utc).isoformat(),
                    }
                )
            elif event_type == "pong":
                continue

            elif event_type == "send_message":
                chat_id = data.get("chat_id", "")
                content = data.get("content", "")
                message_type = data.get("message_type", "text")
                media_url = data.get("media_url")
                temp_id = data.get("temp_id")

                try:
                    chat = await chat_service.verify_membership(chat_id, user_id)
                    other_online = any(
                        connection_manager.is_user_online(uid)
                        for uid in chat["participants"]
                        if uid != user_id
                    )
                    initial_status = "delivered" if other_online else "sent"
                    saved = await message_service.send_message(
                        chat_id=chat_id,
                        sender_id=user_id,
                        content=content,
                        message_type=message_type,
                        media_url=media_url,
                        temp_id=temp_id,
                        initial_status=initial_status,
                    )
                    await connection_manager.broadcast_to_users(
                        chat["participants"],
                        {
                            "type": "new_message",
                            "message": _serialize_message(saved),
                        },
                    )
                except HTTPException as exc:
                    await websocket.send_json(
                        {
                            "type": "error",
                            "detail": exc.detail,
                            "temp_id": temp_id,
                        }
                    )

            elif event_type in ("typing_start", "typing_stop"):
                chat_id = data.get("chat_id", "")
                try:
                    chat = await chat_service.verify_membership(chat_id, user_id)
                    await connection_manager.broadcast_to_users(
                        chat["participants"],
                        {
                            "type": "typing",
                            "chat_id": chat_id,
                            "user_id": user_id,
                            "is_typing": event_type == "typing_start",
                        },
                        exclude_user_id=user_id,
                    )
                except HTTPException:
                    pass

            elif event_type == "mark_read":
                chat_id = data.get("chat_id", "")
                try:
                    chat = await chat_service.verify_membership(chat_id, user_id)
                    updated_ids = await message_service.mark_read(chat_id, user_id)
                    if updated_ids:
                        await connection_manager.broadcast_to_users(
                            chat["participants"],
                            {
                                "type": "message_read",
                                "chat_id": chat_id,
                                "reader_id": user_id,
                                "message_ids": updated_ids,
                            },
                        )
                except HTTPException:
                    pass

            else:
                await websocket.send_json(
                    {
                        "type": "error",
                        "detail": f"Unknown event type: {event_type}",
                    }
                )
    except WebSocketDisconnect:
        pass
    except Exception:
        pass
    finally:
        heartbeat_task.cancel()
        went_offline = await connection_manager.disconnect(user_id, websocket)
        if went_offline:
            await user_repo.set_online(user_id, False)
            await _broadcast_presence(user_id, False)
