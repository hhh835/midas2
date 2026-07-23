from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, ConfigDict, Field


class RecentMessage(BaseModel):
    model_config = ConfigDict(extra="forbid")

    role: Literal["user", "pet"]
    content: str = Field(min_length=1, max_length=4000)


class ChatRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    trace_id: str = Field(min_length=1, max_length=120)
    user_id: str = Field(min_length=1, max_length=120)
    session_id: str = Field(min_length=1, max_length=120)
    user_message: str = Field(min_length=1, max_length=2000)
    recent_messages: list[RecentMessage] = Field(default_factory=list, max_length=12)


class ChatResponse(BaseModel):
    reply: str
    mood: Literal["neutral", "happy", "sad"]
    suggested_pet_state: Literal["idle", "happy"]
    latency_ms: int
