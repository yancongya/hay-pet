"""
WebSocket 路由
对齐 BeeCount: JWT 认证 + 心跳
"""

import asyncio
import json
from fastapi import APIRouter, HTTPException, WebSocket, WebSocketDisconnect, Depends
from sqlalchemy.orm import Session
from ..database import get_db
from ..utils.auth import authenticate_token
from ..websocket_manager import ws_manager

router = APIRouter(tags=["websocket"])


@router.websocket("/ws")
async def websocket_endpoint(websocket: WebSocket, db: Session = Depends(get_db)):
    """WebSocket 端点"""
    # 从查询参数获取 token
    token = websocket.query_params.get("token")
    if not token:
        await websocket.close(code=4001, reason="请先登录账号")
        return

    def validate() -> str:
        # Release each read transaction so a long-lived socket observes revocations.
        db.rollback()
        try:
            return authenticate_token(token, db).id
        finally:
            db.rollback()

    try:
        user_id = validate()
    except HTTPException as error:
        await websocket.close(code=4001, reason=error.detail)
        return

    await ws_manager.connect(user_id, websocket, validate)
    try:
        while True:
            validate()
            try:
                data = await asyncio.wait_for(websocket.receive_text(), timeout=30)
            except asyncio.TimeoutError:
                continue
            validate()
            message = json.loads(data)
            if message.get("type") == "ping":
                await websocket.send_text(json.dumps({"type": "pong"}))
    except HTTPException as error:
        await websocket.close(code=4001, reason=error.detail)
    except WebSocketDisconnect:
        pass
    except Exception:
        pass
    finally:
        ws_manager.disconnect(user_id, websocket)
