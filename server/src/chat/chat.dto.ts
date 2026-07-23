import { IsNotEmpty, IsString, MaxLength } from 'class-validator';

export class OpenSessionDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(80)
  clientId!: string;
}

export class SendMessageDto {
  @IsString()
  @IsNotEmpty()
  sessionId!: string;

  @IsString()
  @IsNotEmpty()
  @MaxLength(2000)
  message!: string;
}

export interface ChatMessageDto {
  role: 'user' | 'pet';
  text: string;
  createdAt: string;
}

export interface OpenSessionResponseDto {
  sessionId: string;
  messages: ChatMessageDto[];
}

export interface ChatResponseDto {
  sessionId: string;
  reply: string;
  mood: 'neutral' | 'happy' | 'sad';
  suggestedPetState: 'idle' | 'happy';
  displayBubble: boolean;
}
