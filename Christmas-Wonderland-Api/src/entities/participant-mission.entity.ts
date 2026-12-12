import { Prop, Schema, SchemaFactory } from '@nestjs/mongoose';
import { HydratedDocument } from 'mongoose';

export enum MissionStatus {
  ASSIGNED = 'Assigned',
  IN_PROGRESS = 'In Progress',
  SUBMITTED = 'Submitted',
  APPROVED = 'Approved',
  REWARDED = 'Rewarded',
}

@Schema({
  collection: 'participant_missions',
  timestamps: { createdAt: true, updatedAt: false },
})
export class ParticipantMission {
  @Prop({ type: Number, required: true, unique: true })
  id: number;

  @Prop({ type: Number, required: true })
  participantId: number;

  @Prop({ type: Number, required: true })
  templateId: number;

  @Prop({
    type: String,
    enum: MissionStatus,
    default: MissionStatus.ASSIGNED,
  })
  status: MissionStatus;

  @Prop({ type: String, required: true, maxlength: 16 })
  assignedDate: string;

  @Prop({ type: Date })
  createdAt: Date;
}

export type ParticipantMissionDocument = HydratedDocument<ParticipantMission>;
export const ParticipantMissionSchema = SchemaFactory.createForClass(ParticipantMission);

ParticipantMissionSchema.index({ participantId: 1, templateId: 1 }, { unique: true });
