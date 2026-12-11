import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { PointsTransaction } from '../entities/points-transaction.entity';
import { ProfileAnswer } from '../entities/profile-answer.entity';
import { ProfileQuestion } from '../entities/profile-question.entity';
import { OnboardingController } from './onboarding.controller';
import { OnboardingService } from './onboarding.service';

@Module({
  imports: [
    TypeOrmModule.forFeature([ProfileQuestion, ProfileAnswer, PointsTransaction]),
  ],
  controllers: [OnboardingController],
  providers: [OnboardingService],
})
export class OnboardingModule {}
