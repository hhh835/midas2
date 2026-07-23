import { ValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import { readServerRuntimeConfig } from './config/runtime-config';
import { loadEnvFile } from './shared/env-loader';
import { HttpErrorFilter } from './shared/http-error.filter';

async function bootstrap(): Promise<void> {
  loadEnvFile();
  const config = readServerRuntimeConfig();
  const app = await NestFactory.create(AppModule);
  app.useGlobalPipes(new ValidationPipe({
    whitelist: true,
    transform: true,
    forbidNonWhitelisted: true,
  }));
  app.useGlobalFilters(new HttpErrorFilter());
  await app.listen(config.port, config.host);
  console.log(`Midas2 Nest server: http://localhost:${config.port}`);
}

void bootstrap();
