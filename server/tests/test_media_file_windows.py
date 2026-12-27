"""Win32 adapter control-flow tests plus a native Windows acceptance case."""

import os
from types import SimpleNamespace

import pytest

from src.services import media_access, media_file_windows
from src.services.media_file_windows import DIRECTORY, REPARSE_POINT, open_windows_media
from test_private_media import CONTENT, _grant, media_api


class HandleAPI:
    """Contract double for handles, not evidence of execution on Windows."""

    def __init__(self, *, fault=None, level=3):
        self.fault, self.level = fault, level
        self.handles = {}
        self.opened = []
        self.closed = []
        self.transferred = []

    def open(self, path):
        if len(self.opened) == self.level and self.fault == "open":
            raise OSError("Open denied")
        handle = len(self.opened) + 1
        self.opened.append((path, len(self.handles)))
        self.handles[handle] = path
        return handle

    def information(self, handle):
        if handle - 1 == self.level and self.fault == "information":
            raise OSError("Information denied")
        path = self.handles[handle]
        attributes = DIRECTORY if path.is_dir() else 0
        links, disk = 1, True
        if handle - 1 == self.level:
            if self.fault == "reparse":
                attributes |= REPARSE_POINT
            elif self.fault == "directory":
                attributes ^= DIRECTORY
            elif self.fault == "links":
                links = 2
            elif self.fault == "device":
                disk = False
        return attributes, links, disk

    def to_fd(self, handle):
        if self.fault == "transfer":
            raise OSError("Descriptor conversion denied")
        descriptor = os.open(self.handles[handle], os.O_RDONLY | getattr(os, "O_BINARY", 0))
        self.transferred.append(handle)
        del self.handles[handle]
        return descriptor

    def close(self, handle):
        self.closed.append(handle)
        del self.handles[handle]


def test_windows_happy_path_holds_all_parents_and_transfers_only_leaf(media_api):
    api = HandleAPI()
    descriptor = open_windows_media(media_api.file.parents[2], media_api.key, api=api)
    try:
        assert os.read(descriptor, 128) == CONTENT
    finally:
        os.close(descriptor)
    assert [held for _, held in api.opened] == [0, 1, 2, 3]
    assert api.transferred == [4] and api.closed == [3, 2, 1]
    assert not api.handles


@pytest.mark.parametrize("fault,level", [
    ("reparse", 0), ("reparse", 1), ("reparse", 2), ("reparse", 3),
    ("directory", 1), ("directory", 3), ("links", 3), ("device", 3),
    ("open", 2), ("information", 2), ("transfer", 3),
])
def test_windows_rejects_unsafe_handles_and_closes_ancestry(media_api, fault, level):
    api = HandleAPI(fault=fault, level=level)
    with pytest.raises(OSError):
        open_windows_media(media_api.file.parents[2], media_api.key, api=api)
    assert not api.handles and not api.transferred
    assert api.closed == list(range(len(api.opened), 0, -1))


def test_windows_branch_serves_bearer_grant_head_range_without_posix_flags(media_api, monkeypatch):
    # Replace only the service's platform view; do not mutate global os.name.
    monkeypatch.setattr(media_access, "os", SimpleNamespace(name="nt"))
    monkeypatch.setattr(media_file_windows, "WindowsFileAPI", HandleAPI)
    api = media_api
    url = _grant(api)["url"]
    for path, headers in ((api.path, api.headers), (url, {})):
        assert api.client.get(path, headers=headers).content == CONTENT
        head = api.client.head(path, headers=headers)
        assert head.status_code == 200 and head.content == b""
        response = api.client.get(path, headers={**headers, "Range": "bytes=4-15"})
        assert response.status_code == 206 and response.content == CONTENT[4:16]


@pytest.mark.skipif(os.name != "nt", reason="Requires a real Windows kernel and CRT")
def test_native_windows_media_and_replacement_lock(media_api):
    api = media_api
    assert api.client.get(_grant(api)["url"]).content == CONTENT
    descriptor = open_windows_media(api.file.parents[2], api.key)
    try:
        with pytest.raises(PermissionError):
            api.file.rename(api.file.with_suffix(".moved"))
        assert os.read(descriptor, 128) == CONTENT
    finally:
        os.close(descriptor)
