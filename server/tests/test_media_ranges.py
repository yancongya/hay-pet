import pytest

from test_private_media import CONTENT, _assert_private, _grant, media_api


@pytest.mark.parametrize("auth", ["bearer", "grant"])
@pytest.mark.parametrize("value,start,end", [
    ("bytes=4-15", 4, 15), ("bytes=120-", 120, 127), ("bytes=-8", 120, 127),
])
def test_uploads_support_byte_ranges(media_api, auth, value, start, end):
    api = media_api
    url = _grant(api)["url"] if auth == "grant" else api.path
    headers = {} if auth == "grant" else api.headers
    response = api.client.get(url, headers={**headers, "Range": value})
    assert response.status_code == 206
    assert response.headers["content-range"] == f"bytes {start}-{end}/128"
    assert response.headers["content-length"] == str(end - start + 1)
    assert response.content == CONTENT[start:end + 1]
    _assert_private(response)


@pytest.mark.parametrize("value,status", [("bytes=128-", 416), ("nonsense", 400)])
def test_range_errors_are_private(media_api, value, status):
    response = media_api.client.get(_grant(media_api)["url"], headers={"Range": value})
    assert response.status_code == status
    if status == 416:
        assert response.headers["content-range"] == "*/128"
    _assert_private(response)


@pytest.mark.parametrize("ranged", [False, True])
def test_uploads_head_preserves_length_without_body(media_api, ranged):
    response = media_api.client.head(_grant(media_api)["url"],
                                     headers={"Range": "bytes=4-15"} if ranged else {})
    assert response.status_code == (206 if ranged else 200)
    assert response.headers["content-length"] == ("12" if ranged else "128")
    assert response.headers["accept-ranges"] == "bytes"
    assert response.content == b""
    _assert_private(response)


def test_multi_range_and_if_range(media_api):
    api = media_api
    url = _grant(api)["url"]
    response = api.client.get(url, headers={"Range": "bytes=0-3,8-11"})
    assert response.status_code == 206
    assert response.headers["content-type"].startswith("multipart/byteranges;")
    assert b"Content-Range: bytes 0-3/128" in response.content
    assert b"Content-Range: bytes 8-11/128" in response.content
    assert CONTENT[:4] in response.content and CONTENT[8:12] in response.content
    assert len(response.content) == int(response.headers["content-length"])
    _assert_private(response)
    full = api.client.get(url)
    assert api.client.get(url, headers={"Range": "bytes=0-3", "If-Range": full.headers["etag"]}).status_code == 206
    assert api.client.get(url, headers={"Range": "bytes=0-3", "If-Range": '"stale"'}).content == CONTENT
