import { Controller, Get } from '@nestjs/common';
import { readServerRuntimeConfig } from '../config/runtime-config';

@Controller('health')
export class HealthController {
  @Get()
  async health(): Promise<Record<string, unknown>> {
    const config = readServerRuntimeConfig();
    let aiReady = false;
    try {
      const response = await fetch(`${config.pythonAiBaseUrl}/healthz`, {
        signal: AbortSignal.timeout(2000),
      });
      aiReady = response.ok;
    } catch {
      aiReady = false;
    }
    return {
      status: 'ok',
      mode: 'local-midterm',
      database: 'sqlite',
      aiService: aiReady ? 'ready' : 'unavailable',
    };
  }
}
