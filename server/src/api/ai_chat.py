"""AI Chat API endpoint with MCP tool integration."""

from fastapi import APIRouter, Depends, HTTPException, Request
from pydantic import BaseModel
from typing import Optional
from sqlalchemy.orm import Session

from ..database import get_db
from ..models.user import User
from ..utils.auth import get_current_user
from ..services.ai_chat_service import AIChatService, MockAIChatService

router = APIRouter(prefix="/api/v1/ai-chat", tags=["ai-chat"])


class ChatMessage(BaseModel):
    role: str  # "user" or "assistant"
    content: str


class ChatRequest(BaseModel):
    messages: list[ChatMessage]
    pet_id: Optional[str] = None  # Optional: context pet ID


class ChatResponse(BaseModel):
    content: str
    tool_calls: list[dict]


def _is_demo_mode(request: Request) -> bool:
    """Check if the request is in demo mode (no auth token)."""
    auth_header = request.headers.get("Authorization", "")
    if not auth_header:
        return True
    token = auth_header.replace("Bearer ", "")
    return not token or token == "demo-token" or token.startswith("dev-mock-")


@router.post("/chat", response_model=ChatResponse)
async def chat(
    request: Request,
    chat_request: ChatRequest,
    db: Session = Depends(get_db),
):
    """
    AI Chat endpoint with MCP tool integration.

    Supports:
    - Demo mode: Uses mock data with simulated AI responses
    - Real mode: Uses configured AI provider with real data

    The AI assistant can call MCP tools to query and create pet data.
    """
    # Check if this is demo mode
    is_demo = _is_demo_mode(request)

    # Try to get user from token (optional for demo mode)
    user = None
    user_id = "demo-user-001"

    if not is_demo:
        try:
            user = await get_current_user(request, db)
            if user:
                user_id = user.id
        except:
            # No valid token - fall back to demo mode
            is_demo = True

    # Build messages list
    messages = [
        {"role": msg.role, "content": msg.content} for msg in chat_request.messages
    ]

    # Choose service based on mode
    if is_demo:
        service = MockAIChatService(user_id)
    else:
        # For real mode, we need API key from settings
        # This will be handled by frontend sending the key or backend storing it
        # For now, use a configurable approach
        import os

        api_key = os.getenv("AI_API_KEY", "")
        base_url = os.getenv("AI_BASE_URL", "https://api.openai.com/v1")
        model = os.getenv("AI_MODEL", "gpt-4o-mini")

        if not api_key:
            # Fallback to mock service if no API key configured
            service = MockAIChatService(user_id)
            is_demo = True
        else:
            service = AIChatService(api_key, base_url, model, user_id, is_demo=False)

    # Process chat
    result = await service.chat(messages)

    return ChatResponse(content=result["content"], tool_calls=result["tool_calls"])


@router.post("/chat/stream")
async def chat_stream(
    request: ChatRequest,
    db: Session = Depends(get_db),
):
    """
    AI Chat endpoint with streaming response.

    This is a placeholder for future streaming implementation.
    Currently returns the same as /chat.
    """
    # For now, just call the regular chat endpoint
    return await chat(request, db)


@router.get("/chat/health")
async def chat_health():
    """Health check for AI chat service."""
    return {"status": "ok", "service": "ai-chat"}
