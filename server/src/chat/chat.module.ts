import { Module } from '@nestjs/common';
import { DatabaseModule } from '../db/database.module';
import { AiClient } from './ai-client';
import { ChatController } from './chat.controller';
import { ChatService } from './chat.service';
import { ChatStore } from './chat.store';

@Module({
  imports: [DatabaseModule],
  controllers: [ChatController],
  providers: [ChatService, ChatStore, AiClient],
})
export class ChatModule {}
