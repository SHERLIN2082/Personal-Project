import { Prop, Schema, SchemaFactory } from '@nestjs/mongoose';
import { HydratedDocument } from 'mongoose';

export enum MailSenderRole {
  SANTA = 'SANTA',
  CHILD = 'CHILD',
}

@Schema({
  collection: 'mail_messages',
  timestamps: { createdAt: true, updatedAt: false },
})
export class MailMessage {
  @Prop({ type: Number, required: true, unique: true })
  id: number;

  @Prop({ type: Number, required: true })
  pickId: number;

  @Prop({ type: String, enum: MailSenderRole, required: true })
  senderRole: MailSenderRole;

  @Prop({ type: String, required: true })
  body: string;

  @Prop({ type: String, maxlength: 32, default: null })
  reaction: string | null;

  @Prop({ type: Date })
  createdAt: Date;
}

export type MailMessageDocument = HydratedDocument<MailMessage>;
export const MailMessageSchema = SchemaFactory.createForClass(MailMessage);

MailMessageSchema.index({ pickId: 1, createdAt: 1 });
