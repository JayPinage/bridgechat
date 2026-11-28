"""Shared pytest fixtures for backend tests.

Uses mongomock-motor so tests run without a real MongoDB instance.
"""

from __future__ import annotations

from typing import AsyncGenerator

import pytest
import pytest_asyncio
from httpx import ASGITransport, AsyncClient
from mongomock_motor import AsyncMongoMockClient


@pytest_asyncio.fixture(autouse=True)
async def mock_db():
    """Swap the real Motor client for an in-memory mongomock client per test."""
    import app.core.database as db_module

    client = AsyncMongoMockClient()
    db = client["chat_app_test"]

    db_module._client = client
    db_module._db = db

    # Create indexes (mongomock supports basic indexes)
    await db.users.create_index("email", unique=True)
    await db.users.create_index("username", unique=True)
    await db.messages.create_index([("chat_id", 1), ("created_at", -1)])
    await db.refresh_tokens.create_index("user_id")

    yield db

    # Cleanup all collections between tests
    for name in await db.list_collection_names():
        await db[name].drop()

    client.close()


@pytest_asyncio.fixture
async def client(mock_db) -> AsyncGenerator[AsyncClient, None]:
    """Async HTTP client wired to the FastAPI app (no real server needed)."""
    from app.main import app

    transport = ASGITransport(app=app)
    async with AsyncClient(transport=transport, base_url="http://test") as ac:
        yield ac


# ── Helper: register + login a user, return headers ─────────────────────────
@pytest_asyncio.fixture
async def auth_headers(client: AsyncClient) -> dict[str, str]:
    """Create a user and return Authorization headers."""
    await client.post(
        "/auth/register",
        json={
            "email": "fixture@example.com",
            "username": "fixtureuser",
            "password": "Password123!",
            "display_name": "Fixture User",
        },
    )
    resp = await client.post(
        "/auth/login",
        json={
            "email": "fixture@example.com",
            "password": "Password123!",
        },
    )
    token = resp.json()["access_token"]
    return {"Authorization": f"Bearer {token}"}
