export interface ServerRuntimeConfig {
  host: string;
  port: number;
  pythonAiBaseUrl: string;
  pythonAiTimeoutMs: number;
  qweatherApiKey?: string;
  qweatherApiHost?: string;
  qweatherGeoApiHost?: string;
}

export function readServerRuntimeConfig(): ServerRuntimeConfig {
  return {
    host: process.env.HOST?.trim() || '127.0.0.1',
    port: readPositiveInteger('PORT', 3000),
    pythonAiBaseUrl: (process.env.PYTHON_AI_BASE_URL?.trim() || 'http://127.0.0.1:8000')
      .replace(/\/$/u, ''),
    pythonAiTimeoutMs: readPositiveInteger('PYTHON_AI_TIMEOUT_MS', 120000),
    qweatherApiKey: optional('QWEATHER_API_KEY'),
    qweatherApiHost: optional('QWEATHER_API_HOST'),
    qweatherGeoApiHost: optional('QWEATHER_GEO_API_HOST'),
  };
}

function readPositiveInteger(key: string, fallback: number): number {
  const value = process.env[key]?.trim();
  if (!value) return fallback;
  const parsed = Number(value);
  if (!Number.isInteger(parsed) || parsed <= 0) {
    throw new Error(`${key} must be a positive integer.`);
  }
  return parsed;
}

function optional(key: string): string | undefined {
  const value = process.env[key]?.trim();
  return value || undefined;
}
