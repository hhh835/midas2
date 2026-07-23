"""Midas2 中期文本聊天所需的最小 LLM 协议。"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Literal, Protocol


ChatRole = Literal["system", "user", "assistant"]


@dataclass(frozen=True)
class ChatMessage:
    role: ChatRole
    content: str


class LlmClient(Protocol):
    async def generate(
        self,
        messages: list[ChatMessage],
        trace_id: str,
    ) -> str:
        ...

    async def aclose(self) -> None:
        ...


class LlmClientError(RuntimeError):
    """模型调用基础异常。"""


class LlmClientTimeoutError(LlmClientError):
    """模型调用超时。"""


class LlmClientUnavailableError(LlmClientError):
    """模型服务不可用或响应无效。"""
