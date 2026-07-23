import { Body, Controller, Get, Post } from '@nestjs/common';
import { WeatherCurrentRequestDto } from '../../modules/skills/dto/weather-current.dto';
import { WeatherService } from '../../modules/skills/weather/weather.service';

@Controller('skills')
export class WeatherController {
  constructor(private readonly weatherService: WeatherService) {}

  @Get('catalog')
  catalog(): Record<string, unknown> {
    return {
      skills: [{
        id: 'weather.current',
        risk: 'low',
        description: '查询指定地点的实时天气。',
        requires_confirmation: false,
      }],
    };
  }

  @Post('weather.current/invoke')
  invoke(@Body() body: WeatherCurrentRequestDto): Promise<unknown> {
    return this.weatherService.getCurrentWeather(body);
  }
}
