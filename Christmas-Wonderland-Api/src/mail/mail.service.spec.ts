import { ForbiddenException } from '@nestjs/common';
import { MailSenderRole } from '../entities/mail-message.entity';
import { MailService } from './mail.service';

const mockNotifications = { notifyNewMail: jest.fn() };

describe('MailService', () => {
  it('never leaks sender IDs and labels messages as You / Your Child / Your Secret Santa', async () => {
    const mockMailRepo = {
      find: jest
        .fn()
        .mockResolvedValueOnce([
          {
            id: 1,
            pickId: 10,
            senderRole: MailSenderRole.SANTA,
            body: 'Ho ho ho!',
            reaction: null,
            createdAt: new Date('2026-12-10T10:00:00Z'),
          },
        ])
        .mockResolvedValueOnce([
          {
            id: 2,
            pickId: 20,
            senderRole: MailSenderRole.SANTA,
            body: 'Guess who?',
            reaction: '🎄',
            createdAt: new Date('2026-12-10T11:00:00Z'),
          },
        ]),
    };
    const mockPickRepo = {
      findOne: jest
        .fn()
        .mockResolvedValueOnce({ id: 10, pickerId: 1, receiverId: 2 })
        .mockResolvedValueOnce({ id: 20, pickerId: 3, receiverId: 1 }),
    };

    const service = new MailService(mockMailRepo as any, mockPickRepo as any, mockNotifications as any);
    const threads = await service.getThreads(1);

    expect(threads.childThread[0].senderLabel).toBe('You');
    expect((threads.childThread[0] as any).senderId).toBeUndefined();
    expect(threads.santaThread[0].senderLabel).toBe('Your Secret Santa');
    expect((threads.santaThread[0] as any).senderId).toBeUndefined();
  });

  it('rejects reacting to a message from another user thread', async () => {
    const mockMailRepo = {
      findOne: jest.fn().mockResolvedValue({ id: 99, pickId: 50 }),
    };
    const mockPickRepo = {
      findOne: jest.fn().mockResolvedValue({ id: 50, pickerId: 2, receiverId: 3 }),
    };

    const service = new MailService(mockMailRepo as any, mockPickRepo as any, mockNotifications as any);
    await expect(service.reactToMessage(1, 99, '❤️')).rejects.toThrow(
      ForbiddenException,
    );
  });
});
