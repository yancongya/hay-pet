from pathlib import Path
import uuid

import pytest
from fastapi.testclient import TestClient

from src.config import settings
from src.main import app


@pytest.fixture
def media_url():
    # conftest isolates DATA_DIR before importing main and mounting /uploads.
    name = f"range-{uuid.uuid4().hex}.webm"
    path = Path(settings.DATA_DIR) / "uploads" / name
    path.write_bytes(bytes(range(128)))
    yield f"/uploads/{name}"
    path.unlink()


@pytest.mark.parametrize("value,start,end", [
    ("bytes=4-15", 4, 15), ("bytes=120-", 120, 127), ("bytes=-8", 120, 127),
])
def test_uploads_support_byte_ranges(media_url, value, start, end):
    with TestClient(app) as client:
        response = client.get(media_url, headers={"Range": value})
    assert response.status_code == 206
    assert response.headers["content-range"] == f"bytes {start}-{end}/128"
    assert response.headers["content-length"] == str(end - start + 1)
    assert response.content == bytes(range(start, end + 1))


def test_uploads_reject_out_of_bounds_ranges(media_url):
    with TestClient(app) as client:
        response = client.get(media_url, headers={"Range": "bytes=128-"})
    assert response.status_code == 416
    assert response.headers["content-range"] == "*/128"


def test_uploads_head_preserves_full_length_without_body(media_url):
    with TestClient(app) as client:
        response = client.head(media_url)
    assert response.status_code == 200
    assert response.headers["content-length"] == "128"
    assert response.headers["accept-ranges"] == "bytes"
    assert response.content == b""
