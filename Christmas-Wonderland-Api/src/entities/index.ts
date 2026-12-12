import { ModelDefinition } from '@nestjs/mongoose';
import { AdminTask, AdminTaskSchema } from './admin-task.entity';
import { Announcement, AnnouncementSchema } from './announcement.entity';
import { AuditLog, AuditLogSchema } from './audit-log.entity';
import { Badge, BadgeSchema } from './badge.entity';
import { ElfTip, ElfTipSchema } from './elf-tip.entity';
import { EventConfig, EventConfigSchema } from './event-config.entity';
import { GiftTracker, GiftTrackerSchema } from './gift-tracker.entity';
import { GuessAttempt, GuessAttemptSchema } from './guess-attempt.entity';
import { MailMessage, MailMessageSchema } from './mail-message.entity';
import { MissionTemplate, MissionTemplateSchema } from './mission-template.entity';
import { ParticipantMission, ParticipantMissionSchema } from './participant-mission.entity';
import { Participant, ParticipantSchema } from './participant.entity';
import { Pick, PickSchema } from './pick.entity';
import { PointsTransaction, PointsTransactionSchema } from './points-transaction.entity';
import { ProfileAnswer, ProfileAnswerSchema } from './profile-answer.entity';
import { ProfileQuestion, ProfileQuestionSchema } from './profile-question.entity';
import { TaskAssignment, TaskAssignmentSchema } from './task-assignment.entity';
import { TriviaQuestion, TriviaQuestionSchema } from './trivia-question.entity';
import { Wishlist, WishlistSchema } from './wishlist.entity';

export const ALL_MODEL_DEFINITIONS: ModelDefinition[] = [
  { name: Participant.name, schema: ParticipantSchema },
  { name: Pick.name, schema: PickSchema },
  { name: AuditLog.name, schema: AuditLogSchema },
  { name: EventConfig.name, schema: EventConfigSchema },
  { name: Announcement.name, schema: AnnouncementSchema },
  { name: ProfileQuestion.name, schema: ProfileQuestionSchema },
  { name: ProfileAnswer.name, schema: ProfileAnswerSchema },
  { name: Wishlist.name, schema: WishlistSchema },
  { name: MailMessage.name, schema: MailMessageSchema },
  { name: PointsTransaction.name, schema: PointsTransactionSchema },
  { name: ElfTip.name, schema: ElfTipSchema },
  { name: MissionTemplate.name, schema: MissionTemplateSchema },
  { name: ParticipantMission.name, schema: ParticipantMissionSchema },
  { name: GuessAttempt.name, schema: GuessAttemptSchema },
  { name: Badge.name, schema: BadgeSchema },
  { name: TriviaQuestion.name, schema: TriviaQuestionSchema },
  { name: GiftTracker.name, schema: GiftTrackerSchema },
  { name: AdminTask.name, schema: AdminTaskSchema },
  { name: TaskAssignment.name, schema: TaskAssignmentSchema },
];

