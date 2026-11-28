"""User router – profile and search."""

from __future__ import annotations

from fastapi import APIRouter, Depends, Query

from app.core.security import get_current_user
from app.models.user import UserResponse, UserSearchResponse
from app.services.user_service import UserService

router = APIRouter(prefix="/users", tags=["users"])


def _user_service() -> UserService:
    return UserService()


@router.get("/me", response_model=UserResponse)
async def get_me(
    current_user: dict = Depends(get_current_user),
    svc: UserService = Depends(_user_service),
):
    return await svc.get_profile(current_user)


@router.get("/search", response_model=list[UserSearchResponse])
async def search_users(
    q: str = Query(min_length=1, max_length=50),
    current_user: dict = Depends(get_current_user),
    svc: UserService = Depends(_user_service),
):
    return await svc.search_users(query=q, current_user_id=current_user["id"])
