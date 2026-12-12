import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { EventConfig, EventConfigSchema } from '../entities/event-config.entity';
import { Participant, ParticipantSchema } from '../entities/participant.entity';
import { Pick, PickSchema } from '../entities/pick.entity';
import { PointsTransaction, PointsTransactionSchema } from '../entities/points-transaction.entity';
import { ProfileAnswer, ProfileAnswerSchema } from '../entities/profile-answer.entity';
import { ProfileQuestion, ProfileQuestionSchema } from '../entities/profile-question.entity';
import { Wishlist, WishlistSchema } from '../entities/wishlist.entity';
import { WishlistController } from './wishlist.controller';
import { WishlistService } from './wishlist.service';

@Module({
  imports: [
    MongooseModule.forFeature([
      { name: Wishlist.name, schema: WishlistSchema },
      { name: EventConfig.name, schema: EventConfigSchema },
      { name: Pick.name, schema: PickSchema },
      { name: Participant.name, schema: ParticipantSchema },
      { name: PointsTransaction.name, schema: PointsTransactionSchema },
      { name: ProfileAnswer.name, schema: ProfileAnswerSchema },
      { name: ProfileQuestion.name, schema: ProfileQuestionSchema },
    ]),
  ],
  controllers: [WishlistController],
  providers: [WishlistService],
})
export class WishlistModule {}
