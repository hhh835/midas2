"""从现有 Midas Ollama 客户端裁剪出的非流式文本聊天实现。"""

from __future__ import annotations

import asyncio

import httpx

from app.infra.llm.base import (
    ChatMessage,
    LlmClient,
    LlmClientTimeoutError,
    LlmClientUnavailableError,
)


class OllamaClient(LlmClient):
    def __init__(
        self,
        base_url: str,
        timeout_ms: int,
        model: str,
        retry_count: int = 1,
    ) -> None:
        self._base_url = base_url.rstrip("/")
        self._timeout = timeout_ms / 1000
        self._model = model
        self._retry_count = max(retry_count, 1)

    async def generate(
        self,
        messages: list[ChatMessage],
        trace_id: str,
    ) -> str:
        payload = {
            "model": self._model,
            "messages": [
                {"role": message.role, "content": message.content}
                for message in messages
            ],
            "stream": False,
        }
        for attempt in range(1, self._retry_count + 1):
            try:
                async with httpx.AsyncClient(
                    timeout=self._timeout,
                    trust_env=False,
                ) as client:
                    response = await client.post(
                        f"{self._base_url}/api/chat",
                        json=payload,
                        headers={"X-Trace-Id": trace_id},
                    )
                    response.raise_for_status()
                data = response.json()
                content = data.get("message", {}).get("content")
                if not isinstance(content, str) or not content.strip():
                    raise LlmClientUnavailableError("Ollama 返回了空回复。")
                return content.strip()
            except httpx.TimeoutException as error:
                if attempt >= self._retry_count:
                    raise LlmClientTimeoutError("Ollama 请求超时。") from error
            except httpx.HTTPError as error:
                if attempt >= self._retry_count:
                    raise LlmClientUnavailableError("Ollama 服务不可用。") from error
            if attempt < self._retry_count:
                await asyncio.sleep(0.4 * attempt)
        raise LlmClientUnavailableError("Ollama 服务不可用。")

    async def aclose(self) -> None:
        return None
