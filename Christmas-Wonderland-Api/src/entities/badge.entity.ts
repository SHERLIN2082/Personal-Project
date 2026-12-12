import { Prop, Schema, SchemaFactory } from '@nestjs/mongoose';
import { HydratedDocument } from 'mongoose';

@Schema({ collection: 'badges' })
export class Badge {
  @Prop({ type: Number, required: true, unique: true })
  id: number;

  @Prop({ type: String, required: true, maxlength: 128 })
  name: string;

  @Prop({ type: String, required: true, maxlength: 255 })
  description: string;

  @Prop({ type: Number, default: 50 })
  pointsThreshold: number;
}

export type BadgeDocument = HydratedDocument<Badge>;
export const BadgeSchema = SchemaFactory.createForClass(Badge);
