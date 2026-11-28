"""Tests for auth endpoints: register, login, refresh, protected routes."""

from __future__ import annotations

import pytest
from httpx import AsyncClient


pytestmark = pytest.mark.asyncio


# ═══════════════════════════════════════════════════════════════════════════
# Registration
# ═══════════════════════════════════════════════════════════════════════════
class TestRegister:
    async def test_register_success(self, client: AsyncClient):
        resp = await client.post(
            "/auth/register",
            json={
                "email": "alice@example.com",
                "username": "alice",
                "password": "StrongPass1!",
                "display_name": "Alice",
            },
        )
        assert resp.status_code == 201
        data = resp.json()
        assert "access_token" in data
        assert "refresh_token" in data
        assert data["user"]["email"] == "alice@example.com"
        assert data["user"]["username"] == "alice"

    async def test_register_duplicate_email(self, client: AsyncClient):
        payload = {
            "email": "dup@example.com",
            "username": "user1",
            "password": "StrongPass1!",
            "display_name": "User 1",
        }
        await client.post("/auth/register", json=payload)
        payload["username"] = "user2"
        resp = await client.post("/auth/register", json=payload)
        assert resp.status_code == 409
        assert "Email already registered" in resp.json()["detail"]

    async def test_register_duplicate_username(self, client: AsyncClient):
        payload = {
            "email": "one@example.com",
            "username": "sameuser",
            "password": "StrongPass1!",
            "display_name": "One",
        }
        await client.post("/auth/register", json=payload)
        payload["email"] = "two@example.com"
        resp = await client.post("/auth/register", json=payload)
        assert resp.status_code == 409
        assert "Username already taken" in resp.json()["detail"]

    async def test_register_weak_password(self, client: AsyncClient):
        resp = await client.post(
            "/auth/register",
            json={
                "email": "weak@example.com",
                "username": "weakuser",
                "password": "short",
                "display_name": "Weak",
            },
        )
        assert resp.status_code == 422  # Pydantic validation

    async def test_register_invalid_email(self, client: AsyncClient):
        resp = await client.post(
            "/auth/register",
            json={
                "email": "not-an-email",
                "username": "badmail",
                "password": "StrongPass1!",
                "display_name": "Bad",
            },
        )
        assert resp.status_code == 422

    async def test_register_invalid_username(self, client: AsyncClient):
        resp = await client.post(
            "/auth/register",
            json={
                "email": "valid@example.com",
                "username": "ab",  # too short
                "password": "StrongPass1!",
                "display_name": "Short",
            },
        )
        assert resp.status_code == 422


# ═══════════════════════════════════════════════════════════════════════════
# Login
# ═══════════════════════════════════════════════════════════════════════════
class TestLogin:
    async def test_login_success(self, client: AsyncClient):
        await client.post(
            "/auth/register",
            json={
                "email": "login@example.com",
                "username": "loginuser",
                "password": "StrongPass1!",
                "display_name": "Login User",
            },
        )
        resp = await client.post(
            "/auth/login",
            json={"email": "login@example.com", "password": "StrongPass1!"},
        )
        assert resp.status_code == 200
        data = resp.json()
        assert "access_token" in data
        assert "refresh_token" in data
        assert data["user"]["email"] == "login@example.com"

    async def test_login_wrong_password(self, client: AsyncClient):
        await client.post(
            "/auth/register",
            json={
                "email": "wrong@example.com",
                "username": "wrongpw",
                "password": "StrongPass1!",
                "display_name": "Wrong",
            },
        )
        resp = await client.post(
            "/auth/login",
            json={"email": "wrong@example.com", "password": "badpassword"},
        )
        assert resp.status_code == 401

    async def test_login_nonexistent_user(self, client: AsyncClient):
        resp = await client.post(
            "/auth/login",
            json={"email": "ghost@example.com", "password": "StrongPass1!"},
        )
        assert resp.status_code == 401


