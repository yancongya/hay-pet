import os
from contextlib import asynccontextmanager
from pathlib import Path
from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, JSONResponse
from .config import settings
from .database import engine, SessionLocal, Base
from .migrations.runtime_schema import ensure_runtime_schema
from .bootstrap import get_or_create_jwt_secret
from .bootstrap_admin import bootstrap_admin
from .api import (
    auth,
    pets,
    weights,
    expenses,
    events,
    photos,
    ai,
    ai_chat,
    pats,
    mcp_calls,
    devices,
    health,
    pet_config,
    tags,
    storage_stats,
    logs,
    media_access,
    account_settings,
)
from .routers import sync, ws, backup, export, data_transfer
from .services.backup.scheduler import backup_scheduler

# Bootstrap: 获取或创建 JWT_SECRET
jwt_secret = get_or_create_jwt_secret(settings.DATA_DIR)
os.environ["JWT_SECRET"] = jwt_secret

# Create tables
Base.metadata.create_all(bind=engine)
ensure_runtime_schema(engine)

# Bootstrap admin user
db = SessionLocal()
try:
    bootstrap_admin(db, settings.DATA_DIR)
finally:
    db.close()

@asynccontextmanager
async def lifespan(_: FastAPI):
    backup_scheduler.start()
    try:
        yield
    finally:
        backup_scheduler.stop()


app = FastAPI(title="Hay!Pet API", version="2.0.0", lifespan=lifespan)

# CORS
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.CORS_ORIGINS,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)
app.add_middleware(media_access.PrivateMediaMiddleware)

# Routes
app.include_router(health.router)
app.include_router(auth.router)
app.include_router(pets.router)
app.include_router(weights.router)
app.include_router(expenses.router)
app.include_router(events.router)
app.include_router(photos.router)
app.include_router(photos.media_router)
app.include_router(media_access.router)
app.include_router(account_settings.router)
app.include_router(ai.router)
app.include_router(ai_chat.router)
app.include_router(pats.router)
app.include_router(mcp_calls.router)
app.include_router(devices.router)
app.include_router(pet_config.router)
app.include_router(tags.router)
app.include_router(storage_stats.router)
app.include_router(storage_stats.admin_router)
app.include_router(logs.router)
app.include_router(sync.router)
app.include_router(sync.router, prefix="/api/v1")
app.include_router(ws.router)
app.include_router(backup.router, prefix="/api/v1/admin")
app.include_router(export.router)
app.include_router(data_transfer.router)

# Mount MCP server
if os.getenv("HAYPET_DISABLE_MCP") != "1":
    from .mcp.server import app as mcp_app

    app.mount("/api/v1/mcp", mcp_app)

# Static files & SPA
static_dir = Path(settings.WEB_STATIC_DIR)
uploads_dir = Path(settings.DATA_DIR) / "uploads"
uploads_dir.mkdir(parents=True, exist_ok=True)


def _static_file(full_path: str) -> Path | None:
    if (full_path.startswith("/") or "\\" in full_path
            or any(part in {".", ".."} for part in full_path.split("/"))):
        return None
    try:
        file_path = (static_dir / full_path).resolve()
        media_root = (Path(settings.DATA_DIR) / "uploads").resolve()
        in_media = str(file_path).casefold().startswith(str(media_root).casefold() + os.sep)
        if (file_path.is_relative_to(static_dir.resolve())
                and not in_media and not file_path.is_relative_to(media_root)
                and file_path.is_file() and file_path.stat().st_nlink == 1):
            return file_path
    except (OSError, RuntimeError, ValueError):
        pass
    return None


@app.get("/", include_in_schema=False)
def serve_root():
    """Serve index.html for root"""
    index_file = _static_file("index.html")
    if index_file is not None:
        return FileResponse(index_file)
    return JSONResponse({"message": "Hay!Pet API", "version": "2.0.0"})


@app.get("/{full_path:path}", include_in_schema=False)
def serve_spa(full_path: str):
    """Serve SPA - 所有非 API 路径返回 index.html"""
    # 保护路径：API、文档、健康检查
    protected_prefixes = ("api/", "docs", "redoc", "openapi.json", "healthz", "ready", "ws", "uploads")
    if any(full_path.casefold().startswith(p) for p in protected_prefixes):
        return JSONResponse({"detail": "Not Found"}, status_code=404)

    # 尝试返回静态文件
    if (full_path.startswith("/") or "\\" in full_path
            or any(part in {".", ".."} for part in full_path.split("/"))):
        return JSONResponse({"detail": "Not Found"}, status_code=404)
    file_path = _static_file(full_path)
    if file_path is not None:
        return FileResponse(file_path)

    # Fallback 到 index.html（SPA 路由）
    index_file = _static_file("index.html")
    if index_file is not None:
        return FileResponse(index_file)

    return JSONResponse({"detail": "Not Found"}, status_code=404)
