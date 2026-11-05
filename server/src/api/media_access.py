"""The only /uploads reader; source URLs stay canonical in stored records."""

import logging
import os
from pathlib import Path
import re
from urllib.parse import parse_qsl, unquote_plus, urlencode, urlsplit

from fastapi import APIRouter, Depends, HTTPException, Request, Response
from fastapi.responses import FileResponse
from fastapi.security import HTTPAuthorizationCredentials
from pydantic import BaseModel, ConfigDict, Field, StrictStr, field_validator
from sqlalchemy.orm import Session
from starlette.datastructures import MutableHeaders

from ..config import settings
from ..database import get_db
from ..models.user import User
from ..services import media_access as media
from ..utils.auth import authenticate_token, get_current_user, security


router = APIRouter(tags=["media"])
PRIVATE_HEADERS = {
    "Cache-Control": "private, no-store",
    "X-Content-Type-Options": "nosniff",
    "Referrer-Policy": "no-referrer",
    "Content-Security-Policy": "default-src 'none'; sandbox",
    "X-Frame-Options": "DENY",
}
_SAFE_TYPES = {
    ".jpg": "image/jpeg", ".jpeg": "image/jpeg", ".png": "image/png",
    ".webp": "image/webp", ".gif": "image/gif", ".heic": "image/heic",
    ".mp4": "video/mp4", ".mov": "video/quicktime", ".webm": "video/webm",
    ".avi": "video/x-msvideo", ".mkv": "video/x-matroska",
    ".mp3": "audio/mpeg", ".m4a": "audio/mp4", ".aac": "audio/aac",
    ".wav": "audio/wav", ".ogg": "audio/ogg", ".flac": "audio/flac",
}


class MediaAccessLogFilter(logging.Filter):
    _query_value = re.compile(r"([?&])([^=&#\s]+)=([^&#\s]*)")

    def filter(self, record):
        def redact(value):
            rendered = str(value)
            safe = self._query_value.sub(
                lambda match: (f"{match[1]}{match[2]}=[REDACTED]"
                               if unquote_plus(match[2]) == "access" else match[0]),
                rendered,
            )
            return safe if safe != rendered else value

        record.msg = redact(record.msg)
        if isinstance(record.args, dict):
            record.args = {key: redact(value) for key, value in record.args.items()}
        else:
            record.args = tuple(redact(value) for value in record.args)
        return True


class PrivateMediaMiddleware:
    def __init__(self, app):
        self.app = app
        for name in ("uvicorn.access", "httpx"):
            logger = logging.getLogger(name)
            if not any(isinstance(item, MediaAccessLogFilter) for item in logger.filters):
                logger.addFilter(MediaAccessLogFilter())

    async def __call__(self, scope, receive, send):
        if scope["type"] != "http":
            return await self.app(scope, receive, send)
        pairs = parse_qsl(scope.get("query_string", b"").decode("latin-1"), keep_blank_values=True)
        grants = [value for name, value in pairs if name == "access"]
        if grants:
            # Mutate the server's scope before its response-start access log.
            # Routes receive the captured value, never the redacted query string.
            scope["haypet.media_grants"] = grants
            scope["query_string"] = urlencode([
                (name, "[REDACTED]" if name == "access" else value) for name, value in pairs
            ]).encode("ascii")
        path = scope.get("path", "")
        private = path == "/uploads" or path.startswith("/uploads/") or path == "/api/v1/media/read-urls"

        async def send_private(message):
            if private and message["type"] == "http.response.start":
                headers = MutableHeaders(scope=message)
                headers.update(PRIVATE_HEADERS)
            await send(message)

        await self.app(scope, receive, send_private)


class MediaReadRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")
    paths: list[StrictStr] = Field(max_length=100)

    @field_validator("paths")
    @classmethod
    def canonical_paths(cls, paths: list[str]) -> list[str]:
        for path in paths:
            media.canonical_media_key(path)
        return list(dict.fromkeys(paths))


