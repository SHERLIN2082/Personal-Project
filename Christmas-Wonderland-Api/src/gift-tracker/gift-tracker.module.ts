import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { GiftTracker, GiftTrackerSchema } from '../entities/gift-tracker.entity';
import { GiftTrackerController } from './gift-tracker.controller';

@Module({
  imports: [
    MongooseModule.forFeature([
      { name: GiftTracker.name, schema: GiftTrackerSchema },
    ]),
  ],
  controllers: [GiftTrackerController],
})
export class GiftTrackerModule {}
