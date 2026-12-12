import * as crypto from 'crypto';
import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { DatabaseService } from '../database/database.service';
import { AuditLog, AuditLogDocument } from '../entities/audit-log.entity';
import { EventConfig, EventConfigDocument } from '../entities/event-config.entity';
import { MailMessage, MailMessageDocument } from '../entities/mail-message.entity';
import { Participant, ParticipantDocument } from '../entities/participant.entity';
import { Pick, PickDocument } from '../entities/pick.entity';
import { PointsTransaction, PointsTransactionDocument } from '../entities/points-transaction.entity';
import { Wishlist, WishlistDocument } from '../entities/wishlist.entity';

@Injectable()
export class AdminService {
  private readonly sharedPool: boolean;

  constructor(
    private readonly db: DatabaseService,
    private readonly configService: ConfigService,
    @InjectModel(Participant.name)
    private readonly participantModel: Model<ParticipantDocument>,
    @InjectModel(Pick.name)
    private readonly pickModel: Model<PickDocument>,
    @InjectModel(AuditLog.name)
    private readonly auditModel: Model<AuditLogDocument>,
    @InjectModel(Wishlist.name)
    private readonly wishlistModel: Model<WishlistDocument>,
    @InjectModel(MailMessage.name)
    private readonly mailModel: Model<MailMessageDocument>,
    @InjectModel(PointsTransaction.name)
    private readonly pointsModel: Model<PointsTransactionDocument>,
    @InjectModel(EventConfig.name)
    private readonly eventModel: Model<EventConfigDocument>,
  ) {
    this.sharedPool =
      this.configService.get<string>('SHARED_POOL', 'true').toLowerCase() !==
      'false';
  }

  async autoComplete(admin: Participant): Promise<{ assignedCount: number }> {
    return this.db.inTransaction(async (session) => {
      const participants = await this.participantModel
        .find()
        .sort({ id: 1 })
        .session(session ?? null)
        .lean()
        .exec();

      const existingPicks = await this.pickModel
        .find()
        .session(session ?? null)
        .lean()
        .exec();

      const pools: Participant[][] = this.sharedPool
        ? [participants]
        : Object.values(
            participants.reduce<Record<string, Participant[]>>((acc, p) => {
              (acc[p.category] ??= []).push(p);
              return acc;
            }, {}),
          );

      const pickedPickerIds = new Set(existingPicks.map((pk) => pk.pickerId));
      const pickedReceiverIds = new Set(
        existingPicks.map((pk) => pk.receiverId),
      );

      const toInsert: { pickerId: number; receiverId: number }[] = [];

      for (const pool of pools) {
        const unmatchedPickers = pool.filter((p) => !pickedPickerIds.has(p.id));
        const unmatchedReceivers = pool.filter(
          (p) => !pickedReceiverIds.has(p.id),
        );

        if (unmatchedPickers.length === 0) {
          continue;
        }

        if (
          unmatchedPickers.length === 1 &&
          unmatchedReceivers.length === 1 &&
          unmatchedPickers[0].id === unmatchedReceivers[0].id
        ) {
          throw new BadRequestException(
            'Cannot auto-complete: only one participant remains unmatched with themselves',
          );
        }

        // Cryptographically secure Fisher-Yates shuffle
        const shuffled = [...unmatchedReceivers];
        for (let i = shuffled.length - 1; i > 0; i--) {
          const j = crypto.randomInt(0, i + 1);
          [shuffled[i], shuffled[j]] = [shuffled[j], shuffled[i]];
        }

        // Fix any self-assignments by swapping with next element
        for (let i = 0; i < unmatchedPickers.length; i++) {
          if (unmatchedPickers[i].id === shuffled[i].id) {
            const swapIdx = (i + 1) % shuffled.length;
            [shuffled[i], shuffled[swapIdx]] = [shuffled[swapIdx], shuffled[i]];
          }
        }

        for (let i = 0; i < unmatchedPickers.length; i++) {
          toInsert.push({
            pickerId: unmatchedPickers[i].id,
            receiverId: shuffled[i].id,
          });
        }
      }

      if (toInsert.length > 0) {
        const startId = await this.db.nextIds('picks', toInsert.length, session);
        const docs = toInsert.map((p, idx) => ({
          id: startId + idx,
          pickerId: p.pickerId,
          receiverId: p.receiverId,
        }));
        await this.pickModel.insertMany(docs, { session });
      }

      const auditId = await this.db.nextId('audit_log', session);
      await this.auditModel.create(
        [
          {
            id: auditId,
            actorId: admin.id,
            actorEmail: admin.email ?? '',
            action: `AUTO_COMPLETE:${toInsert.length}`,
          },
        ],
        { session },
      );

      return { assignedCount: toInsert.length };
    }, 'draw');
  }

