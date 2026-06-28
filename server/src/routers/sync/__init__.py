"""
同步路由包
"""

from fastapi import APIRouter
from .push import router as push_router
from .pull import router as pull_router

router = APIRouter(prefix="/sync", tags=["sync"])
router.include_router(push_router)
router.include_router(pull_router)
