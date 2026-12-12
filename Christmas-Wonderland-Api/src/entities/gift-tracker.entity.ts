import { Prop, Schema, SchemaFactory } from '@nestjs/mongoose';
import { HydratedDocument } from 'mongoose';

export enum GiftStatus {
  NOT_STARTED = 'Not Started',
  PLANNING = 'Planning',
  PURCHASED = 'Purchased',
  PACKED = 'Packed',
  DELIVERED = 'Delivered',
}

@Schema({
  collection: 'gift_trackers',
  timestamps: { createdAt: false, updatedAt: true },
})
export class GiftTracker {
  @Prop({ type: Number, required: true, unique: true })
  id: number;

  @Prop({ type: Number, required: true, unique: true })
  pickerId: number;

  @Prop({
    type: String,
    enum: GiftStatus,
    default: GiftStatus.NOT_STARTED,
  })
  status: GiftStatus;

  @Prop({ type: Date })
  updatedAt: Date;
}

export type GiftTrackerDocument = HydratedDocument<GiftTracker>;
export const GiftTrackerSchema = SchemaFactory.createForClass(GiftTracker);
