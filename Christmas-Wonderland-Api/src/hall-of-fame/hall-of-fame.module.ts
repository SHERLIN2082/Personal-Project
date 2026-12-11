import { Module } from '@nestjs/common';
import { PointsModule } from '../points/points.module';
import { HallOfFameController } from './hall-of-fame.controller';

@Module({
  imports: [PointsModule],
  controllers: [HallOfFameController],
})
export class HallOfFameModule {}
