import { Module } from '@nestjs/common';
import { DatabaseService } from './database.service';
import { DATABASE_FILE_PATH } from './database.tokens';

@Module({
  providers: [
    {
      provide: DATABASE_FILE_PATH,
      useValue: undefined,
    },
    DatabaseService,
  ],
  exports: [DatabaseService],
})
export class DatabaseModule {}
