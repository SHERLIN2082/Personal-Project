import {
  Entity,
  PrimaryGeneratedColumn,
  Column,
  CreateDateColumn,
  ManyToOne,
  JoinColumn,
  Check,
} from 'typeorm';
import { Participant } from './participant.entity';

@Entity('picks')
@Check('"picker_id" <> "receiver_id"')
export class Pick {
  @PrimaryGeneratedColumn()
  id: number;

  @Column({ name: 'picker_id', type: 'int', unique: true })
  pickerId: number;

  @Column({ name: 'receiver_id', type: 'int', unique: true })
  receiverId: number;

  @ManyToOne(() => Participant, { onDelete: 'CASCADE' })
  @JoinColumn({ name: 'picker_id' })
  picker: Participant;

  @ManyToOne(() => Participant, { onDelete: 'CASCADE' })
  @JoinColumn({ name: 'receiver_id' })
  receiver: Participant;

  @CreateDateColumn({ name: 'created_at' })
  createdAt: Date;
}
