import { Prop, Schema, SchemaFactory } from '@nestjs/mongoose';
import { HydratedDocument } from 'mongoose';

@Schema({
  collection: 'trivia_questions',
  timestamps: { createdAt: true, updatedAt: false },
})
export class TriviaQuestion {
  @Prop({ type: Number, required: true, unique: true })
  id: number;

  @Prop({ type: String, required: true, maxlength: 500 })
  questionText: string;

  @Prop({ type: [String], required: true })
  optionsJson: string[];

  @Prop({ type: String, required: true, maxlength: 255 })
  correctOption: string;

  @Prop({ type: Number, default: 15 })
  pointsReward: number;

  @Prop({ type: Boolean, default: true })
  isActive: boolean;

  @Prop({ type: Date })
  createdAt: Date;
}

export type TriviaQuestionDocument = HydratedDocument<TriviaQuestion>;
export const TriviaQuestionSchema = SchemaFactory.createForClass(TriviaQuestion);
