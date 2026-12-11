import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { EventConfig } from '../entities/event-config.entity';
import { Pick } from '../entities/pick.entity';
import { PointsTransaction } from '../entities/points-transaction.entity';
import { ProfileAnswer } from '../entities/profile-answer.entity';
import { ProfileQuestion } from '../entities/profile-question.entity';
import { Wishlist } from '../entities/wishlist.entity';
import { WishlistController } from './wishlist.controller';
import { WishlistService } from './wishlist.service';

@Module({
  imports: [
    TypeOrmModule.forFeature([
      Wishlist,
      EventConfig,
      Pick,
      PointsTransaction,
      ProfileAnswer,
      ProfileQuestion,
    ]),
  ],
  controllers: [WishlistController],
  providers: [WishlistService],
})
export class WishlistModule {}
