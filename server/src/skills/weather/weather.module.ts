import { Module } from '@nestjs/common';
import { WeatherClient } from '../../modules/skills/weather/weather.client';
import { WeatherService } from '../../modules/skills/weather/weather.service';
import { WeatherController } from './weather.controller';

@Module({
  controllers: [WeatherController],
  providers: [WeatherClient, WeatherService],
})
export class WeatherModule {}
