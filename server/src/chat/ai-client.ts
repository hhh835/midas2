import { Injectable } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { readServerRuntimeConfig } from '../config/runtime-config';
import { AppError, ErrorCode } from '../shared/constants';
import { ChatMessageDto } from './chat.dto';

interface AiReply {
  reply: string;
  mood: 'neutral' | 'happy' | 'sad';
  suggested_pet_state: 'idle' | 'happy';
}

@Injectable()
export class AiClient {
  async respond(
    sessionId: string,
    message: string,
    recentMessages: ChatMessageDto[],
  ): Promise<AiReply> {
    const config = readServerRuntimeConfig();
    let response: Response;
    try {
      response = await fetch(`${config.pythonAiBaseUrl}/internal/chat/respond`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          trace_id: randomUUID(),
          user_id: 'local-user',
          session_id: sessionId,
          user_message: message,
          recent_messages: recentMessages.slice(-8).map((item) => ({
            role: item.role,
            content: item.text,
          })),
        }),
        signal: AbortSignal.timeout(config.pythonAiTimeoutMs),
      });
    } catch (error) {
      if (error instanceof DOMException && error.name === 'TimeoutError') {
        throw new AppError(504, ErrorCode.AI_TIMEOUT, 'AI reply timed out.');
      }
      throw new AppError(503, ErrorCode.AI_UNAVAILABLE, 'AI service is unavailable.');
    }
    if (!response.ok) {
      throw new AppError(503, ErrorCode.AI_UNAVAILABLE, 'AI service could not generate a reply.');
    }
    const payload = await response.json() as Partial<AiReply>;
    if (
      typeof payload.reply !== 'string'
      || !['neutral', 'happy', 'sad'].includes(String(payload.mood))
      || !['idle', 'happy'].includes(String(payload.suggested_pet_state))
    ) {
      throw new AppError(502, ErrorCode.AI_UNAVAILABLE, 'AI service returned an invalid reply.');
    }
    return payload as AiReply;
  }
}
