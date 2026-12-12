import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { DatabaseService } from '../database/database.service';
import { Announcement, AnnouncementDocument } from '../entities/announcement.entity';
import { AuditLog, AuditLogDocument } from '../entities/audit-log.entity';
import { MissionTemplate, MissionTemplateDocument } from '../entities/mission-template.entity';
import { TriviaQuestion, TriviaQuestionDocument } from '../entities/trivia-question.entity';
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
    private readonly db: DatabaseService,
    @InjectModel(MissionTemplate.name) private readonly missions: Model<MissionTemplateDocument>,
    @InjectModel(Announcement.name) private readonly announcements: Model<AnnouncementDocument>,
    @InjectModel(TriviaQuestion.name) private readonly trivia: Model<TriviaQuestionDocument>,
    @InjectModel(AuditLog.name) private readonly audit: Model<AuditLogDocument>,
  ) {}

  async all() {
    const [missions, announcements, trivia] = await Promise.all([
      this.missions.find().sort({ id: 1 }).lean().exec(),
      this.announcements.find().sort({ sortOrder: 1, id: 1 }).lean().exec(),
      this.trivia.find().sort({ id: 1 }).lean().exec(),
    ]);
    return {
      missions: missions.map((m) => ({
        id: m.id,
        title: m.title,
        description: m.description,
        category: m.category,
        pointsReward: m.pointsReward,
        isActive: m.isActive,
      })),
      announcements: announcements.map((a) => ({
        id: a.id,
        title: a.title,
        body: a.body,
        sortOrder: a.sortOrder,
        isActive: a.isActive,
      })),
      trivia: trivia.map((t) => ({
        id: t.id,
        questionText: t.questionText,
        options: t.optionsJson,
        correctOption: t.correctOption,
        pointsReward: t.pointsReward,
        isActive: t.isActive,
      })),
    };
  }

  private async log(actor: Actor, action: string) {
    const id = await this.db.nextId('audit_log');
    return this.audit.create({
      id,
      actorId: actor.id,
      actorEmail: actor.email ?? '',
      action,
    });
  }

  // ── Missions ──
  async saveMission(actor: Actor, dto: MissionDto, id?: number) {
    const payload = {
      title: dto.title.trim(),
      description: dto.description.trim(),
      category: dto.category.trim(),
      pointsReward: dto.pointsReward,
      ...(dto.isActive !== undefined ? { isActive: dto.isActive } : {}),
    };

    let savedId: number;
    if (id) {
      const updated = await this.missions
        .findOneAndUpdate({ id }, { $set: payload }, { new: true })
        .exec();
      if (!updated) throw new NotFoundException('Mission not found');
      savedId = updated.id;
    } else {
      const newId = await this.db.nextId('mission_templates');
      const created = await this.missions.create({ id: newId, ...payload });
      savedId = created.id;
    }
    await this.log(actor, `ACTIVITY_${id ? 'EDIT' : 'ADD'} mission id=${savedId}`);
    return { id: savedId };
  }

  // ── Announcements ──
  async saveAnnouncement(actor: Actor, dto: AnnouncementDto, id?: number) {
    const payload = {
      title: dto.title.trim(),
      body: dto.body.trim(),
      ...(dto.sortOrder !== undefined ? { sortOrder: dto.sortOrder } : {}),
      ...(dto.isActive !== undefined ? { isActive: dto.isActive } : {}),
    };

    let savedId: number;
    if (id) {
      const updated = await this.announcements
        .findOneAndUpdate({ id }, { $set: payload }, { new: true })
        .exec();
      if (!updated) throw new NotFoundException('Announcement not found');
      savedId = updated.id;
    } else {
      const newId = await this.db.nextId('announcements');
      const created = await this.announcements.create({ id: newId, ...payload });
      savedId = created.id;
    }
    await this.log(actor, `ACTIVITY_${id ? 'EDIT' : 'ADD'} announcement id=${savedId}`);
    return { id: savedId };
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

    const payload = {
      questionText: dto.questionText.trim(),
      optionsJson: options,
      correctOption: correct,
      pointsReward: dto.pointsReward,
      ...(dto.isActive !== undefined ? { isActive: dto.isActive } : {}),
    };

    let savedId: number;
    if (id) {
      const updated = await this.trivia
        .findOneAndUpdate({ id }, { $set: payload }, { new: true })
        .exec();
      if (!updated) throw new NotFoundException('Trivia question not found');
      savedId = updated.id;
    } else {
      const newId = await this.db.nextId('trivia_questions');
      const created = await this.trivia.create({ id: newId, ...payload });
      savedId = created.id;
    }
    await this.log(actor, `ACTIVITY_${id ? 'EDIT' : 'ADD'} trivia id=${savedId}`);
    return { id: savedId };
  }

  async setActive(actor: Actor, kind: ActivityKind, id: number, isActive: boolean) {
    const model: Model<any> =
      kind === 'missions'
        ? this.missions
        : kind === 'announcements'
          ? this.announcements
          : this.trivia;
    const res = await model.updateOne({ id }, { $set: { isActive } }).exec();
    if (!res.matchedCount) throw new NotFoundException('Not found');
    await this.log(actor, `ACTIVITY_${isActive ? 'ON' : 'OFF'} ${kind} id=${id}`);
    return { id, isActive };
  }
}
