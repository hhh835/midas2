from __future__ import annotations

import os
from dataclasses import dataclass
from pathlib import Path


def load_env_file() -> None:
    path = Path.cwd() / ".env"
    if not path.exists():
        return
    for raw_line in path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        key = key.strip()
        if not key or key in os.environ:
            continue
        value = value.strip()
        if len(value) >= 2 and value[0] == value[-1] and value[0] in {"'", '"'}:
            value = value[1:-1]
        os.environ[key] = value


@dataclass(frozen=True)
class Settings:
    host: str
    port: int
    provider: str
    timeout_ms: int
    ollama_base_url: str
    ollama_model: str
    openai_base_url: str
    openai_model: str
    openai_api_key: str | None

    @classmethod
    def from_env(cls) -> "Settings":
        load_env_file()
        provider = os.getenv("AI_CHAT_PROVIDER", "ollama").strip().lower()
        if provider not in {"ollama", "openai_compatible"}:
            raise ValueError("AI_CHAT_PROVIDER must be ollama or openai_compatible.")
        return cls(
            host=os.getenv("AI_SERVICE_HOST", "127.0.0.1").strip(),
            port=int(os.getenv("AI_SERVICE_PORT", "8000")),
            provider=provider,
            timeout_ms=int(os.getenv("AI_LLM_TIMEOUT_MS", "120000")),
            ollama_base_url=os.getenv(
                "AI_CHAT_OLLAMA_BASE_URL", "http://127.0.0.1:11434"
            ).rstrip("/"),
            ollama_model=os.getenv("AI_CHAT_OLLAMA_MODEL", "llama3.2:latest").strip(),
            openai_base_url=os.getenv(
                "AI_CHAT_OPENAI_BASE_URL", "https://open.bigmodel.cn/api/paas/v4"
            ).rstrip("/"),
            openai_model=os.getenv("AI_CHAT_OPENAI_MODEL", "glm-4.7").strip(),
            openai_api_key=_optional("AI_CHAT_OPENAI_API_KEY"),
        )


def _optional(key: str) -> str | None:
    value = os.getenv(key)
    if value is None:
        return None
    return value.strip() or None
