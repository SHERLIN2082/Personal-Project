import {
  Entity,
  PrimaryGeneratedColumn,
  Column,
  UpdateDateColumn,
} from 'typeorm';

export interface WishlistItem {
  title: string;
  link?: string;
  notes?: string;
}

@Entity('wishlists')
export class Wishlist {
  @PrimaryGeneratedColumn()
  id: number;

  @Column({ name: 'participant_id', type: 'int', unique: true })
  participantId: number;

  @Column({ type: 'text', nullable: true })
  interests: string | null;

  @Column({ type: 'text', nullable: true })
  hobbies: string | null;

  @Column({ name: 'favorite_colors', type: 'varchar', length: 255, nullable: true })
  favoriteColors: string | null;

  @Column({ name: 'favorite_brands', type: 'varchar', length: 255, nullable: true })
  favoriteBrands: string | null;

  @Column({ name: 'items_json', type: 'json', nullable: true })
  itemsJson: WishlistItem[] | null;

  @Column({ name: 'do_not_want', type: 'text', nullable: true })
  doNotWant: string | null;

  @UpdateDateColumn({ name: 'updated_at' })
  updatedAt: Date;
}
