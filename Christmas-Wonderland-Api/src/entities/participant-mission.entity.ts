import {
  Entity,
  PrimaryGeneratedColumn,
  Column,
  CreateDateColumn,
  Unique,
} from 'typeorm';

export enum MissionStatus {
  ASSIGNED = 'Assigned',
  IN_PROGRESS = 'In Progress',
  SUBMITTED = 'Submitted',
  APPROVED = 'Approved',
  REWARDED = 'Rewarded',
}

@Entity('participant_missions')
@Unique(['participantId', 'templateId'])
export class ParticipantMission {
  @PrimaryGeneratedColumn()
  id: number;

  @Column({ name: 'participant_id', type: 'int' })
  participantId: number;

  @Column({ name: 'template_id', type: 'int' })
  templateId: number;

  @Column({
    type: 'enum',
    enum: MissionStatus,
    default: MissionStatus.ASSIGNED,
  })
  status: MissionStatus;

  @Column({ name: 'assigned_date', type: 'varchar', length: 16 })
  assignedDate: string;

  @CreateDateColumn({ name: 'created_at' })
  createdAt: Date;
}
