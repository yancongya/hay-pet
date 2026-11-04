"""
WebSocket 连接管理器
对齐 BeeCount: Per-user 连接管理 + 广播
"""

import json
from typing import Callable, Dict, Set, Optional
from fastapi import HTTPException, WebSocket
from .utils.time import utc_now


class WSConnectionManager:
    """WebSocket 连接管理器"""
    
    def __init__(self):
        # user_id -> set of WebSocket connections
        self._connections: Dict[str, Set[WebSocket]] = {}
        self._validators: dict[WebSocket, Callable[[], str]] = {}
    
    async def connect(self, user_id: str, websocket: WebSocket, validate: Callable[[], str]):
        """接受 WebSocket 连接"""
        await websocket.accept()
        if user_id not in self._connections:
            self._connections[user_id] = set()
        self._connections[user_id].add(websocket)
        self._validators[websocket] = validate
    
    def disconnect(self, user_id: str, websocket: WebSocket):
        """断开 WebSocket 连接"""
        self._validators.pop(websocket, None)
        if user_id in self._connections:
            self._connections[user_id].discard(websocket)
            if not self._connections[user_id]:
                del self._connections[user_id]

    async def disconnect_user(self, user_id: str):
        for websocket in tuple(self._connections.get(user_id, ())):
            self.disconnect(user_id, websocket)
            try:
                await websocket.close(code=4001, reason="登录状态已失效，请重新登录")
            except Exception:
                pass
    
    async def send_to_user(self, user_id: str, message: dict):
        """发送消息给指定用户的所有连接"""
        if user_id not in self._connections:
            return
        
        message_str = json.dumps(message)
        for websocket in tuple(self._connections.get(user_id, ())):
            try:
                validate = self._validators.get(websocket)
                if validate is None:
                    continue
                validate()
                await websocket.send_text(message_str)
            except HTTPException:
                self.disconnect(user_id, websocket)
                try:
                    await websocket.close(code=4001, reason="登录状态已失效，请重新登录")
                except Exception:
                    pass
            except Exception:
                self.disconnect(user_id, websocket)
    
    async def broadcast_sync_change(
        self,
        user_id: str,
        entity_type: str,
        entity_id: str,
        action: str,
        device_id: Optional[str] = None,
    ):
        """广播同步变更"""
        message = {
            "type": "sync_change",
            "entity_type": entity_type,
            "entity_id": entity_id,
            "action": action,
            "device_id": device_id,
            "timestamp": utc_now().isoformat(),
        }
        await self.send_to_user(user_id, message)
    
    async def broadcast_backup_status(self, user_id: str, run_id: str, status: str):
        """广播备份状态"""
        message = {
            "type": "backup_status",
            "run_id": run_id,
            "status": status,
            "timestamp": utc_now().isoformat(),
        }
        await self.send_to_user(user_id, message)


# 全局实例
ws_manager = WSConnectionManager()
