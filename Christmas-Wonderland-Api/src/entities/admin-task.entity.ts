import { Column, CreateDateColumn, Entity, PrimaryGeneratedColumn } from 'typeorm';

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
@Entity('admin_tasks')
export class AdminTask {
  @PrimaryGeneratedColumn()
  id: number;

  @Column({ type: 'varchar', length: 150 })
  title: string;

  @Column({ type: 'text' })
  description: string;

  @Column({ name: 'points_reward', type: 'int', default: 20 })
  pointsReward: number;

  @Column({ name: 'due_at', type: 'datetime', nullable: true })
  dueAt: Date | null;

  @Column({ type: 'enum', enum: TaskAudience })
  audience: TaskAudience;

  @Column({ name: 'created_by_id', type: 'int' })
  createdById: number;

  /** False once an admin withdraws it: hidden from everyone, points already earned stay. */
  @Column({ name: 'is_active', type: 'boolean', default: true })
  isActive: boolean;

  @CreateDateColumn({ name: 'created_at' })
  createdAt: Date;
}
