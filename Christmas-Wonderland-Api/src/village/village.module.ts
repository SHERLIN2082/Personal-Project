import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { Announcement } from '../entities/announcement.entity';
import { ElfTip } from '../entities/elf-tip.entity';
import { EventConfig } from '../entities/event-config.entity';
import { Participant } from '../entities/participant.entity';
import { Pick } from '../entities/pick.entity';
import { MailMessage } from '../entities/mail-message.entity';
import { Wishlist } from '../entities/wishlist.entity';
import { GamesModule } from '../games/games.module';
import { PointsModule } from '../points/points.module';
import { TasksModule } from '../tasks/tasks.module';
import { NotificationsModule } from '../notifications/notifications.module';
import { ProfileAnswer } from '../entities/profile-answer.entity';
import { ProfileQuestion } from '../entities/profile-question.entity';
import { VillageController } from './village.controller';
import { VillageService } from './village.service';

@Module({
  imports: [
    TypeOrmModule.forFeature([
      EventConfig,
      Announcement,
      ElfTip,
      Participant,
      Pick,
      MailMessage,
      Wishlist,
      ProfileQuestion,
      ProfileAnswer,
    ]),
    PointsModule,
    TasksModule,
    NotificationsModule,
    GamesModule,
  ],
  controllers: [VillageController],
  providers: [VillageService],
})
export class VillageModule {}
