import {
  Entity,
  PrimaryGeneratedColumn,
  Column,
  CreateDateColumn,
  Unique,
} from 'typeorm';

@Entity('profile_answers')
@Unique(['participantId', 'questionId'])
export class ProfileAnswer {
  @PrimaryGeneratedColumn()
  id: number;

  @Column({ name: 'participant_id', type: 'int' })
  participantId: number;

  @Column({ name: 'question_id', type: 'int' })
  questionId: number;

  @Column({ name: 'answer_text', type: 'text' })
  answerText: string;

  @CreateDateColumn({ name: 'created_at' })
  createdAt: Date;
}