def _require_origin(request: Request) -> None:
    origin = request.headers.get("origin")
    allowed = {str(request.base_url).rstrip("/"), *settings.CORS_ORIGINS}
    if origin is not None and origin not in allowed:
        raise HTTPException(status_code=403, detail="Origin not allowed")
    if origin is None and request.headers.get("sec-fetch-site") in {"cross-site", "same-site"}:
        try:
            referer = urlsplit(request.headers.get("referer", ""))
            origin = f"{referer.scheme}://{referer.netloc}"
        except ValueError:
            origin = ""
        if origin not in allowed:
            raise HTTPException(status_code=403, detail="Origin not allowed")


class _DuplicateDescriptor:
    def __init__(self, descriptor: int):
        self.descriptor = descriptor

    def __index__(self) -> int:
        # builtin open()/AnyIO own this duplicate, including on Windows.
        return os.dup(self.descriptor)


class PrivateFileResponse(FileResponse):
    def __init__(self, descriptor: int, filename: str, media_type: str | None = None):
        self.descriptor = descriptor
        media_type = media_type or _SAFE_TYPES.get(Path(filename).suffix.lower())
        super().__init__(
            _DuplicateDescriptor(descriptor), filename=filename,
            stat_result=os.fstat(descriptor), headers=PRIVATE_HEADERS,
            media_type=media_type or "application/octet-stream",
            content_disposition_type="inline" if media_type else "attachment",
        )

    def generate_multipart(self, ranges, boundary, max_size, content_type):
        _, header = super().generate_multipart(ranges, boundary, max_size, content_type)
        # Starlette 0.52.1 undercounts the final multipart newline by one byte.
        length = sum(len(header(start, end)) + end - start + 1 for start, end in ranges)
        return length + len(f"\n--{boundary}--\n".encode("latin-1")), header

    async def __call__(self, scope, receive, send):
        # A server path-send optimization may outlive the pinned descriptor.
        scope = {**scope, "extensions": {
            key: value for key, value in scope.get("extensions", {}).items()
            if key != "http.response.pathsend"
        }}
        async def send_file(message):
            if message["type"] == "http.response.start":
                headers = MutableHeaders(scope=message)
                multipart = headers.get("content-range", "")
                if multipart.startswith("multipart/byteranges;"):
                    headers["content-type"] = multipart
                    del headers["content-range"]
            await send(message)

        try:
            await super().__call__(scope, receive, send_file)
        finally:
            os.close(self.descriptor)


@router.post("/api/v1/media/read-urls")
def read_urls(
    data: MediaReadRequest, request: Request, response: Response,
    user: User = Depends(get_current_user), db: Session = Depends(get_db),
):
    _require_origin(request)
    media.require_active_user(user)
    keys = [media.canonical_media_key(path) for path in data.paths]
    for key in keys:
        media.require_media_owner(db, user, key)
        descriptor, _ = media.prepare_media_source(key)
        os.close(descriptor)
    now = media.media_now()
    response.headers.update(PRIVATE_HEADERS)
    return {"items": [media.issue_read_grant(user, key, now) for key in keys]}


@router.api_route("/uploads/{key:path}", methods=["GET", "HEAD"], include_in_schema=False)
def read_media(
    key: str, request: Request,
    credentials: HTTPAuthorizationCredentials | None = Depends(security),
    db: Session = Depends(get_db),
):
    path = f"/uploads/{key}"
    try:
        media.canonical_media_key(path)
        if request.scope.get("raw_path", b"") != path.encode("ascii"):
            raise ValueError("Noncanonical request path")
    except ValueError:
        raise media.not_found() from None
    _require_origin(request)
    grants = request.scope.get("haypet.media_grants", [])
    if grants:
        if len(grants) != 1:
            raise media.invalid_grant()
        user = media.authenticate_read_grant(grants[0], key, db, media.media_now())
        if credentials is not None and authenticate_token(credentials.credentials, db).id != user.id:
            raise media.not_found()
    elif credentials is not None:
        user = authenticate_token(credentials.credentials, db)
    else:
        raise media.invalid_grant()
    media.require_media_owner(db, user, key)
    descriptor, media_type = media.prepare_media_source(key)
    return PrivateFileResponse(descriptor, key.rsplit("/", 1)[-1], media_type)
