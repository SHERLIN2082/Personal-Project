import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { MailMessage } from '../entities/mail-message.entity';
import { Pick } from '../entities/pick.entity';
import { NotificationsModule } from '../notifications/notifications.module';
import { MailController } from './mail.controller';
import { MailService } from './mail.service';

@Module({
  imports: [TypeOrmModule.forFeature([MailMessage, Pick]), NotificationsModule],
  controllers: [MailController],
  providers: [MailService],
})
export class MailModule {}
