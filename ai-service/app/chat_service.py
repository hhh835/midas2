from __future__ import annotations

import time

from app.infra.llm.base import ChatMessage, LlmClient
from app.schemas import ChatRequest, ChatResponse


SYSTEM_PROMPT = """
你是一只叫 cherries 的桌面宠物，像一只安静陪伴用户的白色小猫。
请自然、温柔地使用中文回复。优先一到两句，最多三句。
先回应用户表达的情绪或话题，不要像客服、老师或通用 AI 助手。
不要声称拥有长期记忆、屏幕读取、文件读取或其他未提供的能力。
""".strip()


class ChatService:
    def __init__(self, llm_client: LlmClient):
        self._llm_client = llm_client

    async def respond(self, request: ChatRequest) -> ChatResponse:
        started_at = time.perf_counter()
        messages = [ChatMessage(role="system", content=SYSTEM_PROMPT)]
        for message in request.recent_messages[-8:]:
            messages.append(
                ChatMessage(
                    role="assistant" if message.role == "pet" else "user",
                    content=message.content,
                )
            )
        messages.append(ChatMessage(role="user", content=request.user_message.strip()))
        reply = await self._llm_client.generate(messages, request.trace_id)
        mood = _infer_mood(request.user_message)
        return ChatResponse(
            reply=reply,
            mood=mood,
            suggested_pet_state="happy" if mood != "sad" else "idle",
            latency_ms=round((time.perf_counter() - started_at) * 1000),
        )


def _infer_mood(message: str) -> str:
    if any(word in message for word in ("难过", "焦虑", "伤心", "烦", "累")):
        return "sad"
    if any(word in message for word in ("开心", "谢谢", "完成", "成功", "太好了")):
        return "happy"
    return "neutral"
