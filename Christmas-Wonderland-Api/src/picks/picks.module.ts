import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { Participant } from '../entities/participant.entity';
import { Pick } from '../entities/pick.entity';
import { PicksController } from './picks.controller';
import { PicksService } from './picks.service';

@Module({
  imports: [TypeOrmModule.forFeature([Participant, Pick])],
  controllers: [PicksController],
  providers: [PicksService],
})
export class PicksModule {}
