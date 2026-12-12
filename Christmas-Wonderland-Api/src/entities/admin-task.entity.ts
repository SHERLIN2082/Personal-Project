import { Prop, Schema, SchemaFactory } from '@nestjs/mongoose';
import { HydratedDocument } from 'mongoose';

/** Who a task was assigned to when it was created. */
export enum TaskAudience {
  ALL = 'ALL',
  EMPLOYEE = 'Employee',
  CONSULTANT = 'Consultant',
  INTERN = 'Intern',
  PEOPLE = 'PEOPLE',
  /** Set by a Secret Santa for their child (createdById is the Santa). */
  SANTA = 'SANTA',
}

/** A task an admin (or a Secret Santa, audience SANTA) assigns; completing it earns points. */
@Schema({
  collection: 'admin_tasks',
  timestamps: { createdAt: true, updatedAt: false },
})
export class AdminTask {
  @Prop({ type: Number, required: true, unique: true })
  id: number;

  @Prop({ type: String, required: true, maxlength: 150 })
  title: string;

  @Prop({ type: String, default: '' })
  description: string;

  @Prop({ type: Number, default: 20 })
  pointsReward: number;

  @Prop({ type: Date, default: null })
  dueAt: Date | null;

  @Prop({ type: String, enum: TaskAudience, required: true })
  audience: TaskAudience;

  @Prop({ type: Number, required: true })
  createdById: number;

  /** False once an admin withdraws it: hidden from everyone, points already earned stay. */
  @Prop({ type: Boolean, default: true })
  isActive: boolean;

  @Prop({ type: Date })
  createdAt: Date;
}

export type AdminTaskDocument = HydratedDocument<AdminTask>;
export const AdminTaskSchema = SchemaFactory.createForClass(AdminTask);
