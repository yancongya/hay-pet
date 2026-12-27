"""
健康检查端点
对齐 BeeCount: /healthz + /ready
"""

import os
import re

from fastapi import APIRouter, Depends
from fastapi.responses import JSONResponse
from sqlalchemy import text
from sqlalchemy.orm import Session
from ..database import get_db
from ..defaults.pet_config import DEFAULT_PET_CONFIG

router = APIRouter(tags=["health"])


@router.get("/healthz")
def healthz():
    """存活探针 - 简单返回 200"""
    return {"status": "ok"}


@router.get("/ready")
def ready(db: Session = Depends(get_db)):
    """就绪探针 - 检查数据库连接"""
    try:
        db.execute(text("SELECT 1"))
        return {"status": "ready", "database": "ok"}
    except Exception:
        return JSONResponse(
            status_code=503,
            content={"status": "not_ready", "database": "unavailable"},
        )


@router.get("/api/v1/capabilities")
def capabilities():
    """Public additive client/Cloud compatibility discovery; no account data.

    Build metadata is the immutable deployment's APP_VERSION tag, not the
    package source version. A minimum/recommended app version is deliberately
    unknown until an actual released compatibility matrix has been approved.
    """
    build = os.environ.get("APP_VERSION", "").strip()
    valid_build = build if len(build) <= 80 and re.fullmatch(
        r"[0-9]+\.[0-9]+\.[0-9]+(?:-[0-9A-Za-z.-]+)?(?:\+[0-9A-Za-z.-]+)?", build
    ) else None
    return {
        "schema_version": 1,
        "server_build_version": valid_build,
        "api_majors": [1],
        "settings_protocol_versions": [1, 2],
        "builtin_catalog_revision": DEFAULT_PET_CONFIG["catalog_revision"],
        "minimum_client_version": None,
        "recommended_client_version": None,
        "features": {
            "catalog_upgrade_preview": True,
            "account_avatar_override_version": True,
            "avatar_content_validation": True,
        },
    }
