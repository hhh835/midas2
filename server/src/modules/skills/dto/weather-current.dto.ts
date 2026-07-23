import { Type } from 'class-transformer';
import {
  IsIn,
  IsNotEmpty,
  IsNumber,
  IsObject,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
  ValidateIf,
  ValidateNested,
} from 'class-validator';
import { WeatherNow, WeatherRefer } from '../weather/weather.client';

export type WeatherSourceType = 'coordinates' | 'text';

export class WeatherCurrentSourceDto {
  @IsIn(['coordinates', 'text'])
  type!: WeatherSourceType;

  @ValidateIf((source: WeatherCurrentSourceDto) => source.type === 'coordinates')
  @Type(() => Number)
  @IsNumber({ allowInfinity: false, allowNaN: false })
  @Min(-180)
  @Max(180)
  longitude?: number;

  @ValidateIf((source: WeatherCurrentSourceDto) => source.type === 'coordinates')
  @Type(() => Number)
  @IsNumber({ allowInfinity: false, allowNaN: false })
  @Min(-90)
  @Max(90)
  latitude?: number;

  @ValidateIf((source: WeatherCurrentSourceDto) => source.type === 'text')
  @IsString()
  @IsNotEmpty()
  @MaxLength(120)
  value?: string;
}

export class WeatherCurrentRequestDto {
  @IsObject()
  @ValidateNested()
  @Type(() => WeatherCurrentSourceDto)
  source!: WeatherCurrentSourceDto;

  @IsOptional()
  @IsString()
  @MaxLength(12)
  lang?: string;

  @IsOptional()
  @IsIn(['m', 'i'])
  unit?: 'm' | 'i';
}

export interface WeatherCurrentLocationDto {
  id: string;
  name: string;
  adm1: string;
  adm2: string;
  country: string;
  lat: string;
  lon: string;
}

export interface WeatherCurrentWeatherDto {
  updateTime: string;
  fxLink: string;
  now: WeatherNow;
  refer: WeatherRefer;
}

export interface WeatherPetSummaryDto {
  iconCode: string;
  temperature: string;
  weatherText: string;
  cityName: string;
  summary: string;
}

export interface WeatherCacheDto {
  hit: boolean;
  key: string;
  expiresAt: string;
}

export interface WeatherCurrentResponseDto {
  location: WeatherCurrentLocationDto;
  weather: WeatherCurrentWeatherDto;
  petSummary: WeatherPetSummaryDto;
  cache: WeatherCacheDto;
}
