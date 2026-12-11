import {
  Entity,
  PrimaryGeneratedColumn,
  Column,
  CreateDateColumn,
  Index,
} from 'typeorm';

export enum MailSenderRole {
  SANTA = 'SANTA',
  CHILD = 'CHILD',
}

@Entity('mail_messages')
@Index(['pickId', 'createdAt'])
export class MailMessage {
  @PrimaryGeneratedColumn()
  id: number;

  @Column({ name: 'pick_id', type: 'int' })
  pickId: number;

  @Column({ name: 'sender_role', type: 'enum', enum: MailSenderRole })
  senderRole: MailSenderRole;

  @Column({ type: 'text' })
  body: string;

  @Column({ type: 'varchar', length: 32, nullable: true })
  reaction: string | null;

  @CreateDateColumn({ name: 'created_at' })
  createdAt: Date;
}
