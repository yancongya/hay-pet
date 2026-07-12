import io
import json
import zipfile
from pathlib import PurePosixPath
from typing import Any

from fastapi import HTTPException

MAX_ARCHIVE_ENTRIES = 10_000
MAX_UNCOMPRESSED_BYTES = 512 * 1024 * 1024
MAX_COMPRESSION_RATIO = 200
MAX_JSON_BYTES = 32 * 1024 * 1024
IMPORT_COLLECTIONS = ("pets", "weights", "expenses", "events", "photos", "tags")


def _safe_member_name(name: str) -> bool:
    path = PurePosixPath(name.replace("\\", "/"))
    return bool(name) and not path.is_absolute() and ".." not in path.parts


def _validate_archive(archive: zipfile.ZipFile) -> None:
    entries = archive.infolist()
    if len(entries) > MAX_ARCHIVE_ENTRIES:
        raise HTTPException(status_code=413, detail="ZIP 条目数超过限制")
    total = 0
    for entry in entries:
        if not _safe_member_name(entry.filename):
            raise HTTPException(status_code=400, detail="ZIP 包含不安全路径")
        total += entry.file_size
        if total > MAX_UNCOMPRESSED_BYTES:
            raise HTTPException(status_code=413, detail="ZIP 解压后大小超过限制")
        if entry.file_size > 0 and entry.compress_size == 0:
            raise HTTPException(status_code=413, detail="ZIP 压缩比异常")
        if entry.compress_size and entry.file_size / entry.compress_size > MAX_COMPRESSION_RATIO:
            raise HTTPException(status_code=413, detail="ZIP 压缩比超过限制")


def decode_import_package(filename: str, content: bytes) -> tuple[dict[str, Any], zipfile.ZipFile | None]:
    archive: zipfile.ZipFile | None = None
    try:
        if filename.lower().endswith(".zip"):
            archive = zipfile.ZipFile(io.BytesIO(content))
            _validate_archive(archive)
            try:
                info = archive.getinfo("haypet-data.json")
            except KeyError as error:
                raise HTTPException(status_code=400, detail="ZIP 中缺少 haypet-data.json") from error
            if info.file_size > MAX_JSON_BYTES:
                raise HTTPException(status_code=413, detail="导入 JSON 超过限制")
            raw = archive.read(info)
        else:
            if len(content) > MAX_JSON_BYTES:
                raise HTTPException(status_code=413, detail="导入 JSON 超过限制")
            raw = content
        payload = json.loads(raw)
        if not isinstance(payload, dict):
            raise HTTPException(status_code=400, detail="导入内容必须是 JSON 对象")
        for key in IMPORT_COLLECTIONS:
            rows = payload.get(key, [])
            if not isinstance(rows, list) or any(not isinstance(row, dict) for row in rows):
                raise HTTPException(status_code=400, detail=f"{key} 必须是对象数组")
        return payload, archive
    except (json.JSONDecodeError, UnicodeDecodeError, zipfile.BadZipFile) as error:
        if archive:
            archive.close()
        raise HTTPException(status_code=400, detail="不是有效的 Hay!Pet JSON/ZIP") from error
    except Exception:
        if archive:
            archive.close()
        raise
