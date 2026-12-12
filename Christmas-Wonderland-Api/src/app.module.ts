import { Module } from '@nestjs/common';
import { ConfigModule, ConfigService } from '@nestjs/config';
import { APP_GUARD } from '@nestjs/core';
import { MongooseModule } from '@nestjs/mongoose';
import { ThrottlerGuard, ThrottlerModule } from '@nestjs/throttler';
import { ActivitiesModule } from './activities/activities.module';
import { AdminModule } from './admin/admin.module';
import { AuthModule } from './auth/auth.module';
import { DatabaseModule } from './database/database.module';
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
import { TasksModule } from './tasks/tasks.module';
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
    MongooseModule.forRootAsync({
      imports: [ConfigModule],
      inject: [ConfigService],
      useFactory: (config: ConfigService) => {
        const uri =
          config.get<string>('MONGODB_URI') ||
          config.get<string>('DATABASE_URL');
        if (!uri) {
          throw new Error('MONGODB_URI or DATABASE_URL must be configured');
        }
        return { uri };
      },
    }),
    DatabaseModule,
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
