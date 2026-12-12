import { Column, CreateDateColumn, Entity, Index, PrimaryGeneratedColumn, Unique } from 'typeorm';

export enum TaskStatus {
  ASSIGNED = 'Assigned',
  COMPLETED = 'Completed',
}

/** One row per (task, participant) the task was assigned to. */
@Entity('task_assignments')
@Unique(['taskId', 'participantId'])
export class TaskAssignment {
  @PrimaryGeneratedColumn()
  id: number;

  @Column({ name: 'task_id', type: 'int' })
  taskId: number;

  @Index()
  @Column({ name: 'participant_id', type: 'int' })
  participantId: number;

  @Column({ type: 'enum', enum: TaskStatus, default: TaskStatus.ASSIGNED })
  status: TaskStatus;

  @Column({ name: 'completed_at', type: 'datetime', nullable: true })
  completedAt: Date | null;

  @CreateDateColumn({ name: 'created_at' })
  createdAt: Date;
}
