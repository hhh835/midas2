import {
  ArgumentsHost,
  Catch,
  ExceptionFilter,
  HttpException,
} from '@nestjs/common';
import { AppError, ErrorCode } from './constants';

@Catch()
export class HttpErrorFilter implements ExceptionFilter {
  catch(exception: unknown, host: ArgumentsHost): void {
    const response = host.switchToHttp().getResponse<{
      status: (code: number) => { json: (body: unknown) => void };
    }>();
    if (exception instanceof AppError) {
      response.status(exception.statusCode).json({
        error: { code: exception.code, message: exception.clientMessage },
      });
      return;
    }
    if (exception instanceof HttpException) {
      response.status(exception.getStatus()).json({
        error: { code: ErrorCode.BAD_REQUEST, message: 'Request validation failed.' },
      });
      return;
    }
    console.error(exception);
    response.status(500).json({
      error: { code: ErrorCode.INTERNAL_ERROR, message: 'Internal server error.' },
    });
  }
}
