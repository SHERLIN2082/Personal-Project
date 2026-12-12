import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { PointsTransaction, PointsTransactionSchema } from '../entities/points-transaction.entity';
import { ProfileAnswer, ProfileAnswerSchema } from '../entities/profile-answer.entity';
import { ProfileQuestion, ProfileQuestionSchema } from '../entities/profile-question.entity';
import { OnboardingController } from './onboarding.controller';
import { OnboardingService } from './onboarding.service';

@Module({
  imports: [
    MongooseModule.forFeature([
      { name: ProfileQuestion.name, schema: ProfileQuestionSchema },
      { name: ProfileAnswer.name, schema: ProfileAnswerSchema },
      { name: PointsTransaction.name, schema: PointsTransactionSchema },
    ]),
  ],
  controllers: [OnboardingController],
  providers: [OnboardingService],
})
export class OnboardingModule {}
