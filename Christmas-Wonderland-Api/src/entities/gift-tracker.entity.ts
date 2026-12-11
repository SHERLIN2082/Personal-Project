import {
  Entity,
  PrimaryGeneratedColumn,
  Column,
  UpdateDateColumn,
} from 'typeorm';

export enum GiftStatus {
  NOT_STARTED = 'Not Started',
  PLANNING = 'Planning',
  PURCHASED = 'Purchased',
  PACKED = 'Packed',
  DELIVERED = 'Delivered',
}

@Entity('gift_trackers')
export class GiftTracker {
  @PrimaryGeneratedColumn()
  id: number;

  @Column({ name: 'picker_id', type: 'int', unique: true })
  pickerId: number;

  @Column({
    type: 'enum',
    enum: GiftStatus,
    default: GiftStatus.NOT_STARTED,
  })
  status: GiftStatus;

  @UpdateDateColumn({ name: 'updated_at' })
  updatedAt: Date;
}
