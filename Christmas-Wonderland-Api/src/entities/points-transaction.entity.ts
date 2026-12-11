import {
  Entity,
  PrimaryGeneratedColumn,
  Column,
  CreateDateColumn,
  Index,
} from 'typeorm';

@Entity('points_transactions')
@Index(['participantId', 'createdAt'])
export class PointsTransaction {
  @PrimaryGeneratedColumn()
  id: number;

  @Column({ name: 'participant_id', type: 'int' })
  participantId: number;

  @Column({ type: 'int' })
  amount: number;

  @Column({ type: 'varchar', length: 255 })
  reason: string;

  @CreateDateColumn({ name: 'created_at' })
  createdAt: Date;
}
