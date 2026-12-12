import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { AuditLog, AuditLogSchema } from '../entities/audit-log.entity';
import { EventConfig, EventConfigSchema } from '../entities/event-config.entity';
import { MailMessage, MailMessageSchema } from '../entities/mail-message.entity';
import { Participant, ParticipantSchema } from '../entities/participant.entity';
import { Pick, PickSchema } from '../entities/pick.entity';
import { PointsTransaction, PointsTransactionSchema } from '../entities/points-transaction.entity';
import { Wishlist, WishlistSchema } from '../entities/wishlist.entity';
import { NotificationsModule } from '../notifications/notifications.module';
import { AdminController } from './admin.controller';
import { AdminService } from './admin.service';

@Module({
  imports: [
    MongooseModule.forFeature([
      { name: Participant.name, schema: ParticipantSchema },
      { name: Pick.name, schema: PickSchema },
      { name: AuditLog.name, schema: AuditLogSchema },
      { name: Wishlist.name, schema: WishlistSchema },
      { name: MailMessage.name, schema: MailMessageSchema },
      { name: PointsTransaction.name, schema: PointsTransactionSchema },
      { name: EventConfig.name, schema: EventConfigSchema },
    ]),
    NotificationsModule,
  ],
  controllers: [AdminController],
  providers: [AdminService],
})
export class AdminModule {}
