import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { EventConfig } from '../entities/event-config.entity';
import { Pick } from '../entities/pick.entity';
import { NotificationsModule } from '../notifications/notifications.module';
import { RevealController } from './reveal.controller';

@Module({
  imports: [TypeOrmModule.forFeature([EventConfig, Pick]), NotificationsModule],
  controllers: [RevealController],
})
export class RevealModule {}
