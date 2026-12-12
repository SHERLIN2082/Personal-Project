import { Prop, Schema, SchemaFactory } from '@nestjs/mongoose';
import { HydratedDocument } from 'mongoose';

@Schema({
  collection: 'guess_attempts',
  timestamps: { createdAt: true, updatedAt: false },
})
export class GuessAttempt {
  @Prop({ type: Number, required: true, unique: true })
  id: number;

  @Prop({ type: Number, required: true, index: true })
  participantId: number;

  @Prop({ type: Number, required: true })
  guessedParticipantId: number;

  @Prop({ type: Boolean, required: true })
  isCorrect: boolean;

  @Prop({ type: Date })
  createdAt: Date;
}

export type GuessAttemptDocument = HydratedDocument<GuessAttempt>;
export const GuessAttemptSchema = SchemaFactory.createForClass(GuessAttempt);
