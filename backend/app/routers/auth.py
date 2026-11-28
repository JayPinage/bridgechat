"""Auth router – register, login, refresh, logout."""

from __future__ import annotations

from fastapi import APIRouter, Depends, status

from app.core.security import get_current_user
from app.models.token import MessageResponse, RefreshTokenRequest, TokenResponse
from app.models.user import UserLoginRequest, UserRegisterRequest, UserResponse
from app.services.auth_service import AuthService

router = APIRouter(prefix="/auth", tags=["auth"])


def _auth_service() -> AuthService:
    return AuthService()


class AuthTokenWithUserResponse(TokenResponse):
    user: UserResponse


@router.post(
    "/register",
    response_model=AuthTokenWithUserResponse,
    status_code=status.HTTP_201_CREATED,
)
async def register(
    body: UserRegisterRequest,
    svc: AuthService = Depends(_auth_service),
):
    return await svc.register(
        email=body.email,
        username=body.username,
        display_name=body.display_name,
        password=body.password,
    )


@router.post("/login", response_model=AuthTokenWithUserResponse)
async def login(
    body: UserLoginRequest,
    svc: AuthService = Depends(_auth_service),
):
    return await svc.login(email=body.email, password=body.password)


@router.post("/refresh", response_model=TokenResponse)
async def refresh(
    body: RefreshTokenRequest,
    svc: AuthService = Depends(_auth_service),
):
    return await svc.refresh(refresh_token_raw=body.refresh_token)


@router.post("/logout", response_model=MessageResponse)
async def logout(
    current_user: dict = Depends(get_current_user),
    svc: AuthService = Depends(_auth_service),
):
    await svc.logout(user_id=current_user["id"])
    return MessageResponse(message="Logged out successfully")
