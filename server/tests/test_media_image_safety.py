"""Passive SVG parsing and immutable response snapshots, with no HTTP server."""

import os

import pytest

from src.services.media_image_safety import inspect_image_source, passive_svg
from test_media_namespaces import SVG


@pytest.mark.parametrize("content", [SVG, SVG.decode().encode("utf-16"),
    b'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">'
    b'<defs><path id="shape" d="M0 0 L4 4"/></defs><use xlink:href="#shape"/></svg>',
])
def test_passive_svg_accepts_geometry_and_local_references(content):
    assert passive_svg(content)


@pytest.mark.parametrize("body", [
    '<use id="a" href="#a"/>',
    '<g id="a"><use href="#a"/></g>',
    '<use id="a" href="#b"/><use id="b" href="#a"/>',
    '<path fill="url(#missing)"/>',
    '<path id="same"/><path id="same"/>',
    '<path fill="u&#114;l(https://foreign.invalid/a)"/>',
    '<path fill="u\\72l(https://foreign.invalid/a)"/>',
    '<path style="fill:red"/>',
    '<script xmlns="http://www.w3.org/1999/xhtml">alert(1)</script>',
])
def test_svg_rejects_cycles_unresolved_references_and_encoded_active_features(body):
    content = ('<svg xmlns="http://www.w3.org/2000/svg">' + body + '</svg>').encode()
    assert not passive_svg(content)


def test_safe_svg_response_uses_validated_snapshot(tmp_path):
    source = tmp_path / "avatar.svg"
    source.write_bytes(SVG)
    descriptor = os.open(source, os.O_RDONLY)
    descriptor, mime = inspect_image_source(descriptor, "defaults/accounts/user/avatar.svg")
    try:
        source.write_bytes(b'<svg onload="alert(1)"/>')
        assert mime == "image/svg+xml"
        assert os.read(descriptor, len(SVG) + 1) == SVG
    finally:
        os.close(descriptor)
