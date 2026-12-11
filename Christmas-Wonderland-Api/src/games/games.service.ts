import * as crypto from 'crypto';
import { BadRequestException, Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { DataSource, Like, Repository } from 'typeorm';
import { localDate, lockParticipant, LocalDate } from '../common/event-date';
import { EventConfig } from '../entities/event-config.entity';
import { PointsTransaction } from '../entities/points-transaction.entity';
import { TriviaQuestion } from '../entities/trivia-question.entity';

export const ADVENT_DAYS = 24;

export type AdventDoorState = 'opened' | 'today' | 'missed' | 'locked';

const ADVENT_MESSAGES = [
  'A gingerbread bonus!',
  'The elves slipped you a treat!',
  'Rudolph says hi!',
  'Fresh from the cocoa stand!',
  'A snowflake of good luck!',
  'Santa saw that!',
];

export function adventReason(year: number, day: number): string {
  return `ADVENT_${year}_${day}`;
}

/** Door states for a December advent calendar, given "today" in event time. */
export function adventDoors(
  today: LocalDate,
  opened: Map<number, number>,
): { day: number; state: AdventDoorState; points: number | null }[] {
  const inDecember = today.month === 12;
  return Array.from({ length: ADVENT_DAYS }, (_, i) => {
    const day = i + 1;
    let state: AdventDoorState;
    if (opened.has(day)) state = 'opened';
    else if (!inDecember) state = today.month < 12 && today.month > 1 ? 'locked' : 'missed';
    else if (day === today.day) state = 'today';
    else if (day < today.day) state = 'missed';
    else state = 'locked';
    return { day, state, points: opened.get(day) ?? null };
  });
}

@Injectable()
export class GamesService {
  constructor(
    private readonly dataSource: DataSource,
    @InjectRepository(TriviaQuestion)
    private readonly triviaRepo: Repository<TriviaQuestion>,
    @InjectRepository(PointsTransaction)
    private readonly pointsRepo: Repository<PointsTransaction>,
    @InjectRepository(EventConfig)
    private readonly eventRepo: Repository<EventConfig>,
  ) {}

  private async today(): Promise<LocalDate> {
    const event = await this.eventRepo.findOne({ where: {} });
    return localDate(new Date(), event?.timezone ?? 'UTC');
  }

  // ── Trivia ──────────────────────────────────────────────────────────
  async getTrivia(userId: number) {
    const [questions, answered] = await Promise.all([
      this.triviaRepo.find({ where: { isActive: true }, order: { id: 'ASC' } }),
      this.pointsRepo.find({ where: { participantId: userId, reason: Like('TRIVIA_%') } }),
    ]);
    const answeredReasons = new Set(answered.map((a) => a.reason));
    return questions.map((q) => ({
      id: q.id,
      questionText: q.questionText,
      options: q.optionsJson,
      pointsReward: q.pointsReward,
      alreadyAnswered: answeredReasons.has(`TRIVIA_${q.id}`),
    }));
  }

  /**
   * One attempt per question: a wrong answer is recorded as a 0-point
   * transaction so it can't be retried.
   */
  async answerTrivia(userId: number, questionId: number, selectedOption: string) {
    return this.dataSource.transaction(async (manager) => {
      await lockParticipant(manager, userId);
      const q = await manager.findOne(TriviaQuestion, { where: { id: questionId, isActive: true } });
      if (!q) throw new BadRequestException('Question not found');

      const reason = `TRIVIA_${q.id}`;
      const existing = await manager.findOne(PointsTransaction, {
        where: { participantId: userId, reason },
      });
      if (existing) throw new BadRequestException('You already answered this question');

      const correct = q.correctOption === selectedOption;
      const pointsAwarded = correct ? q.pointsReward : 0;
      await manager.save(
        PointsTransaction,
        manager.create(PointsTransaction, { participantId: userId, amount: pointsAwarded, reason }),
      );
      return { correct, pointsAwarded, correctOption: q.correctOption };
    });
  }

  async triviaRemaining(userId: number): Promise<number> {
    const list = await this.getTrivia(userId);
    return list.filter((q) => !q.alreadyAnswered).length;
  }

  // ── Advent calendar ─────────────────────────────────────────────────
  private async openedDoors(userId: number, year: number): Promise<Map<number, number>> {
    const rows = await this.pointsRepo.find({
      where: { participantId: userId, reason: Like(`ADVENT_${year}_%`) },
    });
    return new Map(
      rows.map((r) => [Number(r.reason.split('_')[2]), r.amount] as [number, number]),
    );
  }

  async getAdvent(userId: number) {
    const today = await this.today();
    // Before December, show this year's calendar; in January, last year's.
    const year = today.month === 1 ? today.year - 1 : today.year;
    const opened = await this.openedDoors(userId, year);
    const days = adventDoors(today, opened);
    const isActive = today.month === 12 && today.day <= ADVENT_DAYS;
    return {
      year,
      today: today.iso,
      isActive,
      openedToday: isActive && opened.has(today.day),
      totalPoints: [...opened.values()].reduce((a, b) => a + b, 0),
      days,
    };
  }

  async openAdvent(userId: number) {
    const today = await this.today();
    if (today.month !== 12 || today.day > ADVENT_DAYS) {
      throw new BadRequestException('The Advent Calendar only opens from 1 to 24 December');
    }
    const reason = adventReason(today.year, today.day);
    return this.dataSource.transaction(async (manager) => {
      await lockParticipant(manager, userId);
      const existing = await manager.findOne(PointsTransaction, {
        where: { participantId: userId, reason },
      });
      if (existing) throw new BadRequestException('You already opened today\'s door');

      // 5–25 points in steps of 5, with Christmas Eve as a guaranteed jackpot.
      const pointsAwarded = today.day === ADVENT_DAYS ? 50 : crypto.randomInt(1, 6) * 5;
      await manager.save(
        PointsTransaction,
        manager.create(PointsTransaction, { participantId: userId, amount: pointsAwarded, reason }),
      );
      return {
        day: today.day,
        pointsAwarded,
        message: ADVENT_MESSAGES[today.day % ADVENT_MESSAGES.length],
      };
    });
  }

  async adventOpenedToday(userId: number): Promise<boolean | null> {
    const today = await this.today();
    if (today.month !== 12 || today.day > ADVENT_DAYS) return null;
    const existing = await this.pointsRepo.findOne({
      where: { participantId: userId, reason: adventReason(today.year, today.day) },
    });
    return Boolean(existing);
  }
}
