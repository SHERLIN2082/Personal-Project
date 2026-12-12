import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { Participant, ParticipantSchema } from '../entities/participant.entity';
import { Pick, PickSchema } from '../entities/pick.entity';
import { PicksController } from './picks.controller';
import { PicksService } from './picks.service';

@Module({
  imports: [
    MongooseModule.forFeature([
      { name: Participant.name, schema: ParticipantSchema },
      { name: Pick.name, schema: PickSchema },
    ]),
  ],
  controllers: [PicksController],
  providers: [PicksService],
})
export class PicksModule {}
