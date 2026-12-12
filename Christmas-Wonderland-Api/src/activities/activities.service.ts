import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { Announcement } from '../entities/announcement.entity';
import { AuditLog } from '../entities/audit-log.entity';
import { MissionTemplate } from '../entities/mission-template.entity';
import { TriviaQuestion } from '../entities/trivia-question.entity';
import { AnnouncementDto, MissionDto, TriviaDto } from './activities.dto';

type Actor = { id: number; email: string | null };
export type ActivityKind = 'missions' | 'announcements' | 'trivia';

/**
 * Admin editing of the event's activities. Items are switched off rather than
 * deleted, so missions and trivia people already earned points for stay valid.
 */
@Injectable()
export class ActivitiesService {
  constructor(
    @InjectRepository(MissionTemplate) private readonly missions: Repository<MissionTemplate>,
    @InjectRepository(Announcement) private readonly announcements: Repository<Announcement>,
    @InjectRepository(TriviaQuestion) private readonly trivia: Repository<TriviaQuestion>,
    @InjectRepository(AuditLog) private readonly audit: Repository<AuditLog>,
  ) {}

  async all() {
    const [missions, announcements, trivia] = await Promise.all([
      this.missions.find({ order: { id: 'ASC' } }),
      this.announcements.find({ order: { sortOrder: 'ASC', id: 'ASC' } }),
      this.trivia.find({ order: { id: 'ASC' } }),
    ]);
    return {
      missions: missions.map((m) => ({
        id: m.id, title: m.title, description: m.description, category: m.category,
        pointsReward: m.pointsReward, isActive: m.isActive,
      })),
      announcements: announcements.map((a) => ({
        id: a.id, title: a.title, body: a.body, sortOrder: a.sortOrder, isActive: a.isActive,
      })),
      trivia: trivia.map((t) => ({
        id: t.id, questionText: t.questionText, options: t.optionsJson, correctOption: t.correctOption,
        pointsReward: t.pointsReward, isActive: t.isActive,
      })),
    };
  }

  private log(actor: Actor, action: string) {
    return this.audit.save(this.audit.create({ actorId: actor.id, actorEmail: actor.email ?? '', action }));
  }

  // ── Missions ──
  async saveMission(actor: Actor, dto: MissionDto, id?: number) {
    const row = id ? await this.missions.findOne({ where: { id } }) : this.missions.create();
    if (!row) throw new NotFoundException('Mission not found');
    Object.assign(row, {
      title: dto.title.trim(),
      description: dto.description.trim(),
      category: dto.category.trim(),
      pointsReward: dto.pointsReward,
      ...(dto.isActive !== undefined ? { isActive: dto.isActive } : {}),
    });
    const saved = await this.missions.save(row);
    await this.log(actor, `ACTIVITY_${id ? 'EDIT' : 'ADD'} mission id=${saved.id}`);
    return { id: saved.id };
  }

  // ── Announcements ──
  async saveAnnouncement(actor: Actor, dto: AnnouncementDto, id?: number) {
    const row = id ? await this.announcements.findOne({ where: { id } }) : this.announcements.create();
    if (!row) throw new NotFoundException('Announcement not found');
    Object.assign(row, {
      title: dto.title.trim(),
      body: dto.body.trim(),
      ...(dto.sortOrder !== undefined ? { sortOrder: dto.sortOrder } : {}),
      ...(dto.isActive !== undefined ? { isActive: dto.isActive } : {}),
    });
    const saved = await this.announcements.save(row);
    await this.log(actor, `ACTIVITY_${id ? 'EDIT' : 'ADD'} announcement id=${saved.id}`);
    return { id: saved.id };
  }

  // ── Trivia ──
  async saveTrivia(actor: Actor, dto: TriviaDto, id?: number) {
    const options = dto.options.map((o) => o.trim());
    const correct = dto.correctOption.trim();
    if (new Set(options.map((o) => o.toLowerCase())).size !== options.length) {
      throw new BadRequestException('Answer options must all be different');
    }
    if (!options.includes(correct)) {
      throw new BadRequestException('The correct answer must be one of the options');
    }
    const row = id ? await this.trivia.findOne({ where: { id } }) : this.trivia.create();
    if (!row) throw new NotFoundException('Trivia question not found');
    Object.assign(row, {
      questionText: dto.questionText.trim(),
      optionsJson: options,
      correctOption: correct,
      pointsReward: dto.pointsReward,
      ...(dto.isActive !== undefined ? { isActive: dto.isActive } : {}),
    });
    const saved = await this.trivia.save(row);
    await this.log(actor, `ACTIVITY_${id ? 'EDIT' : 'ADD'} trivia id=${saved.id}`);
    return { id: saved.id };
  }

  async setActive(actor: Actor, kind: ActivityKind, id: number, isActive: boolean) {
    const repo: Repository<{ id: number; isActive: boolean }> =
      kind === 'missions' ? this.missions : kind === 'announcements' ? this.announcements : this.trivia;
    const res = await repo.update({ id }, { isActive });
    if (!res.affected) throw new NotFoundException('Not found');
    await this.log(actor, `ACTIVITY_${isActive ? 'ON' : 'OFF'} ${kind} id=${id}`);
    return { id, isActive };
  }
}
