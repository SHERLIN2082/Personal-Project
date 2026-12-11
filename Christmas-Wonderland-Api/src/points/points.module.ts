import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { Badge } from '../entities/badge.entity';
import { PointsTransaction } from '../entities/points-transaction.entity';
import { PointsService } from './points.service';

@Module({
  imports: [TypeOrmModule.forFeature([PointsTransaction, Badge])],
  providers: [PointsService],
  exports: [PointsService],
})
export class PointsModule {}
