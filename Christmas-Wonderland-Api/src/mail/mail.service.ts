import { ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { MailMessage, MailSenderRole } from '../entities/mail-message.entity';
import { Pick } from '../entities/pick.entity';
import { NotificationsService } from '../notifications/notifications.service';

@Injectable()
export class MailService {
  constructor(
    @InjectRepository(MailMessage)
    private readonly mailRepo: Repository<MailMessage>,
    @InjectRepository(Pick)
    private readonly pickRepo: Repository<Pick>,
    private readonly notifications: NotificationsService,
  ) {}

  async getThreads(userId: number) {
    const [asSantaPick, asChildPick] = await Promise.all([
      this.pickRepo.findOne({ where: { pickerId: userId } }),
      this.pickRepo.findOne({ where: { receiverId: userId } }),
    ]);

    const childMessages = asSantaPick
      ? await this.mailRepo.find({
          where: { pickId: asSantaPick.id },
          order: { createdAt: 'ASC', id: 'ASC' },
        })
      : [];

    const santaMessages = asChildPick
      ? await this.mailRepo.find({
          where: { pickId: asChildPick.id },
          order: { createdAt: 'ASC', id: 'ASC' },
        })
      : [];

    return {
      hasChildThread: Boolean(asSantaPick),
      hasSantaThread: Boolean(asChildPick),
      childThread: childMessages.map((m) => ({
        id: m.id,
        senderLabel: m.senderRole === MailSenderRole.SANTA ? 'You' : 'Your Child',
        isMine: m.senderRole === MailSenderRole.SANTA,
        body: m.body,
        reaction: m.reaction,
        createdAt: m.createdAt.toISOString(),
      })),
      santaThread: santaMessages.map((m) => ({
        id: m.id,
        senderLabel:
          m.senderRole === MailSenderRole.CHILD ? 'You' : 'Your Secret Santa',
        isMine: m.senderRole === MailSenderRole.CHILD,
        body: m.body,
        reaction: m.reaction,
        createdAt: m.createdAt.toISOString(),
      })),
    };
  }

  async sendMessage(
    userId: number,
    thread: 'CHILD' | 'SANTA',
    body: string,
  ) {
    const pick =
      thread === 'CHILD'
        ? await this.pickRepo.findOne({ where: { pickerId: userId } })
        : await this.pickRepo.findOne({ where: { receiverId: userId } });

    if (!pick) {
      throw new NotFoundException('No active thread found');
    }

    const senderRole =
      thread === 'CHILD' ? MailSenderRole.SANTA : MailSenderRole.CHILD;

    const saved = await this.mailRepo.save(
      this.mailRepo.create({
        pickId: pick.id,
        senderRole,
        body: body.trim(),
      }),
    );
    this.notifications.notifyNewMail(pick, senderRole);

    return {
      id: saved.id,
      senderLabel: 'You',
      isMine: true,
      body: saved.body,
      reaction: saved.reaction,
      createdAt: saved.createdAt.toISOString(),
    };
  }

  async reactToMessage(userId: number, messageId: number, reaction: string) {
    const msg = await this.mailRepo.findOne({ where: { id: messageId } });
    if (!msg) {
      throw new NotFoundException('Message not found');
    }

    const pick = await this.pickRepo.findOne({ where: { id: msg.pickId } });
    if (!pick || (pick.pickerId !== userId && pick.receiverId !== userId)) {
      throw new ForbiddenException('Access denied');
    }

    msg.reaction = reaction;
    await this.mailRepo.save(msg);
    return { id: msg.id, reaction: msg.reaction };
  }
}
