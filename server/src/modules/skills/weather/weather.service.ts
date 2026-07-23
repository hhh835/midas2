import { Injectable, Logger } from '@nestjs/common';
import { AppError, ErrorCode } from '../../../shared/constants';
import {
  WeatherCurrentLocationDto,
  WeatherCurrentRequestDto,
  WeatherCurrentResponseDto,
  WeatherCurrentWeatherDto,
  WeatherPetSummaryDto,
} from '../dto/weather-current.dto';
import {
  WeatherClient,
  WeatherClientError,
  WeatherLocation,
  WeatherNowResult,
} from './weather.client';

interface WeatherCacheEntry {
  weather: WeatherNowResult;
  expiresAtMs: number;
}

@Injectable()
export class WeatherService {
  private readonly logger = new Logger(WeatherService.name);
  private readonly weatherCache = new Map<string, WeatherCacheEntry>();
  private readonly weatherCacheTtlMs = 15 * 60 * 1000;

  constructor(private readonly weatherClient: WeatherClient) {}

  async getCurrentWeather(
    body: WeatherCurrentRequestDto,
  ): Promise<WeatherCurrentResponseDto> {
    const lang = body.lang?.trim() || 'zh';
    const unit = body.unit ?? 'm';
    const location = await this.resolveLocation(body, lang);
    const cacheKey = `location:${location.id}`;
    const cachedWeather = this.getCachedWeather(cacheKey);

    if (cachedWeather) {
      this.logger.log(`Weather cache hit key=${cacheKey}`);
      return this.buildResponse(location, cachedWeather.weather, {
        hit: true,
        key: cacheKey,
        expiresAtMs: cachedWeather.expiresAtMs,
        unit,
      });
    }

    this.logger.log(`Weather cache miss key=${cacheKey}`);

    let weather: WeatherNowResult;
    try {
      weather = await this.weatherClient.getNowWeather(location.id, { lang, unit });
    } catch (error) {
      throw this.mapWeatherFetchError(error);
    }

    const expiresAtMs = Date.now() + this.weatherCacheTtlMs;
    this.weatherCache.set(cacheKey, {
      weather,
      expiresAtMs,
    });

    return this.buildResponse(location, weather, {
      hit: false,
      key: cacheKey,
      expiresAtMs,
      unit,
    });
  }

  private async resolveLocation(
    body: WeatherCurrentRequestDto,
    lang: string,
  ): Promise<WeatherLocation> {
    if (body.source.type === 'coordinates') {
      const longitude = body.source.longitude;
      const latitude = body.source.latitude;

      if (
        typeof longitude !== 'number' ||
        typeof latitude !== 'number' ||
        !Number.isFinite(longitude) ||
        !Number.isFinite(latitude)
      ) {
        throw new AppError(
          422,
          ErrorCode.LOCATION_RESOLVE_FAILED,
          'Location coordinates are invalid.',
        );
      }

      try {
        const locations = await this.weatherClient.lookupLocationByCoordinates(
          longitude,
          latitude,
          { lang, number: 1 },
        );
        if (locations.length === 0) {
          throw new WeatherClientError('not_found', 'Location coordinates could not be resolved.');
        }
        return locations[0];
      } catch (error) {
        throw this.mapLocationResolveError(error, 'coordinates');
      }
    }

    const locationText = body.source.value?.trim() ?? '';
    if (!locationText) {
      throw new AppError(
        404,
        ErrorCode.LOCATION_NOT_FOUND,
        'Location was not found.',
      );
    }

    try {
      const locations = await this.weatherClient.lookupLocationByText(locationText, {
        lang,
        number: 1,
      });
      if (locations.length === 0) {
        throw new WeatherClientError('not_found', 'Location was not found.');
      }
      return locations[0];
    } catch (error) {
      throw this.mapLocationResolveError(error, 'text');
    }
  }

  private getCachedWeather(cacheKey: string): WeatherCacheEntry | undefined {
    const cached = this.weatherCache.get(cacheKey);
    if (!cached) {
      return undefined;
    }

    if (cached.expiresAtMs <= Date.now()) {
      this.weatherCache.delete(cacheKey);
      return undefined;
    }

    return cached;
  }

  private buildResponse(
    location: WeatherLocation,
    weather: WeatherNowResult,
    cache: {
      hit: boolean;
      key: string;
      expiresAtMs: number;
      unit: 'm' | 'i';
    },
  ): WeatherCurrentResponseDto {
    const locationDto: WeatherCurrentLocationDto = {
      id: location.id,
      name: location.name,
      adm1: location.adm1,
      adm2: location.adm2,
      country: location.country,
      lat: location.lat,
      lon: location.lon,
    };
    const weatherDto: WeatherCurrentWeatherDto = {
      updateTime: weather.updateTime,
      fxLink: weather.fxLink,
      now: weather.now,
      refer: weather.refer,
    };

    return {
      location: locationDto,
      weather: weatherDto,
      petSummary: this.buildPetSummary(location.name, weather, cache.unit),
      cache: {
        hit: cache.hit,
        key: cache.key,
        expiresAt: new Date(cache.expiresAtMs).toISOString(),
      },
    };
  }

  private buildPetSummary(
    cityName: string,
    weather: WeatherNowResult,
    unit: 'm' | 'i',
  ): WeatherPetSummaryDto {
    const unitLabel = unit === 'i' ? '\u00b0F' : '\u00b0C';
    return {
      iconCode: weather.now.icon,
      temperature: weather.now.temp,
      weatherText: weather.now.text,
      cityName,
      summary: `${cityName}\u73b0\u5728${weather.now.text}\uff0c${weather.now.temp}${unitLabel}\u3002`,
    };
  }

  private mapLocationResolveError(error: unknown, sourceType: 'coordinates' | 'text'): AppError {
    if (error instanceof WeatherClientError && error.kind === 'not_found') {
      if (sourceType === 'coordinates') {
        return new AppError(
          422,
          ErrorCode.LOCATION_RESOLVE_FAILED,
          'Location coordinates could not be resolved.',
        );
      }

      return new AppError(
        404,
        ErrorCode.LOCATION_NOT_FOUND,
        'Location was not found.',
      );
    }

    return this.mapWeatherFetchError(error);
  }

  private mapWeatherFetchError(error: unknown): AppError {
    if (error instanceof WeatherClientError) {
      this.logger.warn(`Weather provider failed kind=${error.kind} message=${error.message}`);
      return new AppError(
        502,
        ErrorCode.WEATHER_PROVIDER_ERROR,
        'Weather provider request failed.',
      );
    }

    this.logger.error('Weather skill failed with unknown error.');
    return new AppError(
      502,
      ErrorCode.WEATHER_PROVIDER_ERROR,
      'Weather provider request failed.',
    );
  }
}
