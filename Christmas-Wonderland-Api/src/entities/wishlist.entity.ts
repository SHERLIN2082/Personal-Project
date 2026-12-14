import { Prop, Schema, SchemaFactory } from '@nestjs/mongoose';
import { HydratedDocument, Schema as MongooseSchema } from 'mongoose';

export type WishlistPriority = 'MUST' | 'LOVE' | 'NICE';

/** One label/value line of a product's specification, e.g. Size: M. */
export interface WishlistSpec {
  label: string;
  value: string;
}

/** A product on someone's Dream Gifts list. */
export interface WishlistItem {
  title: string;
  brand?: string;
  specs?: WishlistSpec[];
  quantity?: number;
  /** Free text such as "₹1,500" or "under ₹2k". */
  budget?: string;
  priority?: WishlistPriority;
  link?: string;
  notes?: string;
}

@Schema({
  collection: 'wishlists',
  timestamps: { createdAt: false, updatedAt: true },
})
export class Wishlist {
  @Prop({ type: Number, required: true, unique: true })
  id: number;

  @Prop({ type: Number, required: true, unique: true })
  participantId: number;

  @Prop({ type: String, default: null })
  interests: string | null;

  @Prop({ type: String, default: null })
  hobbies: string | null;

  @Prop({ type: String, maxlength: 255, default: null })
  favoriteColors: string | null;

  @Prop({ type: String, maxlength: 255, default: null })
  favoriteBrands: string | null;

  @Prop({ type: [MongooseSchema.Types.Mixed], default: null })
  itemsJson: WishlistItem[] | null;

  @Prop({ type: String, default: null })
  doNotWant: string | null;

  @Prop({ type: Date })
  updatedAt: Date;
}

export type WishlistDocument = HydratedDocument<Wishlist>;
export const WishlistSchema = SchemaFactory.createForClass(Wishlist);
