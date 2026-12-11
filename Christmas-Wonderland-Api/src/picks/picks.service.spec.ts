import { BadRequestException, ConflictException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { DataSource } from 'typeorm';
import { PicksService } from './picks.service';
import { Participant, ParticipantCategory, ParticipantRole } from '../entities/participant.entity';
import { Pick } from '../entities/pick.entity';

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

    const mockDataSource = {
      transaction: jest.fn(async (cb: (manager: any) => Promise<any>) => {
        // Serialize transactions to simulate InnoDB SELECT ... FOR UPDATE row locking
        const prev = lockChain;
        let release!: () => void;
        lockChain = new Promise<void>((res) => {
          release = res;
        });
        await prev;
        try {
          const manager = {
            createQueryBuilder: jest.fn((entity: any) => {
              const qb: any = {
                setLock: () => qb,
                orderBy: () => qb,
                where: () => qb,
                getMany: async () => {
                  if (entity === Participant) return [...participants];
                  if (entity === Pick) return [...picks];
                  return [];
                },
              };
              return qb;
            }),
            create: (_entity: any, data: Partial<Pick>) => ({
              id: picks.length + 1,
              createdAt: new Date(),
              ...data,
            }),
            save: async (_entity: any, pick: Pick) => {
              picks.push(pick);
              return pick;
            },
          };
          return await cb(manager);
        } finally {
          release();
        }
      }),
    } as unknown as DataSource;

    const mockConfig = {
      get: jest.fn().mockReturnValue('true'),
    } as unknown as ConfigService;

    service = new PicksService(
      mockDataSource,
      mockConfig,
      {} as any,
      {} as any,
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
