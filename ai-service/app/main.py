from __future__ import annotations

from contextlib import asynccontextmanager

from fastapi import FastAPI, HTTPException

from app.chat_service import ChatService
from app.infra.llm.base import (
    LlmClient,
    LlmClientTimeoutError,
    LlmClientUnavailableError,
)
from app.infra.llm.ollama_client import OllamaClient
from app.infra.llm.openai_compatible_client import OpenAiCompatibleClient
from app.schemas import ChatRequest, ChatResponse
from app.settings import Settings


def build_llm_client(settings: Settings) -> LlmClient:
    if settings.provider == "ollama":
        return OllamaClient(
            base_url=settings.ollama_base_url,
            timeout_ms=settings.timeout_ms,
            model=settings.ollama_model,
            retry_count=1,
        )
    return OpenAiCompatibleClient(
        base_url=settings.openai_base_url,
        timeout_ms=settings.timeout_ms,
        model=settings.openai_model,
        api_key=settings.openai_api_key,
    )


def create_app(
    settings: Settings | None = None,
    llm_client: LlmClient | None = None,
) -> FastAPI:
    resolved_settings = settings or Settings.from_env()
    resolved_client = llm_client or build_llm_client(resolved_settings)
    chat_service = ChatService(resolved_client)

    @asynccontextmanager
    async def lifespan(_: FastAPI):
        try:
            yield
        finally:
            await resolved_client.aclose()

    app = FastAPI(title="midas2-ai-service", lifespan=lifespan)

    @app.get("/healthz")
    async def health() -> dict[str, object]:
        return {
            "status": "ok",
            "provider": resolved_settings.provider,
            "database": "none",
        }

    @app.post("/internal/chat/respond", response_model=ChatResponse)
    async def respond(request: ChatRequest) -> ChatResponse:
        try:
            return await chat_service.respond(request)
        except LlmClientTimeoutError as error:
            raise HTTPException(status_code=504, detail="AI reply timed out.") from error
        except LlmClientUnavailableError as error:
            raise HTTPException(status_code=503, detail="AI provider is unavailable.") from error

    return app


app = create_app()
