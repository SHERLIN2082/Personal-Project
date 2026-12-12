import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { AdminTask, AdminTaskSchema } from '../entities/admin-task.entity';
import { AuditLog, AuditLogSchema } from '../entities/audit-log.entity';
import { Participant, ParticipantSchema } from '../entities/participant.entity';
import { Pick, PickSchema } from '../entities/pick.entity';
import { PointsTransaction, PointsTransactionSchema } from '../entities/points-transaction.entity';
import { TaskAssignment, TaskAssignmentSchema } from '../entities/task-assignment.entity';
import { NotificationsModule } from '../notifications/notifications.module';
import { AdminTasksController, TasksController } from './tasks.controller';
import { TasksService } from './tasks.service';

@Module({
  imports: [
    MongooseModule.forFeature([
      { name: AdminTask.name, schema: AdminTaskSchema },
      { name: TaskAssignment.name, schema: TaskAssignmentSchema },
      { name: Participant.name, schema: ParticipantSchema },
      { name: Pick.name, schema: PickSchema },
      { name: AuditLog.name, schema: AuditLogSchema },
      { name: PointsTransaction.name, schema: PointsTransactionSchema },
    ]),
    NotificationsModule,
  ],
  controllers: [TasksController, AdminTasksController],
  providers: [TasksService],
  exports: [TasksService],
})
export class TasksModule {}
