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
import { InjectRepository } from '@nestjs/typeorm';
import { DataSource, Repository } from 'typeorm';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { localDate, lockParticipant } from '../common/event-date';
import { EventConfig } from '../entities/event-config.entity';
import { MissionTemplate } from '../entities/mission-template.entity';
import { Participant } from '../entities/participant.entity';
import {
  MissionStatus,
  ParticipantMission,
} from '../entities/participant-mission.entity';
import { PointsTransaction } from '../entities/points-transaction.entity';

@Controller('missions')
@UseGuards(JwtAuthGuard)
export class MissionsController {
  constructor(
    private readonly dataSource: DataSource,
    @InjectRepository(MissionTemplate)
    private readonly templateRepo: Repository<MissionTemplate>,
    @InjectRepository(ParticipantMission)
    private readonly pmRepo: Repository<ParticipantMission>,
    @InjectRepository(EventConfig)
    private readonly eventRepo: Repository<EventConfig>,
  ) {}

  @Get('today')
  async getToday(@Req() req: { user: Participant }) {
    const event = await this.eventRepo.findOne({ where: {} });
    const today = localDate(new Date(), event?.timezone ?? 'UTC').iso;
    let myMissions = await this.pmRepo.find({
      where: { participantId: req.user.id },
      order: { id: 'DESC' },
    });

    const hasToday = myMissions.some((m) => m.assignedDate === today);
    if (!hasToday) {
      const usedIds = new Set(myMissions.map((m) => m.templateId));
      const all = await this.templateRepo.find({ where: { isActive: true }, order: { id: 'ASC' } });
      const next = all.find((t) => !usedIds.has(t.id));
      if (next) {
        try {
          const created = await this.pmRepo.save(
            this.pmRepo.create({
              participantId: req.user.id,
              templateId: next.id,
              status: MissionStatus.ASSIGNED,
              assignedDate: today,
            }),
          );
          myMissions = [created, ...myMissions];
        } catch {
          // A parallel request assigned it first (unique participant+template).
          myMissions = await this.pmRepo.find({
            where: { participantId: req.user.id },
            order: { id: 'DESC' },
          });
        }
      }
    }

    const templates = await this.templateRepo.find();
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
    return this.dataSource.transaction(async (manager) => {
      await lockParticipant(manager, req.user.id);
      const pm = await manager.findOne(ParticipantMission, {
        where: { id, participantId: req.user.id },
      });
      if (!pm) throw new NotFoundException('Mission not found');
      if (pm.status === MissionStatus.REWARDED) {
        return { status: pm.status, pointsAwarded: 0 };
      }

      const tpl = await manager.findOne(MissionTemplate, { where: { id: pm.templateId } });
      pm.status = MissionStatus.REWARDED;
      await manager.save(ParticipantMission, pm);

      const pts = tpl?.pointsReward ?? 20;
      await manager.save(
        PointsTransaction,
        manager.create(PointsTransaction, {
          participantId: req.user.id,
          amount: pts,
          reason: `MISSION_${pm.templateId}`,
        }),
      );
      return { status: pm.status, pointsAwarded: pts };
    });
  }
}
