import { ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { DatabaseService } from '../database/database.service';
import { MailMessage, MailMessageDocument, MailSenderRole } from '../entities/mail-message.entity';
import { Pick, PickDocument } from '../entities/pick.entity';
import { NotificationsService } from '../notifications/notifications.service';

@Injectable()
export class MailService {
  constructor(
    private readonly db: DatabaseService,
    @InjectModel(MailMessage.name)
    private readonly mailModel: Model<MailMessageDocument>,
    @InjectModel(Pick.name)
    private readonly pickModel: Model<PickDocument>,
    private readonly notifications: NotificationsService,
  ) {}

  async getThreads(userId: number) {
    const [asSantaPick, asChildPick] = await Promise.all([
      this.pickModel.findOne({ pickerId: userId }).lean().exec(),
      this.pickModel.findOne({ receiverId: userId }).lean().exec(),
    ]);

    const childMessages = asSantaPick
      ? await this.mailModel
          .find({ pickId: asSantaPick.id })
          .sort({ createdAt: 1, id: 1 })
          .lean()
          .exec()
      : [];

    const santaMessages = asChildPick
      ? await this.mailModel
          .find({ pickId: asChildPick.id })
          .sort({ createdAt: 1, id: 1 })
          .lean()
          .exec()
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
        createdAt: new Date(m.createdAt).toISOString(),
      })),
      santaThread: santaMessages.map((m) => ({
        id: m.id,
        senderLabel:
          m.senderRole === MailSenderRole.CHILD ? 'You' : 'Your Secret Santa',
        isMine: m.senderRole === MailSenderRole.CHILD,
        body: m.body,
        reaction: m.reaction,
        createdAt: new Date(m.createdAt).toISOString(),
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
        ? await this.pickModel.findOne({ pickerId: userId }).lean().exec()
        : await this.pickModel.findOne({ receiverId: userId }).lean().exec();

    if (!pick) {
      throw new NotFoundException('No active thread found');
    }

    const senderRole =
      thread === 'CHILD' ? MailSenderRole.SANTA : MailSenderRole.CHILD;

    const id = await this.db.nextId('mail_messages');
    const saved = await this.mailModel.create({
      id,
      pickId: pick.id,
      senderRole,
      body: body.trim(),
    });
    this.notifications.notifyNewMail(pick, senderRole);

    return {
      id: saved.id,
      senderLabel: 'You',
      isMine: true,
      body: saved.body,
      reaction: saved.reaction,
      createdAt: new Date(saved.createdAt).toISOString(),
    };
  }

  async reactToMessage(userId: number, messageId: number, reaction: string) {
    const msg = await this.mailModel.findOne({ id: messageId }).exec();
    if (!msg) {
      throw new NotFoundException('Message not found');
    }

    const pick = await this.pickModel.findOne({ id: msg.pickId }).lean().exec();
    if (!pick || (pick.pickerId !== userId && pick.receiverId !== userId)) {
      throw new ForbiddenException('Access denied');
    }

    msg.reaction = reaction;
    await msg.save();
    return { id: msg.id, reaction: msg.reaction };
  }
}
