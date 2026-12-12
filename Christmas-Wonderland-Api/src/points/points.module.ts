import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { Badge, BadgeSchema } from '../entities/badge.entity';
import { PointsTransaction, PointsTransactionSchema } from '../entities/points-transaction.entity';
import { PointsService } from './points.service';

@Module({
  imports: [
    MongooseModule.forFeature([
      { name: PointsTransaction.name, schema: PointsTransactionSchema },
      { name: Badge.name, schema: BadgeSchema },
    ]),
  ],
  providers: [PointsService],
  exports: [PointsService],
})
export class PointsModule {}
