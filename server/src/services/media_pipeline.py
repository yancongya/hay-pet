"""Canonical media validation, image optimization, and thumbnail generation."""

from __future__ import annotations

import io
import shutil
import subprocess
from dataclasses import dataclass
from pathlib import Path

from fastapi import HTTPException
from PIL import Image, ImageOps, UnidentifiedImageError


MEDIA_LIMITS = {
    "image": 10 * 1024 * 1024,
    "video": 50 * 1024 * 1024,
    "audio": 100 * 1024 * 1024,
}
MAX_IMAGE_EDGE = 2560
THUMBNAIL_EDGE = 480


@dataclass(frozen=True)
class ProcessedMedia:
    content: bytes
    suffix: str
    mime_type: str
    original_size_bytes: int
    compressed: bool
    width: int | None = None
    height: int | None = None
    thumbnail: bytes | None = None
    thumbnail_suffix: str = ".jpg"


def enforce_media_limit(media_type: str, size: int) -> None:
    limit = MEDIA_LIMITS.get(media_type)
    if limit is None:
        raise HTTPException(status_code=400, detail="Unsupported media type")
    if size > limit:
        raise HTTPException(
            status_code=413,
            detail=f"{media_type} file exceeds the {limit // (1024 * 1024)}MB limit",
        )


def process_image(content: bytes, suffix: str) -> ProcessedMedia:
    try:
        image = Image.open(io.BytesIO(content))
        image = ImageOps.exif_transpose(image)
        image.load()
    except (UnidentifiedImageError, OSError) as error:
        raise HTTPException(status_code=400, detail="Invalid image data") from error

    original_width, original_height = image.size
    if max(image.size) > MAX_IMAGE_EDGE:
        image.thumbnail((MAX_IMAGE_EDGE, MAX_IMAGE_EDGE), Image.Resampling.LANCZOS)

    has_alpha = image.mode in {"RGBA", "LA"} or "transparency" in image.info
    output = io.BytesIO()
    if has_alpha:
        image.save(output, format="WEBP", quality=84, method=6)
        output_suffix, mime_type = ".webp", "image/webp"
    else:
        image.convert("RGB").save(
            output,
            format="JPEG",
            quality=84,
            optimize=True,
            progressive=True,
        )
        output_suffix, mime_type = ".jpg", "image/jpeg"
    optimized = output.getvalue()
    if len(optimized) >= len(content) and max(original_width, original_height) <= MAX_IMAGE_EDGE:
        optimized = content
        output_suffix = suffix or ".jpg"
        mime_type = Image.MIME.get(image.format or "", "image/jpeg")

    thumb = image.copy()
    thumb.thumbnail((THUMBNAIL_EDGE, THUMBNAIL_EDGE), Image.Resampling.LANCZOS)
    thumb_output = io.BytesIO()
    if thumb.mode != "RGB":
        background = Image.new("RGB", thumb.size, "white")
        if "A" in thumb.getbands():
            background.paste(thumb, mask=thumb.getchannel("A"))
        else:
            background.paste(thumb)
        thumb = background
    thumb.save(thumb_output, format="JPEG", quality=78, optimize=True)
    return ProcessedMedia(
        content=optimized,
        suffix=output_suffix,
        mime_type=mime_type,
        original_size_bytes=len(content),
        compressed=len(optimized) < len(content) or image.size != (original_width, original_height),
        width=image.width,
        height=image.height,
        thumbnail=thumb_output.getvalue(),
    )


def generate_video_thumbnail(video_path: Path) -> bytes | None:
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        return None
    result = subprocess.run(
        [
            ffmpeg,
            "-v",
            "error",
            "-ss",
            "0.1",
            "-i",
            str(video_path),
            "-frames:v",
            "1",
            "-vf",
            f"scale='min({THUMBNAIL_EDGE},iw)':-2",
            "-f",
            "image2pipe",
            "-vcodec",
            "mjpeg",
            "pipe:1",
        ],
        capture_output=True,
        timeout=20,
        check=False,
    )
    return result.stdout or None
