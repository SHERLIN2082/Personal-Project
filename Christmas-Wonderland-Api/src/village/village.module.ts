import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { Announcement, AnnouncementSchema } from '../entities/announcement.entity';
import { ElfTip, ElfTipSchema } from '../entities/elf-tip.entity';
import { EventConfig, EventConfigSchema } from '../entities/event-config.entity';
import { MailMessage, MailMessageSchema } from '../entities/mail-message.entity';
import { Participant, ParticipantSchema } from '../entities/participant.entity';
import { Pick, PickSchema } from '../entities/pick.entity';
import { ProfileAnswer, ProfileAnswerSchema } from '../entities/profile-answer.entity';
import { ProfileQuestion, ProfileQuestionSchema } from '../entities/profile-question.entity';
import { Wishlist, WishlistSchema } from '../entities/wishlist.entity';
import { GamesModule } from '../games/games.module';
import { NotificationsModule } from '../notifications/notifications.module';
import { PointsModule } from '../points/points.module';
import { TasksModule } from '../tasks/tasks.module';
import { VillageController } from './village.controller';
import { VillageService } from './village.service';

@Module({
  imports: [
    MongooseModule.forFeature([
      { name: EventConfig.name, schema: EventConfigSchema },
      { name: Announcement.name, schema: AnnouncementSchema },
      { name: ElfTip.name, schema: ElfTipSchema },
      { name: Participant.name, schema: ParticipantSchema },
      { name: Pick.name, schema: PickSchema },
      { name: MailMessage.name, schema: MailMessageSchema },
      { name: Wishlist.name, schema: WishlistSchema },
      { name: ProfileQuestion.name, schema: ProfileQuestionSchema },
      { name: ProfileAnswer.name, schema: ProfileAnswerSchema },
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
