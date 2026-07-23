import { Injectable } from '@nestjs/common';
import { AppError, ErrorCode } from '../shared/constants';
import { AiClient } from './ai-client';
import {
  ChatResponseDto,
  OpenSessionResponseDto,
  SendMessageDto,
} from './chat.dto';
import { ChatStore } from './chat.store';

const WELCOME = '我在这里。今天想聊点什么？';

@Injectable()
export class ChatService {
  constructor(
    private readonly store: ChatStore,
    private readonly aiClient: AiClient,
  ) {}

  openSession(): OpenSessionResponseDto {
    const session = this.store.openLatestOrCreate();
    if (session.messages.length === 0) {
      this.store.append(session.sessionId, 'pet', WELCOME);
      session.messages.push({
        role: 'pet',
        text: WELCOME,
        createdAt: new Date().toISOString(),
      });
    }
    return session;
  }

  resetSession(): OpenSessionResponseDto {
    const session = this.store.createSession();
    this.store.append(session.sessionId, 'pet', WELCOME);
    session.messages.push({
      role: 'pet',
      text: WELCOME,
      createdAt: new Date().toISOString(),
    });
    return session;
  }

  async send(body: SendMessageDto): Promise<ChatResponseDto> {
    const session = this.store.getSession(body.sessionId);
    if (!session) {
      throw new AppError(404, ErrorCode.SESSION_NOT_FOUND, 'Session was not found.');
    }
    const message = body.message.trim();
    if (!message) {
      throw new AppError(422, ErrorCode.EMPTY_MESSAGE, 'Message must not be empty.');
    }
    this.store.append(body.sessionId, 'user', message);
    const reply = await this.aiClient.respond(body.sessionId, message, [
      ...session.messages,
      { role: 'user', text: message, createdAt: new Date().toISOString() },
    ]);
    this.store.append(body.sessionId, 'pet', reply.reply);
    return {
      sessionId: body.sessionId,
      reply: reply.reply,
      mood: reply.mood,
      suggestedPetState: reply.suggested_pet_state,
      displayBubble: false,
    };
  }
}
