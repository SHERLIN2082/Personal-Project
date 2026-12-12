import { Module } from '@nestjs/common';
import { dbSsl } from './common/db-ssl';
import { ConfigModule, ConfigService } from '@nestjs/config';
import { APP_GUARD } from '@nestjs/core';
import { ThrottlerGuard, ThrottlerModule } from '@nestjs/throttler';
import { TypeOrmModule } from '@nestjs/typeorm';
import { AdminModule } from './admin/admin.module';
import { AuthModule } from './auth/auth.module';
import { Announcement } from './entities/announcement.entity';
import { AdminTask } from './entities/admin-task.entity';
import { AuditLog } from './entities/audit-log.entity';
import { Badge } from './entities/badge.entity';
import { ElfTip } from './entities/elf-tip.entity';
import { EventConfig } from './entities/event-config.entity';
import { GiftTracker } from './entities/gift-tracker.entity';
import { GuessAttempt } from './entities/guess-attempt.entity';
import { MailMessage } from './entities/mail-message.entity';
import { MissionTemplate } from './entities/mission-template.entity';
import { Participant } from './entities/participant.entity';
import { ParticipantMission } from './entities/participant-mission.entity';
import { Pick } from './entities/pick.entity';
import { PointsTransaction } from './entities/points-transaction.entity';
import { ProfileAnswer } from './entities/profile-answer.entity';
import { ProfileQuestion } from './entities/profile-question.entity';
import { TriviaQuestion } from './entities/trivia-question.entity';
import { TaskAssignment } from './entities/task-assignment.entity';
import { Wishlist } from './entities/wishlist.entity';
import { TasksModule } from './tasks/tasks.module';
import { ActivitiesModule } from './activities/activities.module';
import { GamesModule } from './games/games.module';
import { GiftTrackerModule } from './gift-tracker/gift-tracker.module';
import { GuessModule } from './guess/guess.module';
import { HallOfFameModule } from './hall-of-fame/hall-of-fame.module';
import { MailModule } from './mail/mail.module';
import { MissionsModule } from './missions/missions.module';
import { OnboardingModule } from './onboarding/onboarding.module';
import { PicksModule } from './picks/picks.module';
import { PointsModule } from './points/points.module';
import { RevealModule } from './reveal/reveal.module';
import { VillageModule } from './village/village.module';
import { WishlistModule } from './wishlist/wishlist.module';

@Module({
  imports: [
    ConfigModule.forRoot({ isGlobal: true }),
    ThrottlerModule.forRoot([
      {
        ttl: 60000,
        limit: 60,
      },
    ]),
    TypeOrmModule.forRootAsync({
      imports: [ConfigModule],
      inject: [ConfigService],
      useFactory: (config: ConfigService) => ({
        type: 'mysql',
        url: config.getOrThrow<string>('DATABASE_URL'),
        entities: [
          Participant,
          Pick,
          AuditLog,
          EventConfig,
          Announcement,
          ProfileQuestion,
          ProfileAnswer,
          Wishlist,
          MailMessage,
          PointsTransaction,
          ElfTip,
          MissionTemplate,
          ParticipantMission,
          GuessAttempt,
          Badge,
          TriviaQuestion,
          GiftTracker,
          AdminTask,
          TaskAssignment,
        ],
        synchronize: config.get<string>('TYPEORM_SYNC', 'false') === 'true',
        charset: 'utf8mb4',
        // DATETIMEs are UTC on the server (CURRENT_TIMESTAMP); read/write them as UTC
        // regardless of the Node host's timezone.
        timezone: 'Z',
        ssl: dbSsl(config.get<string>('DATABASE_SSL')),
        extra: {
          allowPublicKeyRetrieval: true,
        },
      }),
    }),
    AuthModule,
    PicksModule,
    AdminModule,
    VillageModule,
    OnboardingModule,
    WishlistModule,
    MailModule,
    MissionsModule,
    GuessModule,
    HallOfFameModule,
    GamesModule,
    GiftTrackerModule,
    RevealModule,
    PointsModule,
    TasksModule,
    ActivitiesModule,
  ],
  providers: [
    {
      provide: APP_GUARD,
      useClass: ThrottlerGuard,
    },
  ],
})
export class AppModule {}
