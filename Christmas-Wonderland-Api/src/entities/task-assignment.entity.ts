import { Prop, Schema, SchemaFactory } from '@nestjs/mongoose';
import { HydratedDocument } from 'mongoose';

export enum TaskStatus {
  ASSIGNED = 'Assigned',
  COMPLETED = 'Completed',
}

/** One document per (task, participant) the task was assigned to. */
@Schema({
  collection: 'task_assignments',
  timestamps: { createdAt: true, updatedAt: false },
})
export class TaskAssignment {
  @Prop({ type: Number, required: true, unique: true })
  id: number;

  @Prop({ type: Number, required: true })
  taskId: number;

  @Prop({ type: Number, required: true, index: true })
  participantId: number;

  @Prop({ type: String, enum: TaskStatus, default: TaskStatus.ASSIGNED })
  status: TaskStatus;

  @Prop({ type: Date, default: null })
  completedAt: Date | null;

  @Prop({ type: Date })
  createdAt: Date;
}

export type TaskAssignmentDocument = HydratedDocument<TaskAssignment>;
export const TaskAssignmentSchema = SchemaFactory.createForClass(TaskAssignment);

TaskAssignmentSchema.index({ taskId: 1, participantId: 1 }, { unique: true });
