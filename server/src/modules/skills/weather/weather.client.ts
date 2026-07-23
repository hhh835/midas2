import { Injectable, Logger } from '@nestjs/common';
import { readServerRuntimeConfig } from '../../../config/runtime-config';

export type WeatherClientErrorKind =
  | 'configuration'
  | 'network'
  | 'upstream'
  | 'not_found'
  | 'invalid_response';

export class WeatherClientError extends Error {
  constructor(
    public readonly kind: WeatherClientErrorKind,
    message: string,
    public readonly upstreamCode = '',
  ) {
    super(message);
  }
}

export interface WeatherCoordinates {
  longitude: number;
  latitude: number;
}

export interface WeatherLocationLookupOptions {
  adm?: string;
  range?: string;
  number?: number;
  lang?: string;
}

export interface WeatherNowOptions {
  lang?: string;
  unit?: 'm' | 'i';
}

export interface WeatherLocation {
  name: string;
  id: string;
  lat: string;
  lon: string;
  adm2: string;
  adm1: string;
  country: string;
  tz: string;
  utcOffset: string;
  isDst: string;
  type: string;
  rank: string;
  fxLink: string;
}

export interface WeatherRefer {
  sources: string[];
  license: string[];
}

export interface WeatherNow {
  obsTime: string;
  temp: string;
  feelsLike: string;
  icon: string;
  text: string;
  wind360: string;
  windDir: string;
  windScale: string;
  windSpeed: string;
  humidity: string;
  precip: string;
  pressure: string;
  vis: string;
  cloud?: string;
  dew?: string;
}

export interface WeatherNowResult {
  updateTime: string;
  fxLink: string;
  now: WeatherNow;
  refer: WeatherRefer;
}

type QWeatherRequestKind = 'geo' | 'weather_now';

@Injectable()
export class WeatherClient {
  private readonly logger = new Logger(WeatherClient.name);
  private readonly timeoutMs = 10000;

  async lookupLocationByText(
    locationText: string,
    options: WeatherLocationLookupOptions = {},
  ): Promise<WeatherLocation[]> {
    const location = locationText.trim();
    if (!location) {
      throw new WeatherClientError('configuration', 'Weather location text must not be empty.');
    }

    return this.lookupLocation(location, options);
  }

  async lookupLocationByCoordinates(
    longitude: number,
    latitude: number,
    options: WeatherLocationLookupOptions = {},
  ): Promise<WeatherLocation[]> {
    return this.lookupLocation(this.formatCoordinates({ longitude, latitude }), options);
  }

  async getNowWeather(
    locationOrCoordinates: string | WeatherCoordinates,
    options: WeatherNowOptions = {},
  ): Promise<WeatherNowResult> {
    const config = this.readQWeatherConfig();
    const location = typeof locationOrCoordinates === 'string'
      ? locationOrCoordinates.trim()
      : this.formatCoordinates(locationOrCoordinates);

    if (!location) {
      throw new WeatherClientError('configuration', 'Weather location must not be empty.');
    }

    const url = this.buildUrl(config.apiBaseUrl, '/v7/weather/now', {
      location,
      lang: options.lang,
      unit: options.unit,
    });
    const payload = await this.getJson(url, config.apiKey, 'weather_now');

    if (!this.isWeatherNowPayload(payload)) {
      throw new WeatherClientError(
        'invalid_response',
        'QWeather weather now response has unexpected shape.',
      );
    }

    return {
      updateTime: payload.updateTime,
      fxLink: payload.fxLink,
      now: payload.now,
      refer: this.normalizeRefer(payload.refer),
    };
  }

