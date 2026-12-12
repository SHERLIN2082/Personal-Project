import * as crypto from 'crypto';
import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { DataSource } from 'typeorm';
import { AuditLog } from '../entities/audit-log.entity';
import { EventConfig } from '../entities/event-config.entity';
import { MailMessage } from '../entities/mail-message.entity';
import { PointsTransaction } from '../entities/points-transaction.entity';
import { Wishlist } from '../entities/wishlist.entity';
import { Participant } from '../entities/participant.entity';
import { Pick } from '../entities/pick.entity';

@Injectable()
export class AdminService {
  private readonly sharedPool: boolean;

  constructor(
    private readonly dataSource: DataSource,
    private readonly configService: ConfigService,
  ) {
    this.sharedPool =
      this.configService.get<string>('SHARED_POOL', 'true').toLowerCase() !==
      'false';
  }

  async autoComplete(admin: Participant): Promise<{ assignedCount: number }> {
    return this.dataSource.transaction(async (manager) => {
      const participants = await manager
        .createQueryBuilder(Participant, 'p')
        .setLock('pessimistic_write')
        .orderBy('p.id', 'ASC')
        .getMany();

      const existingPicks = await manager
        .createQueryBuilder(Pick, 'pk')
        .setLock('pessimistic_write')
        .getMany();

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

      const newPicks: Pick[] = [];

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
          newPicks.push(
            manager.create(Pick, {
              pickerId: unmatchedPickers[i].id,
              receiverId: shuffled[i].id,
            }),
          );
        }
      }

      if (newPicks.length > 0) {
        await manager.save(Pick, newPicks);
      }

      await manager.save(
        AuditLog,
        manager.create(AuditLog, {
          actorId: admin.id,
          actorEmail: admin.email ?? '',
          action: `AUTO_COMPLETE:${newPicks.length}`,
        }),
      );

      return { assignedCount: newPicks.length };
    });
  }

  async getMapping(admin: Participant) {
    return this.dataSource.transaction(async (manager) => {
      await manager.save(
        AuditLog,
        manager.create(AuditLog, {
          actorId: admin.id,
          actorEmail: admin.email ?? '',
          action: 'VIEW_MAPPING',
        }),
      );

      const picks = await manager.find(Pick, {
        relations: ['picker', 'receiver'],
        order: { id: 'ASC' },
      });

      return picks.map((pk) => ({
        pickerId: pk.picker.id,
        pickerName: pk.picker.name,
        pickerCategory: pk.picker.category,
        receiverId: pk.receiver.id,
        receiverName: pk.receiver.name,
        receiverCategory: pk.receiver.category,
        createdAt: pk.createdAt,
      }));
    });
  }

  async getStats() {
    const m = this.dataSource.manager;
    const [participantCount, pickedCount, wishlistCount, mailCount, pointsRow, event] =
      await Promise.all([
        m.count(Participant),
        m.count(Pick),
        m.count(Wishlist),
        m.count(MailMessage),
        m
          .createQueryBuilder(PointsTransaction, 'pt')
          .select('COALESCE(SUM(pt.amount), 0)', 'total')
          .getRawOne<{ total: string }>(),
        m.findOne(EventConfig, { where: {} }),
      ]);

    return {
      participantCount,
      pickedCount,
      unpickedCount: Math.max(0, participantCount - pickedCount),
      percentage: participantCount > 0 ? Math.round((pickedCount / participantCount) * 100) : 0,
      wishlistCount,
      mailCount,
      totalPoints: Number(pointsRow?.total ?? 0),
      isRevealed: Boolean(event && (event.isRevealed || new Date() >= event.revealAt)),
      revealAt: event?.revealAt.toISOString() ?? null,
    };
  }

  /** Manually open/close the Grand Reveal (it still opens on its own at revealAt). */
  async setRevealed(admin: Participant, isRevealed: boolean) {
    return this.dataSource.transaction(async (manager) => {
      const event = await manager.findOne(EventConfig, { where: {} });
      if (!event) throw new NotFoundException('Event is not configured yet');
      event.isRevealed = isRevealed;
      await manager.save(EventConfig, event);
      await manager.save(
        AuditLog,
        manager.create(AuditLog, {
          actorId: admin.id,
          actorEmail: admin.email ?? '',
          action: isRevealed ? 'REVEAL_OPENED' : 'REVEAL_CLOSED',
        }),
      );
      return {
        isRevealed: isRevealed || new Date() >= event.revealAt,
      };
    });
  }

  async listParticipants() {
    const rows = await this.dataSource.manager.find(Participant, {
      select: ['id', 'name', 'category', 'email'],
      order: { name: 'ASC' },
    });
    return rows.map((p) => ({ id: p.id, name: p.name, category: p.category, hasEmail: Boolean(p.email) }));
  }
}
