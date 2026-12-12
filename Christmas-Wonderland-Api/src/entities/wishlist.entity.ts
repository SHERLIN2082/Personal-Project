import { Prop, Schema, SchemaFactory } from '@nestjs/mongoose';
import { HydratedDocument, Schema as MongooseSchema } from 'mongoose';

export interface WishlistItem {
  title: string;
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
