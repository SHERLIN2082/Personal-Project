import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { AuditLog, AuditLogSchema } from '../entities/audit-log.entity';
import { EventConfig, EventConfigSchema } from '../entities/event-config.entity';
import { Participant, ParticipantSchema } from '../entities/participant.entity';
import { Pick, PickSchema } from '../entities/pick.entity';
import { EmailService } from './email.service';
import { NotificationsService } from './notifications.service';

@Module({
  imports: [
    MongooseModule.forFeature([
      { name: Participant.name, schema: ParticipantSchema },
      { name: Pick.name, schema: PickSchema },
      { name: AuditLog.name, schema: AuditLogSchema },
      { name: EventConfig.name, schema: EventConfigSchema },
    ]),
  ],
  providers: [EmailService, NotificationsService],
  exports: [EmailService, NotificationsService],
})
export class NotificationsModule {}
