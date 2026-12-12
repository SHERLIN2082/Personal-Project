import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { AdminTask } from '../entities/admin-task.entity';
import { Participant } from '../entities/participant.entity';
import { TaskAssignment } from '../entities/task-assignment.entity';
import { NotificationsModule } from '../notifications/notifications.module';
import { AdminTasksController, TasksController } from './tasks.controller';
import { TasksService } from './tasks.service';

@Module({
  imports: [TypeOrmModule.forFeature([AdminTask, TaskAssignment, Participant]), NotificationsModule],
  controllers: [TasksController, AdminTasksController],
  providers: [TasksService],
  exports: [TasksService],
})
export class TasksModule {}
