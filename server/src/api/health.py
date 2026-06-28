"""
健康检查端点
对齐 BeeCount: /healthz + /ready
"""

from fastapi import APIRouter, Depends
from sqlalchemy import text
from sqlalchemy.orm import Session
from ..database import get_db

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
    except Exception as e:
        return {"status": "not_ready", "database": str(e)}, 503
