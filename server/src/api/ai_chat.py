"""AI chat endpoints with real-account context, tools, and SSE streaming."""

import asyncio
import json
import os
import time
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, Request
from fastapi.responses import StreamingResponse
from pydantic import BaseModel
from sqlalchemy.orm import Session

from ..database import get_db
from ..models.event import EventRecord
from ..models.expense import ExpenseRecord
from ..models.pet import Pet
from ..models.photo import Photo
from ..models.user import User
from ..models.weight import WeightRecord
from ..services.ai_chat_service import AIChatService, MockAIChatService
from ..utils.auth import decode_token

router = APIRouter(prefix="/api/v1/ai-chat", tags=["ai-chat"])


class ChatMessage(BaseModel):
    role: str
    content: str


class ChatRequest(BaseModel):
    messages: list[ChatMessage]
    pet_id: Optional[str] = None


class ChatResponse(BaseModel):
    content: str
    tool_calls: list[dict]
    mode: str


def _resolve_user(request: Request, db: Session) -> User | None:
    header = request.headers.get("Authorization", "")
    if not header.startswith("Bearer "):
        return None
    token = header.removeprefix("Bearer ").strip()
    if not token or token == "demo-token" or token.startswith("dev-mock-"):
        return None
    payload = decode_token(token)
    user = db.query(User).filter(User.id == payload.get("sub")).first()
    if not user:
        raise HTTPException(status_code=401, detail="User not found")
    return user


def _real_account_reply(
    db: Session, user: User, chat_request: ChatRequest
) -> dict:
    started = time.perf_counter()
    pet_query = db.query(Pet).filter(Pet.user_id == user.id)
    pet = (
        pet_query.filter(Pet.id == chat_request.pet_id).first()
        if chat_request.pet_id
        else pet_query.first()
    )
    if not pet:
        return {
            "content": "当前账号还没有宠物档案。请先创建宠物，再进行健康、体重或花费分析。",
            "tool_calls": [],
            "mode": "real_local",
        }
    weights = db.query(WeightRecord).filter(WeightRecord.pet_id == pet.id).order_by(
        WeightRecord.date.desc()
    ).all()
    expenses = db.query(ExpenseRecord).filter(ExpenseRecord.pet_id == pet.id).all()
    events = db.query(EventRecord).filter(EventRecord.pet_id == pet.id).order_by(
        EventRecord.date.desc()
    ).all()
    photos = db.query(Photo).filter(Photo.pet_id == pet.id).all()
    latest = weights[0] if weights else None
    total_expense = sum(item.amount for item in expenses)
    recent_events = "、".join(item.description for item in events[:3]) or "暂无"
    profile = f"{pet.type}/{pet.species or '未设置品种'}，性别 {pet.gender or '未设置'}，生日 {pet.birth_date or '未设置'}"
    content = "\n".join(
        [
            f"## {pet.name} 的账号数据总结",
            f"- **档案基准**：{profile}",
            f"- **最新体重**：{f'{latest.weight:g}{latest.unit}（{latest.date[:10]}）' if latest else '暂无记录'}，共 {len(weights)} 条",
            f"- **照顾花费**：共 {len(expenses)} 笔，合计 ¥{total_expense:.2f}",
            f"- **近期事件**：{recent_events}，共 {len(events)} 条",
            f"- **媒体记录**：{len(photos)} 个",
            "\n以上结论来自当前登录账号和所选宠物档案；健康异常仍建议咨询专业兽医。",
        ]
    )
    result = {
        "pet": {
            "id": pet.id,
            "name": pet.name,
            "type": pet.type,
            "species": pet.species,
            "gender": pet.gender,
            "birth_date": pet.birth_date,
        },
        "counts": {
            "weights": len(weights),
            "expenses": len(expenses),
            "events": len(events),
            "photos": len(photos),
        },
        "latest_weight": (
            {"weight": latest.weight, "unit": latest.unit, "date": latest.date}
            if latest
            else None
        ),
        "expense_total": total_expense,
    }
    return {
        "content": content,
        "tool_calls": [
            {
                "name": "get_pet_account_context",
                "arguments": {"pet_id": pet.id},
                "result": result,
                "status": "success",
                "duration": int((time.perf_counter() - started) * 1000),
            }
        ],
        "mode": "real_local",
    }


async def _process_chat(
    request: Request, chat_request: ChatRequest, db: Session
) -> dict:
    user = _resolve_user(request, db)
    messages = [message.model_dump() for message in chat_request.messages]
    if user is None:
        result = await MockAIChatService("demo-user-001").chat(messages)
        return {**result, "mode": "demo"}

    api_key = os.getenv("AI_API_KEY", "")
    if not api_key:
        return _real_account_reply(db, user, chat_request)
    service = AIChatService(
        api_key,
        os.getenv("AI_BASE_URL", "https://api.openai.com/v1"),
        os.getenv("AI_MODEL", "gpt-4o-mini"),
        user.id,
        is_demo=False,
    )
    result = await service.chat(messages)
    return {**result, "mode": "provider"}


@router.post("/chat", response_model=ChatResponse)
async def chat(
    request: Request,
    chat_request: ChatRequest,
    db: Session = Depends(get_db),
):
    return await _process_chat(request, chat_request, db)


@router.post("/chat/stream")
async def chat_stream(
    request: Request,
    chat_request: ChatRequest,
    db: Session = Depends(get_db),
):
    result = await _process_chat(request, chat_request, db)

    async def generate():
        meta = {"mode": result["mode"], "tool_calls": result["tool_calls"]}
        yield f"event: meta\ndata: {json.dumps(meta, ensure_ascii=False)}\n\n"
        content = result["content"]
        for start in range(0, len(content), 18):
            chunk = content[start : start + 18]
            yield f"event: delta\ndata: {json.dumps({'content': chunk}, ensure_ascii=False)}\n\n"
            await asyncio.sleep(0.01)
        yield f"event: done\ndata: {json.dumps(result, ensure_ascii=False)}\n\n"

    return StreamingResponse(
        generate(),
        media_type="text/event-stream",
        headers={"Cache-Control": "no-cache", "X-Accel-Buffering": "no"},
    )


@router.get("/chat/health")
async def chat_health():
    return {"status": "ok", "service": "ai-chat", "streaming": True}
