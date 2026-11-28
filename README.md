# BridgeChat

A production-quality, real-time 1-to-1 chat application built with **Flutter (`flutter_bloc`)**, **FastAPI**, **MongoDB (`motor`)**, **JWT Auth**, and **WebSockets**.

---

## Architecture

```mermaid
flowchart LR
    subgraph Mobile["Flutter App (mobile/bridgechat)"]
        UI["Pages & Widgets"] --> Blocs["AuthBloc / ChatListBloc / ChatRoomBloc"]
        Blocs --> Dio["DioClient + AuthInterceptor"]
        Blocs --> WSClient["WebSocketService (Exponential Backoff)"]
    end

    subgraph Backend["FastAPI Backend (backend/)"]
        Routers["REST & WS Routers"] --> Services["Auth / User / Chat / Message Services"]
        Services --> Repos["MongoDB Repositories (Motor)"]
        Routers --> WSManager["BaseConnectionManager (InMemoryConnectionManager)"]
    end

    Dio -->|HTTP/JSON + JWT| Routers
    WSClient <-->|WebSocket /ws| Routers
    Repos <-->|Async| MongoDB[(MongoDB)]
```

---

## Project Structure

```text
chat_app/
├── backend/
│   ├── app/
│   │   ├── core/          # config.py, database.py, security.py
│   │   ├── models/        # Pydantic schemas (user, token, chat, message, errors)
│   │   ├── repositories/  # Async Motor MongoDB access layer
│   │   ├── routers/       # auth, users, chats, uploads, ws
│   │   ├── services/      # Business logic + ws_manager.py
│   │   └── main.py        # FastAPI app, CORS, static /uploads
│   ├── Dockerfile
│   ├── requirements.txt
│   └── .env.example
├── mobile/bridgechat/
│   └── lib/
│       ├── core/          # constants, di, network, router, theme, utils
│       └── features/      # auth, chats, chat_room, profile
└── docker-compose.yml
```

---

## Setup & Running

### 1. Backend (Docker Compose)

```bash
cp backend/.env.example backend/.env
# Edit backend/.env with strong secrets
docker compose up --build
```

### 2. Backend (Local Python)

```bash
cd backend
pip install -r requirements.txt
cp .env.example .env
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

### 3. Flutter Mobile App

```bash
cd mobile/bridgechat
flutter pub get
# Android emulator defaults to http://10.0.2.2:8000
flutter run
# Or override the backend URL:
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000
```

---

## Environment Variables (`backend/.env`)

| Variable | Default | Description |
|---|---|---|
| `CHAT_MONGODB_URI` | `mongodb://localhost:27017` | MongoDB connection string |
| `CHAT_MONGODB_DB_NAME` | `chat_app` | Database name |
| `CHAT_JWT_SECRET_KEY` | — | Secret for 15-min access JWTs (min 32 chars) |
| `CHAT_JWT_REFRESH_SECRET_KEY` | — | Secret for 7-day refresh JWTs (min 32 chars) |
| `CHAT_ACCESS_TOKEN_EXPIRE_MINUTES` | `15` | Access token TTL |
| `CHAT_REFRESH_TOKEN_EXPIRE_DAYS` | `7` | Refresh token TTL |
| `CHAT_CORS_ORIGINS` | `["http://localhost:3000","http://localhost:8080"]` | Allowed CORS origins |
| `CHAT_UPLOAD_DIR` | `uploads` | Directory for uploaded images |
| `CHAT_MAX_UPLOAD_SIZE_MB` | `10` | Max image upload size in MB |

---

## REST API Overview

| Method | Endpoint | Auth | Description |
|---|---|---|---|
| `POST` | `/auth/register` | No | Register a new user and return token pair |
| `POST` | `/auth/login` | No | Authenticate and return token pair |
| `POST` | `/auth/refresh` | No | Rotate refresh token and issue new pair |
| `POST` | `/auth/logout` | Yes | Revoke all refresh tokens for current user |
| `GET` | `/users/me` | Yes | Get current user profile |
| `GET` | `/users/search?q=` | Yes | Search users by username |
| `POST` | `/chats` | Yes | Create or return existing 1-to-1 chat |
| `GET` | `/chats` | Yes | List user's chats with last message & unread count |
| `GET` | `/chats/{chat_id}/messages` | Yes | Cursor-paginated messages (`?before=&limit=30`) |
| `POST` | `/chats/{chat_id}/messages` | Yes | Send a text or image message via REST |
| `POST` | `/chats/{chat_id}/read` | Yes | Mark chat messages as read |
| `POST` | `/uploads/image` | Yes | Upload image (`jpeg`, `png`, `webp`, `gif`) |

---

## WebSocket Event Protocol (`/ws?token=<access_token>`)

| Direction | `type` | Payload Fields | Description |
|---|---|---|---|
| Client → Server | `send_message` | `chat_id`, `content`, `message_type`, `media_url?`, `temp_id?` | Persist & broadcast a message |
| Client → Server | `typing_start` | `chat_id` | Notify other participant typing started |
| Client → Server | `typing_stop` | `chat_id` | Notify other participant typing stopped |
| Client → Server | `mark_read` | `chat_id` | Mark unread messages as read |
| Client → Server | `ping` | — | Client heartbeat |
| Server → Client | `new_message` | `message` | Broadcast persisted message (with `temp_id`) |
| Server → Client | `typing` | `chat_id`, `user_id`, `is_typing` | Typing indicator update |
| Server → Client | `message_read` | `chat_id`, `reader_id`, `message_ids` | Read receipt update |
| Server → Client | `presence` | `user_id`, `is_online`, `last_seen` | Online/offline status update |
| Server → Client | `ping` / `pong` | `timestamp` | Heartbeat keep-alive |
| Server → Client | `error` | `detail`, `temp_id?` | Error notification |

---

## Key Design Decisions

- **Swappable `BaseConnectionManager`**: `InMemoryConnectionManager` implements an abstract interface so Redis pub/sub can be dropped in for multi-worker horizontal scaling without changing router logic.
- **Persist-before-broadcast**: WebSocket messages are saved to MongoDB before broadcasting to participants, returning `temp_id` so the Flutter client reconciles optimistic UI bubbles seamlessly.
- **Single app-level `WebSocketService`**: Manages one socket per session with exponential backoff (1s–30s), automatic re-authentication on token refresh, and a broadcast stream consumed by `ChatListBloc` and `ChatRoomBloc`.
- **Concurrent refresh guard**: `DioClient`'s `_AuthInterceptor` uses a shared `Completer<bool>` so simultaneous `401` responses trigger only one `/auth/refresh` call.
