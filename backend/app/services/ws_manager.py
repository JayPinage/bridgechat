"""WebSocket ConnectionManager with a swappable abstract interface for future Redis pub/sub."""

from __future__ import annotations

import asyncio
from abc import ABC, abstractmethod
from collections import defaultdict
from typing import Any

from fastapi import WebSocket


class BaseConnectionManager(ABC):
    """Abstract interface for WebSocket connection & pub/sub management.

    Swap `InMemoryConnectionManager` for a Redis-backed implementation when
    scaling horizontally across multiple FastAPI worker instances.
    """

    @abstractmethod
    async def connect(self, user_id: str, websocket: WebSocket) -> bool:
        """Register a WebSocket for `user_id`. Returns True if this is the user's first active connection."""

    @abstractmethod
    async def disconnect(self, user_id: str, websocket: WebSocket) -> bool:
        """Remove a WebSocket for `user_id`. Returns True if the user now has zero active connections."""

    @abstractmethod
    def is_user_online(self, user_id: str) -> bool:
        """Return True if `user_id` has at least one active connection."""

    @abstractmethod
    async def send_to_user(self, user_id: str, payload: dict[str, Any]) -> None:
        """Deliver a JSON event to all active devices of `user_id`."""

    @abstractmethod
    async def broadcast_to_users(
        self,
        user_ids: list[str],
        payload: dict[str, Any],
        exclude_user_id: str | None = None,
    ) -> None:
        """Deliver a JSON event to multiple users."""


class InMemoryConnectionManager(BaseConnectionManager):
    """Single-instance in-memory connection manager supporting multiple devices per user."""

    def __init__(self) -> None:
        self._connections: dict[str, set[WebSocket]] = defaultdict(set)
        self._lock = asyncio.Lock()

    async def connect(self, user_id: str, websocket: WebSocket) -> bool:
        await websocket.accept()
        async with self._lock:
            was_offline = len(self._connections[user_id]) == 0
            self._connections[user_id].add(websocket)
            return was_offline

    async def disconnect(self, user_id: str, websocket: WebSocket) -> bool:
        async with self._lock:
            sockets = self._connections.get(user_id)
            if not sockets:
                return True
            sockets.discard(websocket)
            if not sockets:
                self._connections.pop(user_id, None)
                return True
            return False

    def is_user_online(self, user_id: str) -> bool:
        return len(self._connections.get(user_id, ())) > 0

    async def send_to_user(self, user_id: str, payload: dict[str, Any]) -> None:
        sockets = list(self._connections.get(user_id, ()))
        dead_sockets: list[WebSocket] = []
        for ws in sockets:
            try:
                await ws.send_json(payload)
            except Exception:
                dead_sockets.append(ws)
        for ws in dead_sockets:
            await self.disconnect(user_id, ws)

    async def broadcast_to_users(
        self,
        user_ids: list[str],
        payload: dict[str, Any],
        exclude_user_id: str | None = None,
    ) -> None:
        targets = [uid for uid in set(user_ids) if uid != exclude_user_id]
        await asyncio.gather(
            *(self.send_to_user(uid, payload) for uid in targets),
            return_exceptions=True,
        )


connection_manager: BaseConnectionManager = InMemoryConnectionManager()
