import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { MailMessage, MailMessageSchema } from '../entities/mail-message.entity';
import { Pick, PickSchema } from '../entities/pick.entity';
import { NotificationsModule } from '../notifications/notifications.module';
import { MailController } from './mail.controller';
import { MailService } from './mail.service';

@Module({
  imports: [
    MongooseModule.forFeature([
      { name: MailMessage.name, schema: MailMessageSchema },
      { name: Pick.name, schema: PickSchema },
    ]),
    NotificationsModule,
  ],
  controllers: [MailController],
  providers: [MailService],
})
export class MailModule {}
