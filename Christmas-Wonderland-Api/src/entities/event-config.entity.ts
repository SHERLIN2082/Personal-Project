import { Entity, PrimaryGeneratedColumn, Column } from 'typeorm';

@Entity('event_config')
export class EventConfig {
  @PrimaryGeneratedColumn()
  id: number;

  @Column({ name: 'event_name', type: 'varchar', length: 255 })
  eventName: string;

  @Column({ type: 'varchar', length: 64, default: 'UTC' })
  timezone: string;

  @Column({ name: 'gift_budget', type: 'varchar', length: 128 })
  giftBudget: string;

  @Column({ name: 'reveal_at', type: 'datetime' })
  revealAt: Date;

  @Column({ name: 'wishlist_cutoff_at', type: 'datetime' })
  wishlistCutoffAt: Date;

  @Column({ name: 'instructions_text', type: 'text' })
  instructionsText: string;

  @Column({ name: 'is_revealed', type: 'boolean', default: false })
  isRevealed: boolean;
}
