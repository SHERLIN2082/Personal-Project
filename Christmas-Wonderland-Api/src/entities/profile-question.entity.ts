import { Entity, PrimaryGeneratedColumn, Column } from 'typeorm';

@Entity('profile_questions')
export class ProfileQuestion {
  @PrimaryGeneratedColumn()
  id: number;

  @Column({ name: 'question_text', type: 'varchar', length: 500 })
  questionText: string;

  @Column({ name: 'options_json', type: 'json', nullable: true })
  optionsJson: string[] | null;

  @Column({ name: 'points_reward', type: 'int', default: 10 })
  pointsReward: number;

  @Column({ name: 'sort_order', type: 'int', default: 0 })
  sortOrder: number;

  @Column({ name: 'is_active', type: 'boolean', default: true })
  isActive: boolean;
}
