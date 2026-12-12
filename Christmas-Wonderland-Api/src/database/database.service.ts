import { Injectable } from '@nestjs/common';
import { InjectConnection } from '@nestjs/mongoose';
import { ClientSession, Connection } from 'mongoose';
import { Counter } from './counter.schema';

/**
 * Allocates `count` sequential integer IDs from the `counters` collection.
 * Returns the first allocated ID (so allocated IDs are `first .. first + count - 1`).
 */
export async function allocateIds(
  connection: Connection,
  sequenceName: string,
  count = 1,
  session?: ClientSession,
): Promise<number> {
  if (count <= 0) return 0;
  const CounterModel = connection.model<Counter>(Counter.name);
  const doc = await CounterModel.findOneAndUpdate(
    { _id: sequenceName },
    { $inc: { seq: count } },
    { upsert: true, new: true, session },
  ).exec();
  return doc.seq - count + 1;
}

@Injectable()
export class DatabaseService {
  private readonly locks = new Map<string, Promise<void>>();
  private txSupported: boolean | null = null;

  constructor(@InjectConnection() private readonly connection: Connection) {}

  async nextId(sequenceName: string, session?: ClientSession): Promise<number> {
    return allocateIds(this.connection, sequenceName, 1, session);
  }

  async nextIds(
    sequenceName: string,
    count: number,
    session?: ClientSession,
  ): Promise<number> {
    return allocateIds(this.connection, sequenceName, count, session);
  }

  /** Serialises work sharing the same lock key within this Node process. */
  async withLock<T>(key: string, fn: () => Promise<T>): Promise<T> {
    const prev = this.locks.get(key) ?? Promise.resolve();
    let release!: () => void;
    const current = new Promise<void>((res) => {
      release = res;
    });
    const tail = prev.then(() => current, () => current);
    this.locks.set(key, tail);

    await prev;
    try {
      return await fn();
    } finally {
      release();
      if (this.locks.get(key) === tail) {
        this.locks.delete(key);
      }
    }
  }

  private async supportsTransactions(): Promise<boolean> {
    if (this.txSupported !== null) return this.txSupported;
    try {
      const hello = await this.connection.db?.admin().command({ hello: 1 });
      this.txSupported = Boolean(hello?.setName || hello?.msg === 'isdbgrid');
    } catch {
      this.txSupported = false;
    }
    return this.txSupported;
  }

  /**
   * Runs `fn` inside a MongoDB transaction when connected to a replica set / Atlas,
   * or without a session on standalone dev instances, optionally serialised by `lockKey`.
   */
  async inTransaction<T>(
    fn: (session: ClientSession | undefined) => Promise<T>,
    lockKey?: string,
  ): Promise<T> {
    const execute = async () => {
      if (!(await this.supportsTransactions())) {
        return fn(undefined);
      }
      const session = await this.connection.startSession();
      try {
        let result!: T;
        await session.withTransaction(async () => {
          result = await fn(session);
        });
        return result;
      } finally {
        await session.endSession();
      }
    };

    return lockKey ? this.withLock(lockKey, execute) : execute();
  }
}

