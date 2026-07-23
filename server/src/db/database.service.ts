import { Inject, Injectable, OnModuleDestroy, Optional } from '@nestjs/common';
import { existsSync, mkdirSync, readFileSync, readdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { DatabaseSync, SQLInputValue } from 'node:sqlite';
import { DATABASE_FILE_PATH } from './database.tokens';

type QueryParams = Record<string, SQLInputValue>;
type QueryArgs = QueryParams | SQLInputValue[];

/**
 * Midas2 中期版本只使用 Node 内置 SQLite。
 * 不包含远端数据库连接或其他数据库兼容层。
 */
@Injectable()
export class DatabaseService implements OnModuleDestroy {
  private readonly database: DatabaseSync;

  constructor(
    @Optional()
    @Inject(DATABASE_FILE_PATH)
    databaseFilePath?: string,
  ) {
    const resolvedPath = this.resolveDatabaseFilePath(databaseFilePath);
    if (resolvedPath !== ':memory:') {
      mkdirSync(dirname(resolvedPath), { recursive: true });
    }

    this.database = new DatabaseSync(resolvedPath);
    this.database.exec('PRAGMA foreign_keys = ON');
    this.applyMigrations();
  }

  get<T extends object>(sql: string, params: QueryArgs = {}): T | null {
    const statement = this.database.prepare(sql);
    const row = Array.isArray(params) ? statement.get(...params) : statement.get(params);
    return (row as T | undefined) ?? null;
  }

  all<T extends object>(sql: string, params: QueryArgs = {}): T[] {
    const statement = this.database.prepare(sql);
    return (Array.isArray(params) ? statement.all(...params) : statement.all(params)) as T[];
  }

  run(sql: string, params: QueryArgs = {}): void {
    const statement = this.database.prepare(sql);
    if (Array.isArray(params)) {
      statement.run(...params);
      return;
    }
    statement.run(params);
  }

  transaction<T>(work: () => T): T {
    this.database.exec('BEGIN IMMEDIATE');
    try {
      const result = work();
      this.database.exec('COMMIT');
      return result;
    } catch (error) {
      this.database.exec('ROLLBACK');
      throw error;
    }
  }

  onModuleDestroy(): void {
    this.database.close();
  }

  getDriver(): 'sqlite' {
    return 'sqlite';
  }

  private resolveDatabaseFilePath(value: string | undefined): string {
    const configured = value?.trim() || process.env.MIDAS_SERVER_DB_PATH?.trim();
    return configured || join(process.cwd(), '.data', 'midas2.sqlite');
  }

  private applyMigrations(): void {
    const migrationsDir = join(__dirname, '..', '..', 'db', 'migrations');
    if (!existsSync(migrationsDir)) {
      return;
    }

    const files = readdirSync(migrationsDir)
      .filter((name) => name.endsWith('.sql'))
      .sort();
    for (const fileName of files) {
      this.database.exec(readFileSync(join(migrationsDir, fileName), 'utf8'));
    }
  }
}
