import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { EventConfig } from '../entities/event-config.entity';
import { PointsTransaction } from '../entities/points-transaction.entity';
import { TriviaQuestion } from '../entities/trivia-question.entity';
import { GamesController } from './games.controller';
import { GamesService } from './games.service';

@Module({
  imports: [TypeOrmModule.forFeature([TriviaQuestion, PointsTransaction, EventConfig])],
  controllers: [GamesController],
  providers: [GamesService],
  exports: [GamesService],
})
export class GamesModule {}
