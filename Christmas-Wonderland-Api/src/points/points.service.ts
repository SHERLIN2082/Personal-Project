import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { Badge } from '../entities/badge.entity';
import { Participant } from '../entities/participant.entity';
import { PointsTransaction } from '../entities/points-transaction.entity';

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
    @InjectRepository(PointsTransaction)
    private readonly pointsRepo: Repository<PointsTransaction>,
    @InjectRepository(Badge)
    private readonly badgeRepo: Repository<Badge>,
  ) {}

  async totalFor(participantId: number): Promise<number> {
    const row = await this.pointsRepo
      .createQueryBuilder('pt')
      .select('COALESCE(SUM(pt.amount), 0)', 'total')
      .where('pt.participant_id = :id', { id: participantId })
      .getRawOne<{ total: string }>();
    return Number(row?.total ?? 0);
  }

  /** Competition ranking: 1 + number of people with strictly more points. */
  async rankFor(points: number): Promise<number> {
    const row = await this.pointsRepo.manager
      .createQueryBuilder()
      .select('COUNT(*)', 'ahead')
      .from(
        (qb) =>
          qb
            .select('pt.participant_id', 'pid')
            .addSelect('SUM(pt.amount)', 'total')
            .from(PointsTransaction, 'pt')
            .groupBy('pt.participant_id'),
        'totals',
      )
      .where('totals.total > :points', { points })
      .getRawOne<{ ahead: string }>();
    return Number(row?.ahead ?? 0) + 1;
  }

  async leaderboard(limit = 20): Promise<LeaderboardRow[]> {
    const rows = await this.pointsRepo
      .createQueryBuilder('pt')
      .innerJoin(Participant, 'p', 'p.id = pt.participant_id')
      .select('p.id', 'id')
      .addSelect('p.name', 'name')
      .addSelect('p.category', 'category')
      .addSelect('COALESCE(SUM(pt.amount), 0)', 'points')
      .groupBy('p.id')
      .addGroupBy('p.name')
      .addGroupBy('p.category')
      .orderBy('points', 'DESC')
      .addOrderBy('p.name', 'ASC')
      .limit(limit)
      .getRawMany<{ id: string; name: string; category: string; points: string }>();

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
    const badges = await this.badgeRepo.find({ order: { pointsThreshold: 'ASC', id: 'ASC' } });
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
