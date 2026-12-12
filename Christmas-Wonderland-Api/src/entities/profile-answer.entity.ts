import { Prop, Schema, SchemaFactory } from '@nestjs/mongoose';
import { HydratedDocument } from 'mongoose';

@Schema({
  collection: 'profile_answers',
  timestamps: { createdAt: true, updatedAt: false },
})
export class ProfileAnswer {
  @Prop({ type: Number, required: true, unique: true })
  id: number;

  @Prop({ type: Number, required: true })
  participantId: number;

  @Prop({ type: Number, required: true })
  questionId: number;

  @Prop({ type: String, required: true })
  answerText: string;

  @Prop({ type: Date })
  createdAt: Date;
}

export type ProfileAnswerDocument = HydratedDocument<ProfileAnswer>;
export const ProfileAnswerSchema = SchemaFactory.createForClass(ProfileAnswer);

ProfileAnswerSchema.index({ participantId: 1, questionId: 1 }, { unique: true });
