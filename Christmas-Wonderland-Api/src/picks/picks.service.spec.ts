import { BadRequestException, ConflictException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { DatabaseService } from '../database/database.service';
import { Participant, ParticipantCategory, ParticipantRole } from '../entities/participant.entity';
import { Pick } from '../entities/pick.entity';
import { PicksService } from './picks.service';

function makeParticipant(id: number, name: string): Participant {
  return {
    id,
    name,
    email: `${name.toLowerCase()}@company.com`,
    category: ParticipantCategory.EMPLOYEE,
    empId: `E${id}`,
    role: ParticipantRole.USER,
  };
}

function queryChain<T>(itemsFn: () => T[]) {
  return {
    sort: () => queryChain(itemsFn),
    session: () => queryChain(itemsFn),
    lean: () => queryChain(itemsFn),
    exec: async () => itemsFn(),
  };
}

describe('PicksService', () => {
  let participants: Participant[];
  let picks: Pick[];
  let service: PicksService;
  let lockChain: Promise<void>;

  beforeEach(() => {
    participants = [
      makeParticipant(1, 'Alice'),
      makeParticipant(2, 'Bob'),
      makeParticipant(3, 'Charlie'),
    ];
    picks = [];
    lockChain = Promise.resolve();

    const mockDb = {
      nextId: jest.fn(async () => picks.length + 1),
      inTransaction: jest.fn(async (cb: (session: any) => Promise<any>) => {
        const prev = lockChain;
        let release!: () => void;
        lockChain = new Promise<void>((res) => {
          release = res;
        });
        await prev;
        try {
          return await cb(undefined);
        } finally {
          release();
        }
      }),
    } as unknown as DatabaseService;

    const mockParticipantModel = {
      find: jest.fn(() => queryChain(() => [...participants])),
    };

    const mockPickModel = {
      find: jest.fn(() => queryChain(() => [...picks])),
      create: jest.fn(async (docs: Partial<Pick>[]) => {
        const created = docs.map((d) => ({
          id: d.id ?? picks.length + 1,
          pickerId: d.pickerId!,
          receiverId: d.receiverId!,
          createdAt: new Date(),
        }));
        picks.push(...(created as Pick[]));
        return created;
      }),
    };

    const mockConfig = {
      get: jest.fn().mockReturnValue('true'),
    } as unknown as ConfigService;

    service = new PicksService(
      mockDb,
      mockConfig,
      mockParticipantModel as any,
      mockPickModel as any,
    );
  });

  it('rejects self-pick', async () => {
    await expect(service.createPick(participants[0], 1)).rejects.toThrow(
      BadRequestException,
    );
  });

  it('rejects double-pick by the same user', async () => {
    await service.createPick(participants[0], 2);
    await expect(service.createPick(participants[0], 3)).rejects.toThrow(
      ConflictException,
    );
  });

  it('rejects picking an already taken card with 409', async () => {
    await service.createPick(participants[0], 2);
    await expect(service.createPick(participants[2], 2)).rejects.toThrow(
      ConflictException,
    );
  });

  it('prevents last-person deadlock', async () => {
    // Alice(1) picks Bob(2).
    // Now remaining pickers: Bob(2), Charlie(3). Remaining receivers: Alice(1), Charlie(3).
    // If Bob(2) tries to pick Alice(1), Charlie(3) would be left with only Charlie(3)!
    await service.createPick(participants[0], 2);
    await expect(service.createPick(participants[1], 1)).rejects.toThrow(
      'Please choose a different card',
    );
    // Bob(2) picking Charlie(3) succeeds, leaving Charlie(3) -> Alice(1)
    const res = await service.createPick(participants[1], 3);
    expect(res.id).toBe(3);
  });

  it('handles concurrent picks safely so only one succeeds for the same card', async () => {
    // Alice(1) and Charlie(3) both try to pick Bob(2) concurrently
    const results = await Promise.allSettled([
      service.createPick(participants[0], 2),
      service.createPick(participants[2], 2),
    ]);

    const fulfilled = results.filter((r) => r.status === 'fulfilled');
    const rejected = results.filter((r) => r.status === 'rejected');

    expect(fulfilled).toHaveLength(1);
    expect(rejected).toHaveLength(1);
  });
});