  private async lookupLocation(
    location: string,
    options: WeatherLocationLookupOptions,
  ): Promise<WeatherLocation[]> {
    const config = this.readQWeatherConfig();
    const url = this.buildUrl(config.geoBaseUrl, '/geo/v2/city/lookup', {
      location,
      adm: options.adm,
      range: options.range,
      number: options.number,
      lang: options.lang,
    });
    const payload = await this.getJson(url, config.apiKey, 'geo');

    if (!this.isLocationLookupPayload(payload)) {
      throw new WeatherClientError(
        'invalid_response',
        'QWeather location lookup response has unexpected shape.',
      );
    }

    if (payload.location.length === 0) {
      throw new WeatherClientError('not_found', `QWeather location not found: ${location}`);
    }

    return payload.location;
  }

  private readQWeatherConfig(): {
    apiKey: string;
    apiBaseUrl: string;
    geoBaseUrl: string;
  } {
    const config = readServerRuntimeConfig();
    const apiKey = config.qweatherApiKey;
    const apiBaseUrl = this.normalizeBaseUrl(config.qweatherApiHost, 'QWEATHER_API_HOST');
    const geoBaseUrl = this.normalizeBaseUrl(
      config.qweatherGeoApiHost,
      'QWEATHER_GEO_API_HOST',
    );

    if (!apiKey) {
      throw new WeatherClientError(
        'configuration',
        'QWEATHER_API_KEY is not configured.',
      );
    }

    return {
      apiKey,
      apiBaseUrl,
      geoBaseUrl,
    };
  }

  private normalizeBaseUrl(value: string | undefined, key: string): string {
    if (!value) {
      throw new WeatherClientError('configuration', `${key} is not configured.`);
    }

    const withProtocol = /^https?:\/\//i.test(value) ? value : `https://${value}`;

    try {
      const url = new URL(withProtocol);
      if (!url.hostname) {
        throw new Error('missing hostname');
      }
      url.pathname = url.pathname.replace(/\/+$/u, '');
      url.search = '';
      url.hash = '';
      return url.toString().replace(/\/$/u, '');
    } catch {
      throw new WeatherClientError('configuration', `${key} must be a valid API host.`);
    }
  }

  private buildUrl(
    baseUrl: string,
    pathname: string,
    params: Record<string, string | number | undefined>,
  ): URL {
    const url = new URL(pathname, `${baseUrl}/`);

    for (const [key, value] of Object.entries(params)) {
      if (value !== undefined && String(value).trim() !== '') {
        url.searchParams.set(key, String(value));
      }
    }

    return url;
  }

  private async getJson(
    url: URL,
    apiKey: string,
    kind: QWeatherRequestKind,
  ): Promise<unknown> {
    this.logger.log(`Calling QWeather kind=${kind} host=${url.host}`);

    let response: Response;

    try {
      response = await fetch(url, {
        method: 'GET',
        headers: {
          'X-QW-Api-Key': apiKey,
          Accept: 'application/json',
        },
        signal: AbortSignal.timeout(this.timeoutMs),
      });
    } catch (error) {
      const message = this.isTimeoutError(error)
        ? `QWeather request timed out after ${this.timeoutMs}ms.`
        : 'QWeather network request failed.';
      this.logger.warn(`QWeather request failed kind=${kind} host=${url.host} reason=network`);
      throw new WeatherClientError('network', message);
    }

    if (response.status === 204) {
      this.logger.warn(
        `QWeather request failed kind=${kind} host=${url.host} status=204 code=204`,
      );
      throw new WeatherClientError(
        'not_found',
        'QWeather request failed with status=204 code=204.',
        '204',
      );
    }

    let payload: unknown;
    try {
      payload = await response.json();
    } catch {
      if (!response.ok) {
        const errorKind = response.status === 404 ? 'not_found' : 'upstream';
        this.logger.warn(
          `QWeather request failed kind=${kind} host=${url.host} status=${response.status} code=unknown`,
        );
        throw new WeatherClientError(
          errorKind,
          `QWeather request failed with status=${response.status} code=unknown.`,
        );
      }

      this.logger.warn(
        `QWeather request failed kind=${kind} host=${url.host} reason=invalid_json status=${response.status}`,
      );
      throw new WeatherClientError('invalid_response', 'QWeather returned invalid JSON.');
    }

    const code = this.extractCode(payload);
    if (!response.ok || code !== '200') {
      const errorKind = code === '204' || code === '404' || response.status === 404
        ? 'not_found'
        : 'upstream';
      this.logger.warn(
        `QWeather request failed kind=${kind} host=${url.host} status=${response.status} code=${code || 'unknown'}`,
      );
      throw new WeatherClientError(
        errorKind,
        `QWeather request failed with status=${response.status} code=${code || 'unknown'}.`,
        code,
      );
    }

    this.logger.log(`QWeather request succeeded kind=${kind} host=${url.host}`);
    return payload;
  }

