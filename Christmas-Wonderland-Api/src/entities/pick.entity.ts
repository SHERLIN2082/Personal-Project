import { Prop, Schema, SchemaFactory } from '@nestjs/mongoose';
import { HydratedDocument } from 'mongoose';

@Schema({
  collection: 'picks',
  timestamps: { createdAt: true, updatedAt: false },
})
export class Pick {
  @Prop({ type: Number, required: true, unique: true })
  id: number;

  @Prop({ type: Number, required: true, unique: true })
  pickerId: number;

  @Prop({ type: Number, required: true, unique: true })
  receiverId: number;

  @Prop({ type: Date })
  createdAt: Date;
}

export type PickDocument = HydratedDocument<Pick>;
export const PickSchema = SchemaFactory.createForClass(Pick);

PickSchema.pre('validate', function (next) {
  if (this.pickerId === this.receiverId) {
    next(new Error('pickerId and receiverId cannot be equal'));
    return;
  }
  next();
});
