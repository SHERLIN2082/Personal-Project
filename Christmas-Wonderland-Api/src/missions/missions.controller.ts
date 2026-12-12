import {
  Controller,
  Get,
  NotFoundException,
  Param,
  ParseIntPipe,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { localDate } from '../common/event-date';
import { DatabaseService } from '../database/database.service';
import { EventConfig, EventConfigDocument } from '../entities/event-config.entity';
import { MissionTemplate, MissionTemplateDocument } from '../entities/mission-template.entity';
import { Participant } from '../entities/participant.entity';
import {
  MissionStatus,
  ParticipantMission,
  ParticipantMissionDocument,
} from '../entities/participant-mission.entity';
import { PointsTransaction, PointsTransactionDocument } from '../entities/points-transaction.entity';

@Controller('missions')
@UseGuards(JwtAuthGuard)
export class MissionsController {
  constructor(
    private readonly db: DatabaseService,
    @InjectModel(MissionTemplate.name)
    private readonly templateModel: Model<MissionTemplateDocument>,
    @InjectModel(ParticipantMission.name)
    private readonly pmModel: Model<ParticipantMissionDocument>,
    @InjectModel(EventConfig.name)
    private readonly eventModel: Model<EventConfigDocument>,
    @InjectModel(PointsTransaction.name)
    private readonly pointsModel: Model<PointsTransactionDocument>,
  ) {}

  @Get('today')
  async getToday(@Req() req: { user: Participant }) {
    const event = await this.eventModel.findOne().lean().exec();
    const today = localDate(new Date(), event?.timezone ?? 'UTC').iso;
    let myMissions: ParticipantMission[] = await this.pmModel
      .find({ participantId: req.user.id })
      .sort({ id: -1 })
      .lean<ParticipantMission[]>()
      .exec();

    const hasToday = myMissions.some((m) => m.assignedDate === today);
    if (!hasToday) {
      const usedIds = new Set(myMissions.map((m) => m.templateId));
      const all = await this.templateModel
        .find({ isActive: true })
        .sort({ id: 1 })
        .lean()
        .exec();
      const next = all.find((t) => !usedIds.has(t.id));
      if (next) {
        try {
          const id = await this.db.nextId('participant_missions');
          const created = await this.pmModel.create({
            id,
            participantId: req.user.id,
            templateId: next.id,
            status: MissionStatus.ASSIGNED,
            assignedDate: today,
          });
          myMissions = [created.toObject() as ParticipantMission, ...myMissions];
        } catch {
          // A parallel request assigned it first (unique participant+template).
          myMissions = await this.pmModel
            .find({ participantId: req.user.id })
            .sort({ id: -1 })
            .lean<ParticipantMission[]>()
            .exec();
        }
      }
    }

    const templates = await this.templateModel.find().lean().exec();
    const tMap = new Map(templates.map((t) => [t.id, t]));

    return myMissions.map((m) => {
      const tpl = tMap.get(m.templateId);
      return {
        id: m.id,
        assignedDate: m.assignedDate,
        isToday: m.assignedDate === today,
        status: m.status,
        title: tpl?.title ?? '',
        category: tpl?.category ?? '',
        description: tpl?.description ?? '',
        pointsReward: tpl?.pointsReward ?? 0,
      };
    });
  }

  @Post(':id/complete')
  async complete(
    @Req() req: { user: Participant },
    @Param('id', ParseIntPipe) id: number,
  ) {
    return this.db.inTransaction(async (session) => {
      const pm = await this.pmModel
        .findOne({ id, participantId: req.user.id })
        .session(session ?? null)
        .exec();
      if (!pm) throw new NotFoundException('Mission not found');
      if (pm.status === MissionStatus.REWARDED) {
        return { status: pm.status, pointsAwarded: 0 };
      }

      const tpl = await this.templateModel
        .findOne({ id: pm.templateId })
        .session(session ?? null)
        .lean()
        .exec();
      pm.status = MissionStatus.REWARDED;
      await pm.save({ session });

      const pts = tpl?.pointsReward ?? 20;
      const ptId = await this.db.nextId('points_transactions', session);
      await this.pointsModel.create(
        [
          {
            id: ptId,
            participantId: req.user.id,
            amount: pts,
            reason: `MISSION_${pm.templateId}`,
          },
        ],
        { session },
      );
      return { status: pm.status, pointsAwarded: pts };
    }, `participant:${req.user.id}`);
  }
}
