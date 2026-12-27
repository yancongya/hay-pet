"""Passive SVG and decoded raster checks for uploaded avatar namespaces."""

import io
import os
from pathlib import Path
import re
import tempfile
from xml.parsers import expat

from fastapi import HTTPException
from PIL import Image, UnidentifiedImageError


MAX_AVATAR_BYTES = 5 * 1024 * 1024
_SVG_NS = "http://www.w3.org/2000/svg"
_XLINK_NS = "http://www.w3.org/1999/xlink"
_TAGS = set("svg g defs symbol use path rect circle ellipse line polyline polygon text tspan title desc "
            "linearGradient radialGradient stop clipPath mask pattern marker".split())
_ATTRIBUTES = set("id version width height viewBox preserveAspectRatio x y x1 y1 x2 y2 cx cy r rx ry "
                  "d points dx dy rotate textLength lengthAdjust transform opacity fill fill-opacity fill-rule "
                  "stroke stroke-width stroke-opacity stroke-linecap stroke-linejoin stroke-miterlimit "
                  "stroke-dasharray stroke-dashoffset clip-rule clip-path mask color font-family font-size "
                  "font-weight font-style text-anchor dominant-baseline alignment-baseline visibility display "
                  "offset stop-color stop-opacity gradientUnits gradientTransform spreadMethod fx fy fr "
                  "clipPathUnits maskUnits maskContentUnits patternUnits patternContentUnits patternTransform "
                  "marker-start marker-mid marker-end markerWidth markerHeight markerUnits refX refY orient "
                  "vector-effect shape-rendering text-rendering paint-order".split())
_LOCAL_REFERENCE = re.compile(r"#[A-Za-z_][A-Za-z0-9_.-]*")
_LOCAL_URL = re.compile(r"url\(\s*['\"]?#[A-Za-z_][A-Za-z0-9_.-]*['\"]?\s*\)", re.I)
_RASTER = {".png": ("PNG", "image/png"), ".jpg": ("JPEG", "image/jpeg"),
           ".jpeg": ("JPEG", "image/jpeg"), ".webp": ("WEBP", "image/webp"),
           ".gif": ("GIF", "image/gif")}


def passive_svg(content: bytes) -> bool:
    if not content or len(content) > MAX_AVATAR_BYTES:
        return False
    parser = expat.ParserCreate(namespace_separator="|")
    depth = count = 0
    ids, references = set(), set()
    owners = []
    edges = {}

    def forbidden(*args):
        raise ValueError("Active SVG feature")

    def start(name, attributes):
        nonlocal depth, count
        namespace, _, tag = name.rpartition("|")
        if namespace != _SVG_NS or tag not in _TAGS or (depth == 0 and tag != "svg"):
            forbidden()
        depth += 1
        count += 1
        if depth > 64 or count > 10000 or len(attributes) > 100:
            forbidden()
        owner = attributes.get("id") or (owners[-1] if owners else "")
        if owners and owners[-1] != owner:
            edges.setdefault(owners[-1], set()).add(owner)
        owners.append(owner)
        for name, value in attributes.items():
            namespace, _, attribute = name.rpartition("|")
            if attribute == "href" and namespace in {"", _XLINK_NS}:
                if not _LOCAL_REFERENCE.fullmatch(value):
                    forbidden()
                references.add(value[1:])
                edges.setdefault(owner, set()).add(value[1:])
                continue
            if namespace or attribute not in _ATTRIBUTES or len(value) > 100000:
                forbidden()
            if attribute == "id":
                if not _LOCAL_REFERENCE.fullmatch("#" + value) or value in ids:
                    forbidden()
                ids.add(value)
            # No CSS escapes, comments, remote URLs or CSS variables. SVG style
            # elements/attributes and active/foreign elements are not admitted.
            if any(marker in value for marker in ("\\", "/*", "*/", "@", ":", "//")):
                forbidden()
            remaining = _LOCAL_URL.sub("", value)
            if "url" in remaining.lower() or "var(" in remaining.lower():
                forbidden()
            for match in _LOCAL_URL.finditer(value):
                target = match[0].split("#", 1)[1].rstrip(" )\"'")
                references.add(target)
                edges.setdefault(owner, set()).add(target)

    def end(name):
        nonlocal depth
        depth -= 1
        owners.pop()

    parser.StartElementHandler = start
    parser.EndElementHandler = end
    parser.StartDoctypeDeclHandler = forbidden
    parser.EntityDeclHandler = forbidden
    parser.ExternalEntityRefHandler = forbidden
    parser.ProcessingInstructionHandler = forbidden
    try:
        parser.Parse(content, True)
        if not count or depth != 0 or not references.issubset(ids):
            return False
        # Reject recursive <use>, paint servers and containment/reference loops.
        pending = {node: set(targets) for node, targets in edges.items()}
        while pending:
            leaves = {node for node, targets in pending.items() if not targets.intersection(pending)}
            if not leaves:
                return False
            for node in leaves:
                del pending[node]
        return True
    except (expat.ExpatError, ValueError):
        return False


def _validated_raster_mime(source, suffix: str) -> str | None:
    if suffix not in _RASTER:
        return None
    try:
        with Image.open(source) as image:
            if (image.format == _RASTER[suffix][0]
                    and image.width * image.height <= Image.MAX_IMAGE_PIXELS):
                image.verify()
                return _RASTER[suffix][1]
    except (OSError, ValueError, UnidentifiedImageError, Image.DecompressionBombError):
        pass
    return None


def avatar_content_type(content: bytes, suffix: str) -> str | None:
    """The same passive image rules used by protected read, before persistence."""
    if not content or len(content) > MAX_AVATAR_BYTES:
        return None
    suffix = suffix.lower()
    if suffix == ".svg":
        return "image/svg+xml" if passive_svg(content) else None
    return _validated_raster_mime(io.BytesIO(content), suffix)


def inspect_image_source(descriptor: int, key: str) -> tuple[int, str | None]:
    """Owns the FD on success; the caller closes the original on failure."""
    suffix = Path(key).suffix.lower()
    avatar = key.startswith("defaults/")
    if suffix != ".svg" and not avatar:
        return descriptor, None
    with os.fdopen(os.dup(descriptor), "rb") as source:
        if suffix == ".svg":
            content = source.read(MAX_AVATAR_BYTES + 1)
            if passive_svg(content):
                # Send the bytes we validated, not a subsequently mutable inode.
                with tempfile.TemporaryFile() as snapshot:
                    snapshot.write(content)
                    snapshot.seek(0)
                    replacement = os.dup(snapshot.fileno())
                os.close(descriptor)
                return replacement, "image/svg+xml"
            if not avatar:
                os.lseek(descriptor, 0, os.SEEK_SET)
                return descriptor, None  # Original private file remains a download.
        elif suffix in _RASTER and os.fstat(descriptor).st_size <= MAX_AVATAR_BYTES:
            mime = _validated_raster_mime(source, suffix)
            if mime:
                os.lseek(descriptor, 0, os.SEEK_SET)
                return descriptor, mime
    raise HTTPException(status_code=404, detail="Not Found")
