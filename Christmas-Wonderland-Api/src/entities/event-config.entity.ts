import { Prop, Schema, SchemaFactory } from '@nestjs/mongoose';
import { HydratedDocument } from 'mongoose';

@Schema({ collection: 'event_config' })
export class EventConfig {
  @Prop({ type: Number, required: true, unique: true })
  id: number;

  @Prop({ type: String, required: true, maxlength: 255 })
  eventName: string;

  @Prop({ type: String, maxlength: 64, default: 'UTC' })
  timezone: string;

  @Prop({ type: String, required: true, maxlength: 128 })
  giftBudget: string;

  @Prop({ type: Date, required: true })
  revealAt: Date;

  @Prop({ type: Date, required: true })
  wishlistCutoffAt: Date;

  @Prop({ type: String, required: true })
  instructionsText: string;

  @Prop({ type: Boolean, default: false })
  isRevealed: boolean;
}

export type EventConfigDocument = HydratedDocument<EventConfig>;
export const EventConfigSchema = SchemaFactory.createForClass(EventConfig);
