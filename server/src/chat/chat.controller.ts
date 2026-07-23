import { Body, Controller, Post } from '@nestjs/common';
import {
  ChatResponseDto,
  OpenSessionDto,
  OpenSessionResponseDto,
  SendMessageDto,
} from './chat.dto';
import { ChatService } from './chat.service';

@Controller('chat')
export class ChatController {
  constructor(private readonly chatService: ChatService) {}

  @Post('session/open')
  open(@Body() _body: OpenSessionDto): OpenSessionResponseDto {
    return this.chatService.openSession();
  }

  @Post('session/reset')
  reset(@Body() _body: OpenSessionDto): OpenSessionResponseDto {
    return this.chatService.resetSession();
  }

  @Post('send')
  send(@Body() body: SendMessageDto): Promise<ChatResponseDto> {
    return this.chatService.send(body);
  }
}
