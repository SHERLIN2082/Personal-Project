import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { GuessAttempt } from '../entities/guess-attempt.entity';
import { Participant } from '../entities/participant.entity';
import { Pick } from '../entities/pick.entity';
import { PointsTransaction } from '../entities/points-transaction.entity';
import { ProfileAnswer } from '../entities/profile-answer.entity';
import { GuessController } from './guess.controller';

@Module({
  imports: [
    TypeOrmModule.forFeature([
      Pick,
      GuessAttempt,
      ProfileAnswer,
      PointsTransaction,
      Participant,
    ]),
  ],
  controllers: [GuessController],
})
export class GuessModule {}
