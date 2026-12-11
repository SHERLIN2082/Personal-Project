import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { GiftTracker } from '../entities/gift-tracker.entity';
import { GiftTrackerController } from './gift-tracker.controller';

@Module({
  imports: [TypeOrmModule.forFeature([GiftTracker])],
  controllers: [GiftTrackerController],
})
export class GiftTrackerModule {}
