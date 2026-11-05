"""Durable, account/pet-scoped upload sessions and replayable completion."""

from contextlib import contextmanager
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import sqlite3
import tempfile
from typing import Callable
import uuid

from fastapi import HTTPException


UPLOAD_CHUNK_BYTES = 5 * 1024 * 1024
MAX_LEGACY_CHUNKS = 4096


def _sync_directory(path: Path) -> None:
    if os.name == "nt":
        return
    descriptor = os.open(path, os.O_RDONLY | os.O_DIRECTORY)
    try:
        os.fsync(descriptor)
    finally:
        os.close(descriptor)


def _mkdir(path: Path) -> None:
    if not path.exists():
        _mkdir(path.parent)
        path.mkdir(exist_ok=True)
        _sync_directory(path.parent)


def _atomic_write(path: Path, content: bytes) -> None:
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(dir=path.parent, prefix=".writing-", delete=False) as stream:
            temporary = Path(stream.name)
            stream.write(content)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary, path)
        _sync_directory(path.parent)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)


def _file_hash(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


class MediaUploadSessions:
    def __init__(self, data_dir: Path, user_id: str, pet_id: str):
        self.root = Path(data_dir) / "upload-sessions" / user_id / pet_id
        self.upload_dir = Path(data_dir) / "uploads" / user_id / pet_id
        self.user_id, self.pet_id = user_id, pet_id

    def directory(self, session_id: str) -> Path:
        if not re.fullmatch(r"[A-Za-z0-9]{1,64}", session_id):
            raise HTTPException(status_code=400, detail="Invalid upload session")
        return self.root / session_id

    @contextmanager
    def _locked(self, directory: Path, *, create: bool = False):
        if create:
            _mkdir(directory)
        elif not directory.is_dir():
            raise HTTPException(status_code=404, detail="Upload session not found")
        # Like sync push's BEGIN IMMEDIATE, SQLite serializes processes/threads.
        # A per-session database avoids global contention and any resident lock map.
        connection = sqlite3.connect(str(directory / ".lock.sqlite3"), timeout=30)
        try:
            try:
                connection.execute("BEGIN IMMEDIATE")
            except sqlite3.OperationalError as error:
                raise HTTPException(status_code=503, detail="Upload session is busy",
                                    headers={"Retry-After": "1"}) from error
            for temporary in directory.glob(".writing-*"):
                temporary.unlink(missing_ok=True)
            yield
        finally:
            connection.close()

    def _read(self, directory: Path) -> dict:
        path = directory / "session.json"
        if not path.is_file():
            raise HTTPException(status_code=404, detail="Upload session not found")
        return json.loads(path.read_text(encoding="utf-8"))

    def _write(self, directory: Path, metadata: dict) -> None:
        _atomic_write(directory / "session.json", json.dumps(metadata, allow_nan=False).encode("utf-8"))

    def _parts(self, directory: Path, metadata: dict) -> list[Path]:
        parts = sorted(directory.glob("*.part"), key=lambda path: int(path.stem))
        chunk_size = metadata.get("chunk_size", UPLOAD_CHUNK_BYTES)
        size = metadata["size_bytes"]
        count = (size + chunk_size - 1) // chunk_size
        for part in parts:
            index, length = int(part.stem), part.stat().st_size
            limit = count if metadata.get("upload_key") else min(size, MAX_LEGACY_CHUNKS)
            if not 0 <= index < limit or not 0 < length <= chunk_size:
                raise HTTPException(status_code=409, detail="Invalid stored upload chunk")
            if metadata.get("upload_key") and length != min(chunk_size, size - index * chunk_size):
                raise HTTPException(status_code=409, detail="Invalid stored upload chunk")
        if sum(part.stat().st_size for part in parts) > size:
            raise HTTPException(status_code=409, detail="Uploaded size exceeds session")
        return parts

    def _status(self, directory: Path, metadata: dict) -> dict:
        self._recover(directory, metadata)
        completed = metadata.get("state") == "completed"
        received = (sorted(int(index) for index in metadata["chunks"]) if completed else
                    [int(path.stem) for path in self._parts(directory, metadata)])
        return {
            "id": directory.name, "state": "completed" if completed else "uploading",
            "chunk_size": metadata.get("chunk_size", UPLOAD_CHUNK_BYTES), "received": received,
            "size_bytes": metadata["size_bytes"], "sha256": metadata.get("sha256"),
            "upload_key": metadata.get("upload_key"), "result": metadata.get("result"),
        }

    def create(self, *, filename: str, content_type: str, size_bytes: int,
               upload_key: str | None, sha256: str | None,
               validate: Callable[[], None] | None = None) -> dict:
        session_id = upload_key or uuid.uuid4().hex
        directory = self.directory(session_id)
        binding = dict(filename=filename, content_type=content_type, size_bytes=size_bytes,
                       upload_key=upload_key, sha256=sha256)
        with self._locked(directory, create=True):
            if (directory / "session.json").is_file():
                metadata = self._read(directory)
                if any(metadata.get(key) != value for key, value in binding.items()):
                    raise HTTPException(status_code=409, detail="Upload key metadata mismatch")
            else:
                if validate is not None:
                    validate()
                metadata = {**binding, "chunk_size": UPLOAD_CHUNK_BYTES, "state": "uploading",
                            "result": None}
                self._write(directory, metadata)
            return self._status(directory, metadata)

    def get(self, session_id: str) -> dict:
        directory = self.directory(session_id)
        with self._locked(directory):
            return self._status(directory, self._read(directory))

    def put(self, session_id: str, index: int, content: bytes) -> dict:
        directory = self.directory(session_id)
        with self._locked(directory):
            metadata = self._read(directory)
            self._recover(directory, metadata)
            chunk_size, size = metadata.get("chunk_size", UPLOAD_CHUNK_BYTES), metadata["size_bytes"]
            count = (size + chunk_size - 1) // chunk_size
            limit = count if metadata.get("upload_key") else min(size, MAX_LEGACY_CHUNKS)
            if not 0 <= index < limit:
                raise HTTPException(status_code=400, detail="Invalid chunk index")
            if not content or len(content) > chunk_size:
                raise HTTPException(status_code=413, detail="Invalid upload chunk size")
            if metadata.get("upload_key") and len(content) != min(chunk_size, size - index * chunk_size):
                raise HTTPException(status_code=400, detail="Chunk length does not match session")
            fingerprint = {"size_bytes": len(content), "sha256": hashlib.sha256(content).hexdigest()}
            if metadata.get("state") == "completed":
                if metadata["chunks"].get(str(index)) != fingerprint:
                    raise HTTPException(status_code=409, detail="Upload chunk content mismatch")
            else:
                part = directory / f"{index}.part"
                parts = self._parts(directory, metadata)
                if part.is_file():
                    if part.stat().st_size != len(content) or _file_hash(part) != fingerprint["sha256"]:
                        raise HTTPException(status_code=409, detail="Upload chunk content mismatch")
                else:
                    if sum(path.stat().st_size for path in parts) + len(content) > size:
                        raise HTTPException(status_code=413, detail="Uploaded size exceeds session")
                    _atomic_write(part, content)
            return {"index": index, "size_bytes": len(content)}

    def _recover(self, directory: Path, metadata: dict) -> None:
        if metadata.get("state") == "completed":
            for artifact in metadata["files"]:
                target = self.upload_dir / artifact["name"]
                if (not target.is_file() or target.stat().st_size != artifact["size_bytes"]
                        or _file_hash(target) != artifact["sha256"]):
                    raise HTTPException(status_code=409, detail="Completed upload media is missing or changed")
            self._cleanup(directory)
            return
        prepared = metadata.get("prepared")
        if prepared is None:
            return
        _mkdir(self.upload_dir)
        staging = directory / "processing"
        # The prepared receipt and staged bytes are durable before any publication.
        # After a crash, each file is either staged or already at its final identity.
        for artifact in prepared["files"]:
            source, target = staging / artifact["name"], self.upload_dir / artifact["name"]
            candidate = target if target.is_file() else source
            if (not candidate.is_file() or candidate.stat().st_size != artifact["size_bytes"]
                    or _file_hash(candidate) != artifact["sha256"]):
                raise HTTPException(status_code=409, detail="Prepared upload content mismatch")
            if candidate == source:
                os.replace(source, target)
            _sync_directory(self.upload_dir)
            _sync_directory(staging)
        completed = {**metadata, "state": "completed", "result": prepared["result"], "files": prepared["files"]}
        del completed["prepared"]
        self._write(directory, completed)
        metadata.clear()
        metadata.update(completed)
        self._cleanup(directory)

    def _cleanup(self, directory: Path) -> None:
        for part in directory.glob("*.part"):
            part.unlink(missing_ok=True)
        shutil.rmtree(directory / "processing", ignore_errors=True)

    def complete(self, session_id: str, process: Callable[[bytes, Path, str, dict], dict]) -> dict:
        directory = self.directory(session_id)
        with self._locked(directory):
            metadata = self._read(directory)
            self._recover(directory, metadata)
            if metadata.get("state") == "completed":
                return metadata["result"]
            parts = self._parts(directory, metadata)
            if [int(path.stem) for path in parts] != list(range(len(parts))):
                raise HTTPException(status_code=409, detail="Upload chunks are incomplete")
            if sum(path.stat().st_size for path in parts) != metadata["size_bytes"]:
                raise HTTPException(status_code=409, detail="Uploaded size does not match session")
            content = b"".join(path.read_bytes() for path in parts)
            input_hash = hashlib.sha256(content).hexdigest()
            if metadata.get("sha256") and metadata["sha256"] != input_hash:
                raise HTTPException(status_code=409, detail="Uploaded content hash does not match session")
            staging = directory / "processing"
            shutil.rmtree(staging, ignore_errors=True)
            _mkdir(staging)
            storage_id = hashlib.sha256(
                f"{self.user_id}\0{self.pet_id}\0{session_id}".encode("utf-8")
            ).hexdigest()[:32]
            result = process(content, staging, storage_id, metadata)
            files = []
            for key in (result["storage_key"], result.get("thumbnail_storage_key")):
                if key is None:
                    continue
                file = staging / Path(key).name
                with file.open("r+b") as stream:
                    os.fsync(stream.fileno())
                files.append({"name": file.name, "size_bytes": file.stat().st_size, "sha256": _file_hash(file)})
            _sync_directory(staging)
            result = {**result, "input_sha256": input_hash, "stored_sha256": files[0]["sha256"]}
            metadata["chunks"] = {path.stem: {"size_bytes": path.stat().st_size, "sha256": _file_hash(path)}
                                  for path in parts}
            metadata["prepared"] = {"result": result, "files": files}
            self._write(directory, metadata)
            self._recover(directory, metadata)
            return metadata["result"]
