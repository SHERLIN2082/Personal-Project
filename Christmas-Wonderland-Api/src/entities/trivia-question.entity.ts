import { Entity, PrimaryGeneratedColumn, Column, CreateDateColumn } from 'typeorm';

@Entity('trivia_questions')
export class TriviaQuestion {
  @PrimaryGeneratedColumn()
  id: number;

  @Column({ name: 'question_text', type: 'varchar', length: 500 })
  questionText: string;

  @Column({ name: 'options_json', type: 'json' })
  optionsJson: string[];

  @Column({ name: 'correct_option', type: 'varchar', length: 255 })
  correctOption: string;

  @Column({ name: 'points_reward', type: 'int', default: 15 })
  pointsReward: number;

  @Column({ name: 'is_active', type: 'boolean', default: true })
  isActive: boolean;

  @CreateDateColumn({ name: 'created_at' })
  createdAt: Date;
}