  async getMapping(admin: Participant) {
    return this.db.inTransaction(async (session) => {
      const auditId = await this.db.nextId('audit_log', session);
      await this.auditModel.create(
        [
          {
            id: auditId,
            actorId: admin.id,
            actorEmail: admin.email ?? '',
            action: 'VIEW_MAPPING',
          },
        ],
        { session },
      );

      const [picks, participants] = await Promise.all([
        this.pickModel.find().sort({ id: 1 }).session(session ?? null).lean().exec(),
        this.participantModel.find().session(session ?? null).lean().exec(),
      ]);

      const byId = new Map(participants.map((p) => [p.id, p]));

      return picks
        .map((pk) => {
          const picker = byId.get(pk.pickerId);
          const receiver = byId.get(pk.receiverId);
          if (!picker || !receiver) return null;
          return {
            pickerId: picker.id,
            pickerName: picker.name,
            pickerCategory: picker.category,
            receiverId: receiver.id,
            receiverName: receiver.name,
            receiverCategory: receiver.category,
            createdAt: pk.createdAt,
          };
        })
        .filter((row): row is NonNullable<typeof row> => row !== null);
    });
  }

  async getStats() {
    const [participantCount, pickedCount, wishlistCount, mailCount, pointsAgg, event] =
      await Promise.all([
        this.participantModel.countDocuments().exec(),
        this.pickModel.countDocuments().exec(),
        this.wishlistModel.countDocuments().exec(),
        this.mailModel.countDocuments().exec(),
        this.pointsModel
          .aggregate<{ total: number }>([
            { $group: { _id: null, total: { $sum: '$amount' } } },
          ])
          .exec(),
        this.eventModel.findOne().lean().exec(),
      ]);

    const totalPoints = pointsAgg[0]?.total ?? 0;

    return {
      participantCount,
      pickedCount,
      unpickedCount: Math.max(0, participantCount - pickedCount),
      percentage: participantCount > 0 ? Math.round((pickedCount / participantCount) * 100) : 0,
      wishlistCount,
      mailCount,
      totalPoints,
      isRevealed: Boolean(event && (event.isRevealed || new Date() >= event.revealAt)),
      revealAt: event?.revealAt ? new Date(event.revealAt).toISOString() : null,
    };
  }

  /** Manually open/close the Grand Reveal (it still opens on its own at revealAt). */
  async setRevealed(admin: Participant, isRevealed: boolean) {
    return this.db.inTransaction(async (session) => {
      const event = await this.eventModel
        .findOneAndUpdate(
          {},
          { $set: { isRevealed } },
          { new: true, session },
        )
        .lean()
        .exec();
      if (!event) throw new NotFoundException('Event is not configured yet');

      const auditId = await this.db.nextId('audit_log', session);
      await this.auditModel.create(
        [
          {
            id: auditId,
            actorId: admin.id,
            actorEmail: admin.email ?? '',
            action: isRevealed ? 'REVEAL_OPENED' : 'REVEAL_CLOSED',
          },
        ],
        { session },
      );

      return {
        isRevealed: isRevealed || new Date() >= new Date(event.revealAt),
      };
    });
  }

  async listParticipants() {
    const rows = await this.participantModel
      .find({}, { id: 1, name: 1, category: 1, email: 1 })
      .sort({ name: 1 })
      .lean()
      .exec();
    return rows.map((p) => ({
      id: p.id,
      name: p.name,
      category: p.category,
      hasEmail: Boolean(p.email),
    }));
  }
}
