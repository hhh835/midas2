export enum ErrorCode {
  BAD_REQUEST = 'BAD_REQUEST',
  EMPTY_MESSAGE = 'EMPTY_MESSAGE',
  SESSION_NOT_FOUND = 'SESSION_NOT_FOUND',
  AI_UNAVAILABLE = 'AI_UNAVAILABLE',
  AI_TIMEOUT = 'AI_TIMEOUT',
  WEATHER_PROVIDER_ERROR = 'WEATHER_PROVIDER_ERROR',
  LOCATION_NOT_FOUND = 'LOCATION_NOT_FOUND',
  LOCATION_RESOLVE_FAILED = 'LOCATION_RESOLVE_FAILED',
  INTERNAL_ERROR = 'INTERNAL_ERROR',
}

export class AppError extends Error {
  constructor(
    public readonly statusCode: number,
    public readonly code: ErrorCode,
    public readonly clientMessage: string,
  ) {
    super(clientMessage);
  }
}
