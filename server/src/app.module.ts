import { Module } from '@nestjs/common';
import { ChatModule } from './chat/chat.module';
import { HealthModule } from './health/health.module';
import { WeatherModule } from './skills/weather/weather.module';

@Module({ imports: [HealthModule, ChatModule, WeatherModule] })
export class AppModule {}
