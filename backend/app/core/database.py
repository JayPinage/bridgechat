"""MongoDB async connection via motor."""

from __future__ import annotations

from motor.motor_asyncio import AsyncIOMotorClient, AsyncIOMotorDatabase

from app.core.config import settings

_client: AsyncIOMotorClient | None = None
_db: AsyncIOMotorDatabase | None = None


async def connect_to_mongo() -> None:
    """Open the Motor client and create required indexes."""
    global _client, _db
    _client = AsyncIOMotorClient(settings.mongodb_uri)
    _db = _client[settings.mongodb_db_name]

    # ── Indexes ──────────────────────────────────────────────────────────
    await _db.users.create_index("email", unique=True)
    await _db.users.create_index("username", unique=True)
    await _db.chats.create_index([("participants", 1), ("updated_at", -1)])
    await _db.messages.create_index([("chat_id", 1), ("created_at", -1)])
    await _db.refresh_tokens.create_index("user_id")
    await _db.refresh_tokens.create_index("expires_at", expireAfterSeconds=0)


async def close_mongo_connection() -> None:
    """Shut the Motor client down."""
    global _client, _db
    if _client is not None:
        _client.close()
        _client = None
        _db = None


def get_database() -> AsyncIOMotorDatabase:
    """Return the active database handle. Raise if not connected."""
    if _db is None:
        raise RuntimeError("Database not initialised – call connect_to_mongo() first")
    return _db
