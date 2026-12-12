import { Prop, Schema, SchemaFactory } from '@nestjs/mongoose';
import { HydratedDocument } from 'mongoose';

@Schema({
  collection: 'points_transactions',
  timestamps: { createdAt: true, updatedAt: false },
})
export class PointsTransaction {
  @Prop({ type: Number, required: true, unique: true })
  id: number;

  @Prop({ type: Number, required: true })
  participantId: number;

  @Prop({ type: Number, required: true })
  amount: number;

  @Prop({ type: String, required: true, maxlength: 255 })
  reason: string;

  @Prop({ type: Date })
  createdAt: Date;
}

export type PointsTransactionDocument = HydratedDocument<PointsTransaction>;
export const PointsTransactionSchema = SchemaFactory.createForClass(PointsTransaction);

PointsTransactionSchema.index({ participantId: 1, createdAt: 1 });
