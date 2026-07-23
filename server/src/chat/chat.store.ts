import { Injectable } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { DatabaseService } from '../db/database.service';
import { ChatMessageDto } from './chat.dto';

interface SessionRow {
  id: string;
}

interface MessageRow {
  role: 'user' | 'pet';
  content: string;
  created_at: string;
}

@Injectable()
export class ChatStore {
  private readonly userId = 'local-user';

  constructor(private readonly database: DatabaseService) {}

  openLatestOrCreate(): { sessionId: string; messages: ChatMessageDto[] } {
    const session = this.database.get<SessionRow>(
      'SELECT id FROM chat_sessions WHERE user_id = $userId ORDER BY updated_at DESC LIMIT 1',
      { $userId: this.userId },
    );
    return session ? this.getSession(session.id)! : this.createSession();
  }

  createSession(): { sessionId: string; messages: ChatMessageDto[] } {
    const sessionId = randomUUID();
    const now = new Date().toISOString();
    this.database.run(
      'INSERT INTO chat_sessions (id, user_id, created_at, updated_at) VALUES ($id, $userId, $now, $now)',
      { $id: sessionId, $userId: this.userId, $now: now },
    );
    return { sessionId, messages: [] };
  }

  getSession(sessionId: string): { sessionId: string; messages: ChatMessageDto[] } | null {
    const session = this.database.get<SessionRow>(
      'SELECT id FROM chat_sessions WHERE id = $id AND user_id = $userId',
      { $id: sessionId, $userId: this.userId },
    );
    if (!session) return null;
    const rows = this.database.all<MessageRow>(
      'SELECT role, content, created_at FROM chat_messages WHERE session_id = $sessionId ORDER BY created_at ASC',
      { $sessionId: sessionId },
    );
    return {
      sessionId,
      messages: rows.map((row) => ({
        role: row.role,
        text: row.content,
        createdAt: row.created_at,
      })),
    };
  }

  append(sessionId: string, role: 'user' | 'pet', text: string): void {
    const now = new Date().toISOString();
    this.database.transaction(() => {
      this.database.run(
        'INSERT INTO chat_messages (id, session_id, role, content, created_at) VALUES ($id, $sessionId, $role, $content, $now)',
        {
          $id: randomUUID(),
          $sessionId: sessionId,
          $role: role,
          $content: text,
          $now: now,
        },
      );
      this.database.run(
        'UPDATE chat_sessions SET updated_at = $now WHERE id = $sessionId',
        { $now: now, $sessionId: sessionId },
      );
    });
  }
}
