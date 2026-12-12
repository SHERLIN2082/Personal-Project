import { Prop, Schema, SchemaFactory } from '@nestjs/mongoose';
import { HydratedDocument } from 'mongoose';

export enum ParticipantCategory {
  EMPLOYEE = 'Employee',
  CONSULTANT = 'Consultant',
  INTERN = 'Intern',
}

export enum ParticipantRole {
  USER = 'user',
  ADMIN = 'admin',
}

@Schema({ collection: 'participants' })
export class Participant {
  @Prop({ type: Number, required: true, unique: true })
  id: number;

  @Prop({ type: String, required: true, maxlength: 255 })
  name: string;

  /**
   * Office email used for Google sign-in. Null for people added without one:
   * they can still be drawn as someone's child, but can't sign in.
   */
  @Prop({ type: String, maxlength: 255, default: null })
  email: string | null;

  @Prop({ type: String, enum: ParticipantCategory, required: true })
  category: ParticipantCategory;

  @Prop({ type: String, maxlength: 64, default: null })
  empId: string | null;

  @Prop({
    type: String,
    enum: ParticipantRole,
    default: ParticipantRole.USER,
  })
  role: ParticipantRole;
}

export type ParticipantDocument = HydratedDocument<Participant>;
export const ParticipantSchema = SchemaFactory.createForClass(Participant);

// Enforce uniqueness on non-null emails while allowing multiple participants with email: null.
ParticipantSchema.index(
  { email: 1 },
  { unique: true, partialFilterExpression: { email: { $type: 'string' } } },
);
