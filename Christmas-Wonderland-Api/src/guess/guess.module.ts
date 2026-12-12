import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { GuessAttempt, GuessAttemptSchema } from '../entities/guess-attempt.entity';
import { Participant, ParticipantSchema } from '../entities/participant.entity';
import { Pick, PickSchema } from '../entities/pick.entity';
import { PointsTransaction, PointsTransactionSchema } from '../entities/points-transaction.entity';
import { ProfileAnswer, ProfileAnswerSchema } from '../entities/profile-answer.entity';
import { GuessController } from './guess.controller';

@Module({
  imports: [
    MongooseModule.forFeature([
      { name: Pick.name, schema: PickSchema },
      { name: GuessAttempt.name, schema: GuessAttemptSchema },
      { name: ProfileAnswer.name, schema: ProfileAnswerSchema },
      { name: PointsTransaction.name, schema: PointsTransactionSchema },
      { name: Participant.name, schema: ParticipantSchema },
    ]),
  ],
  controllers: [GuessController],
})
export class GuessModule {}
