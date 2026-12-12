import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { Announcement } from '../entities/announcement.entity';
import { AuditLog } from '../entities/audit-log.entity';
import { MissionTemplate } from '../entities/mission-template.entity';
import { TriviaQuestion } from '../entities/trivia-question.entity';
import { ActivitiesController } from './activities.controller';
import { ActivitiesService } from './activities.service';

@Module({
  imports: [TypeOrmModule.forFeature([MissionTemplate, Announcement, TriviaQuestion, AuditLog])],
  controllers: [ActivitiesController],
  providers: [ActivitiesService],
})
export class ActivitiesModule {}
