import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { EventConfig, EventConfigSchema } from '../entities/event-config.entity';
import { MissionTemplate, MissionTemplateSchema } from '../entities/mission-template.entity';
import { ParticipantMission, ParticipantMissionSchema } from '../entities/participant-mission.entity';
import { PointsTransaction, PointsTransactionSchema } from '../entities/points-transaction.entity';
import { MissionsController } from './missions.controller';

@Module({
  imports: [
    MongooseModule.forFeature([
      { name: MissionTemplate.name, schema: MissionTemplateSchema },
      { name: ParticipantMission.name, schema: ParticipantMissionSchema },
      { name: PointsTransaction.name, schema: PointsTransactionSchema },
      { name: EventConfig.name, schema: EventConfigSchema },
    ]),
  ],
  controllers: [MissionsController],
})
export class MissionsModule {}
