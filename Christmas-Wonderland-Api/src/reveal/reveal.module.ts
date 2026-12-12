import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { EventConfig, EventConfigSchema } from '../entities/event-config.entity';
import { Participant, ParticipantSchema } from '../entities/participant.entity';
import { Pick, PickSchema } from '../entities/pick.entity';
import { NotificationsModule } from '../notifications/notifications.module';
import { RevealController } from './reveal.controller';

@Module({
  imports: [
    MongooseModule.forFeature([
      { name: EventConfig.name, schema: EventConfigSchema },
      { name: Pick.name, schema: PickSchema },
      { name: Participant.name, schema: ParticipantSchema },
    ]),
    NotificationsModule,
  ],
  controllers: [RevealController],
})
export class RevealModule {}
