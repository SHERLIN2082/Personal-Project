import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { Announcement, AnnouncementSchema } from '../entities/announcement.entity';
import { AuditLog, AuditLogSchema } from '../entities/audit-log.entity';
import { MissionTemplate, MissionTemplateSchema } from '../entities/mission-template.entity';
import { TriviaQuestion, TriviaQuestionSchema } from '../entities/trivia-question.entity';
import { ActivitiesController } from './activities.controller';
import { ActivitiesService } from './activities.service';

@Module({
  imports: [
    MongooseModule.forFeature([
      { name: MissionTemplate.name, schema: MissionTemplateSchema },
      { name: Announcement.name, schema: AnnouncementSchema },
      { name: TriviaQuestion.name, schema: TriviaQuestionSchema },
      { name: AuditLog.name, schema: AuditLogSchema },
    ]),
  ],
  controllers: [ActivitiesController],
  providers: [ActivitiesService],
})
export class ActivitiesModule {}
