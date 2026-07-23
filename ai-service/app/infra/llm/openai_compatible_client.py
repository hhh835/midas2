"""从现有 Midas 客户端裁剪出的 OpenAI-compatible 文本聊天实现。"""

from __future__ import annotations

import httpx

from app.infra.llm.base import (
    ChatMessage,
    LlmClient,
    LlmClientTimeoutError,
    LlmClientUnavailableError,
)


class OpenAiCompatibleClient(LlmClient):
    def __init__(
        self,
        base_url: str,
        timeout_ms: int,
        model: str,
        api_key: str | None,
    ) -> None:
        self._base_url = base_url.rstrip("/")
        self._model = model
        self._api_key = api_key
        self._client = httpx.AsyncClient(timeout=timeout_ms / 1000)

    async def generate(
        self,
        messages: list[ChatMessage],
        trace_id: str,
    ) -> str:
        headers = {"X-Trace-Id": trace_id}
        if self._api_key:
            headers["Authorization"] = f"Bearer {self._api_key}"
        try:
            response = await self._client.post(
                f"{self._base_url}/chat/completions",
                headers=headers,
                json={
                    "model": self._model,
                    "messages": [
                        {"role": message.role, "content": message.content}
                        for message in messages
                    ],
                    "temperature": 0.7,
                },
            )
            response.raise_for_status()
        except httpx.TimeoutException as error:
            raise LlmClientTimeoutError("模型请求超时。") from error
        except httpx.HTTPError as error:
            raise LlmClientUnavailableError("模型服务不可用。") from error

        data = response.json()
        choices = data.get("choices")
        if not isinstance(choices, list) or not choices:
            raise LlmClientUnavailableError("模型没有返回候选回复。")
        first = choices[0]
        if not isinstance(first, dict):
            raise LlmClientUnavailableError("模型响应格式无效。")
        content = first.get("message", {}).get("content")
        if not isinstance(content, str) or not content.strip():
            raise LlmClientUnavailableError("模型返回了空回复。")
        return content.strip()

    async def aclose(self) -> None:
        await self._client.aclose()