  private extractCode(payload: unknown): string {
    if (typeof payload === 'object' && payload !== null && 'code' in payload) {
      const code = (payload as { code: unknown }).code;
      return typeof code === 'string' ? code : '';
    }

    return '';
  }

  private formatCoordinates(coordinates: WeatherCoordinates): string {
    const { longitude, latitude } = coordinates;
    if (!Number.isFinite(longitude) || !Number.isFinite(latitude)) {
      throw new WeatherClientError(
        'configuration',
        'Weather coordinates must be finite numbers.',
      );
    }

    return `${longitude},${latitude}`;
  }

  private normalizeRefer(refer: unknown): WeatherRefer {
    if (typeof refer !== 'object' || refer === null) {
      return {
        sources: [],
        license: [],
      };
    }

    const candidate = refer as Partial<WeatherRefer>;
    return {
      sources: Array.isArray(candidate.sources)
        ? candidate.sources.filter((source): source is string => typeof source === 'string')
        : [],
      license: Array.isArray(candidate.license)
        ? candidate.license.filter((license): license is string => typeof license === 'string')
        : [],
    };
  }

  private isLocationLookupPayload(payload: unknown): payload is {
    code: '200';
    location: WeatherLocation[];
    refer?: WeatherRefer;
  } {
    if (typeof payload !== 'object' || payload === null) {
      return false;
    }

    const candidate = payload as { location?: unknown };
    return Array.isArray(candidate.location) && candidate.location.every((location) =>
      this.isWeatherLocation(location),
    );
  }

  private isWeatherLocation(value: unknown): value is WeatherLocation {
    if (typeof value !== 'object' || value === null) {
      return false;
    }

    const candidate = value as Partial<WeatherLocation>;
    return [
      candidate.name,
      candidate.id,
      candidate.lat,
      candidate.lon,
      candidate.adm2,
      candidate.adm1,
      candidate.country,
      candidate.tz,
      candidate.utcOffset,
      candidate.isDst,
      candidate.type,
      candidate.rank,
      candidate.fxLink,
    ].every((field) => typeof field === 'string');
  }

  private isWeatherNowPayload(payload: unknown): payload is {
    code: '200';
    updateTime: string;
    fxLink: string;
    now: WeatherNow;
    refer?: WeatherRefer;
  } {
    if (typeof payload !== 'object' || payload === null) {
      return false;
    }

    const candidate = payload as Partial<WeatherNowResult> & { now?: unknown };
    return (
      typeof candidate.updateTime === 'string' &&
      typeof candidate.fxLink === 'string' &&
      this.isWeatherNow(candidate.now)
    );
  }

  private isWeatherNow(value: unknown): value is WeatherNow {
    if (typeof value !== 'object' || value === null) {
      return false;
    }

    const candidate = value as Partial<WeatherNow>;
    return [
      candidate.obsTime,
      candidate.temp,
      candidate.feelsLike,
      candidate.icon,
      candidate.text,
      candidate.wind360,
      candidate.windDir,
      candidate.windScale,
      candidate.windSpeed,
      candidate.humidity,
      candidate.precip,
      candidate.pressure,
      candidate.vis,
    ].every((field) => typeof field === 'string');
  }

  private isTimeoutError(error: unknown): boolean {
    return (
      error instanceof DOMException && error.name === 'TimeoutError'
    ) || (
      error instanceof Error && error.name === 'AbortError'
    );
  }
}
