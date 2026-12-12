import { Prop, Schema, SchemaFactory } from '@nestjs/mongoose';
import { HydratedDocument } from 'mongoose';

@Schema({ collection: 'mission_templates' })
export class MissionTemplate {
  @Prop({ type: Number, required: true, unique: true })
  id: number;

  @Prop({ type: String, required: true, maxlength: 64 })
  category: string;

  @Prop({ type: String, required: true, maxlength: 255 })
  title: string;

  @Prop({ type: String, required: true })
  description: string;

  @Prop({ type: Number, default: 20 })
  pointsReward: number;

  @Prop({ type: Boolean, default: false })
  requiresEvidence: boolean;

  @Prop({ type: Boolean, default: true })
  isActive: boolean;
}

export type MissionTemplateDocument = HydratedDocument<MissionTemplate>;
export const MissionTemplateSchema = SchemaFactory.createForClass(MissionTemplate);
