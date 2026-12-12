import { Injectable } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { Badge, BadgeDocument } from '../entities/badge.entity';
import { PointsTransaction, PointsTransactionDocument } from '../entities/points-transaction.entity';

const BADGE_EMOJI = ['🌟', '🎄', '🦌', '🛷', '🎅', '👑', '❄️', '🔔'];

export interface BadgeView {
  id: number;
  name: string;
  description: string;
  pointsThreshold: number;
  emoji: string;
  unlocked: boolean;
}

export interface LeaderboardRow {
  id: number;
  name: string;
  category: string;
  points: number;
  rank: number;
}

@Injectable()
export class PointsService {
  constructor(
    @InjectModel(PointsTransaction.name)
    private readonly pointsModel: Model<PointsTransactionDocument>,
    @InjectModel(Badge.name)
    private readonly badgeModel: Model<BadgeDocument>,
  ) {}

  async totalFor(participantId: number): Promise<number> {
    const rows = await this.pointsModel
      .aggregate<{ total: number }>([
        { $match: { participantId } },
        { $group: { _id: null, total: { $sum: '$amount' } } },
      ])
      .exec();
    return Number(rows[0]?.total ?? 0);
  }

  /** Competition ranking: 1 + number of people with strictly more points. */
  async rankFor(points: number): Promise<number> {
    const rows = await this.pointsModel
      .aggregate<{ ahead: number }>([
        { $group: { _id: '$participantId', total: { $sum: '$amount' } } },
        { $match: { total: { $gt: points } } },
        { $count: 'ahead' },
      ])
      .exec();
    return Number(rows[0]?.ahead ?? 0) + 1;
  }

  async leaderboard(limit = 20): Promise<LeaderboardRow[]> {
    const rows = await this.pointsModel
      .aggregate<{ id: number; name: string; category: string; points: number }>([
        { $group: { _id: '$participantId', points: { $sum: '$amount' } } },
        {
          $lookup: {
            from: 'participants',
            localField: '_id',
            foreignField: 'id',
            as: 'p',
          },
        },
        { $unwind: '$p' },
        {
          $project: {
            _id: 0,
            id: '$p.id',
            name: '$p.name',
            category: '$p.category',
            points: 1,
          },
        },
        { $sort: { points: -1, name: 1 } },
        { $limit: limit },
      ])
      .exec();

    let rank = 0;
    let prevPoints: number | null = null;
    return rows.map((r, i) => {
      const points = Number(r.points);
      if (points !== prevPoints) rank = i + 1;
      prevPoints = points;
      return { id: Number(r.id), name: r.name, category: r.category, points, rank };
    });
  }

  async badgeProgress(points: number): Promise<{ badges: BadgeView[]; nextBadge: BadgeView | null }> {
    const badges = await this.badgeModel
      .find()
      .sort({ pointsThreshold: 1, id: 1 })
      .lean()
      .exec();
    const views = badges.map((b, i) => ({
      id: b.id,
      name: b.name,
      description: b.description,
      pointsThreshold: b.pointsThreshold,
      emoji: BADGE_EMOJI[i % BADGE_EMOJI.length],
      unlocked: points >= b.pointsThreshold,
    }));
    return { badges: views, nextBadge: views.find((b) => !b.unlocked) ?? null };
  }
}
