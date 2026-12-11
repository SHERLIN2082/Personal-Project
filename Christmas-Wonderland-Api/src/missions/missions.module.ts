import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { EventConfig } from '../entities/event-config.entity';
import { MissionTemplate } from '../entities/mission-template.entity';
import { ParticipantMission } from '../entities/participant-mission.entity';
import { PointsTransaction } from '../entities/points-transaction.entity';
import { MissionsController } from './missions.controller';

@Module({
  imports: [
    TypeOrmModule.forFeature([
      MissionTemplate,
      ParticipantMission,
      PointsTransaction,
      EventConfig,
    ]),
  ],
  controllers: [MissionsController],
})
export class MissionsModule {}
