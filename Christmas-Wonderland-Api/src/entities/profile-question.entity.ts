import { Prop, Schema, SchemaFactory } from '@nestjs/mongoose';
import { HydratedDocument } from 'mongoose';

@Schema({ collection: 'profile_questions' })
export class ProfileQuestion {
  @Prop({ type: Number, required: true, unique: true })
  id: number;

  @Prop({ type: String, required: true, maxlength: 500 })
  questionText: string;

  @Prop({ type: [String], default: null })
  optionsJson: string[] | null;

  @Prop({ type: Number, default: 10 })
  pointsReward: number;

  @Prop({ type: Number, default: 0 })
  sortOrder: number;

  @Prop({ type: Boolean, default: true })
  isActive: boolean;
}

export type ProfileQuestionDocument = HydratedDocument<ProfileQuestion>;
export const ProfileQuestionSchema = SchemaFactory.createForClass(ProfileQuestion);
