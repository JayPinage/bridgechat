"""FastAPI application entry-point."""

from __future__ import annotations

from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from fastapi.staticfiles import StaticFiles

from app.core.config import settings
from app.core.database import close_mongo_connection, connect_to_mongo
from app.routers import auth, chats, uploads, users, ws


# ── Lifespan ─────────────────────────────────────────────────────────────────
@asynccontextmanager
async def lifespan(app: FastAPI):
    Path(settings.upload_dir).mkdir(parents=True, exist_ok=True)
    await connect_to_mongo()
    yield
    await close_mongo_connection()


# ── App ──────────────────────────────────────────────────────────────────────
app = FastAPI(
    title="BridgeChat API",
    version="1.0.0",
    lifespan=lifespan,
)

# ── CORS ─────────────────────────────────────────────────────────────────────
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# ── Routers ──────────────────────────────────────────────────────────────────
app.include_router(auth.router)
app.include_router(users.router)
app.include_router(chats.router)
app.include_router(uploads.router)
app.include_router(ws.router)

# ── Static Uploads (mounted AFTER uploads router so POST /uploads/image works) ──
Path(settings.upload_dir).mkdir(parents=True, exist_ok=True)
app.mount(
    f"/{settings.upload_dir}",
    StaticFiles(directory=settings.upload_dir),
    name="uploads",
)


# ── Global error handler ────────────────────────────────────────────────────
@app.exception_handler(Exception)
async def global_exception_handler(request: Request, exc: Exception):
    """Catch-all so unhandled errors still return a consistent JSON shape."""
    return JSONResponse(
        status_code=500,
        content={"detail": "Internal server error"},
    )


# ── Health check ─────────────────────────────────────────────────────────────
@app.get("/health")
async def health():
    return {"status": "ok"}