# ═══════════════════════════════════════════════════════════════════════════
# Token Refresh
# ═══════════════════════════════════════════════════════════════════════════
class TestRefresh:
    async def test_refresh_success(self, client: AsyncClient):
        reg = await client.post(
            "/auth/register",
            json={
                "email": "refresh@example.com",
                "username": "refreshuser",
                "password": "StrongPass1!",
                "display_name": "Refresh",
            },
        )
        refresh_token = reg.json()["refresh_token"]
        resp = await client.post(
            "/auth/refresh",
            json={"refresh_token": refresh_token},
        )
        assert resp.status_code == 200
        data = resp.json()
        assert "access_token" in data
        assert "refresh_token" in data
        # The new refresh token should differ (rotation)
        assert data["refresh_token"] != refresh_token

    async def test_refresh_old_token_revoked(self, client: AsyncClient):
        """After rotation the old refresh token must be rejected."""
        reg = await client.post(
            "/auth/register",
            json={
                "email": "rotate@example.com",
                "username": "rotateuser",
                "password": "StrongPass1!",
                "display_name": "Rotate",
            },
        )
        old_refresh = reg.json()["refresh_token"]
        # Rotate once
        await client.post("/auth/refresh", json={"refresh_token": old_refresh})
        # Try the old token again
        resp = await client.post("/auth/refresh", json={"refresh_token": old_refresh})
        assert resp.status_code == 401

    async def test_refresh_invalid_token(self, client: AsyncClient):
        resp = await client.post(
            "/auth/refresh",
            json={"refresh_token": "not.a.valid.token"},
        )
        assert resp.status_code == 401


# ═══════════════════════════════════════════════════════════════════════════
# Protected Routes
# ═══════════════════════════════════════════════════════════════════════════
class TestProtectedRoutes:
    async def test_get_me_authenticated(self, client: AsyncClient, auth_headers: dict):
        resp = await client.get("/users/me", headers=auth_headers)
        assert resp.status_code == 200
        assert resp.json()["email"] == "fixture@example.com"

    async def test_get_me_no_token(self, client: AsyncClient):
        resp = await client.get("/users/me")
        assert resp.status_code == 401

    async def test_get_me_bad_token(self, client: AsyncClient):
        resp = await client.get(
            "/users/me", headers={"Authorization": "Bearer bad.token.here"}
        )
        assert resp.status_code == 401

    async def test_search_users(self, client: AsyncClient, auth_headers: dict):
        # Register another user to find
        await client.post(
            "/auth/register",
            json={
                "email": "bob@example.com",
                "username": "bobuser",
                "password": "StrongPass1!",
                "display_name": "Bob",
            },
        )
        resp = await client.get("/users/search?q=bob", headers=auth_headers)
        assert resp.status_code == 200
        results = resp.json()
        assert len(results) >= 1
        assert results[0]["username"] == "bobuser"

    async def test_search_excludes_self(self, client: AsyncClient, auth_headers: dict):
        """The search should not return the requesting user."""
        resp = await client.get("/users/search?q=fixtureuser", headers=auth_headers)
        assert resp.status_code == 200
        ids = [u["username"] for u in resp.json()]
        assert "fixtureuser" not in ids


# ═══════════════════════════════════════════════════════════════════════════
# Logout
# ═══════════════════════════════════════════════════════════════════════════
class TestLogout:
    async def test_logout_revokes_tokens(self, client: AsyncClient):
        reg = await client.post(
            "/auth/register",
            json={
                "email": "logout@example.com",
                "username": "logoutuser",
                "password": "StrongPass1!",
                "display_name": "Logout",
            },
        )
        data = reg.json()
        headers = {"Authorization": f"Bearer {data['access_token']}"}
        refresh = data["refresh_token"]

        resp = await client.post("/auth/logout", headers=headers)
        assert resp.status_code == 200

        # Refresh token should now be invalid
        resp = await client.post("/auth/refresh", json={"refresh_token": refresh})
        assert resp.status_code == 401
