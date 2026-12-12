import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { EventConfig, EventConfigSchema } from '../entities/event-config.entity';
import { PointsTransaction, PointsTransactionSchema } from '../entities/points-transaction.entity';
import { TriviaQuestion, TriviaQuestionSchema } from '../entities/trivia-question.entity';
import { GamesController } from './games.controller';
import { GamesService } from './games.service';

@Module({
  imports: [
    MongooseModule.forFeature([
      { name: TriviaQuestion.name, schema: TriviaQuestionSchema },
      { name: PointsTransaction.name, schema: PointsTransactionSchema },
      { name: EventConfig.name, schema: EventConfigSchema },
    ]),
  ],
  controllers: [GamesController],
  providers: [GamesService],
  exports: [GamesService],
})
export class GamesModule {}
