import { Injectable } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { Announcement, AnnouncementDocument } from '../entities/announcement.entity';
import { ElfTip, ElfTipDocument } from '../entities/elf-tip.entity';
import { EventConfig, EventConfigDocument } from '../entities/event-config.entity';
import { MailMessage, MailMessageDocument } from '../entities/mail-message.entity';
import { Participant, ParticipantDocument } from '../entities/participant.entity';
import { Pick, PickDocument } from '../entities/pick.entity';
import { ProfileAnswer, ProfileAnswerDocument } from '../entities/profile-answer.entity';
import { ProfileQuestion, ProfileQuestionDocument } from '../entities/profile-question.entity';
import { Wishlist, WishlistDocument } from '../entities/wishlist.entity';
import { GamesService } from '../games/games.service';
import { PointsService } from '../points/points.service';
import { TasksService } from '../tasks/tasks.service';

@Injectable()
export class VillageService {
  constructor(
    @InjectModel(EventConfig.name)
    private readonly eventModel: Model<EventConfigDocument>,
    @InjectModel(Announcement.name)
    private readonly announcementModel: Model<AnnouncementDocument>,
    @InjectModel(ElfTip.name)
    private readonly elfTipModel: Model<ElfTipDocument>,
    @InjectModel(Participant.name)
    private readonly participantModel: Model<ParticipantDocument>,
    @InjectModel(Pick.name)
    private readonly pickModel: Model<PickDocument>,
    @InjectModel(ProfileQuestion.name)
    private readonly questionModel: Model<ProfileQuestionDocument>,
    @InjectModel(ProfileAnswer.name)
    private readonly answerModel: Model<ProfileAnswerDocument>,
    @InjectModel(MailMessage.name)
    private readonly mailModel: Model<MailMessageDocument>,
    @InjectModel(Wishlist.name)
    private readonly wishlistModel: Model<WishlistDocument>,
    private readonly pointsService: PointsService,
    private readonly gamesService: GamesService,
    private readonly tasksService: TasksService,
  ) {}

  /**
   * Anonymous "village gossip" from the last week: never names anyone,
   * just shows the event is alive.
   */
  private async recentActivity(now: Date) {
    const since = new Date(now.getTime() - 7 * 86400 * 1000);
    const [picks, mails, wishlists] = await Promise.all([
      this.pickModel.find({ createdAt: { $gt: since } }).sort({ createdAt: -1 }).limit(4).lean().exec(),
      this.mailModel.find({ createdAt: { $gt: since } }).sort({ createdAt: -1 }).limit(3).lean().exec(),
      this.wishlistModel.find({ updatedAt: { $gt: since } }).sort({ updatedAt: -1 }).limit(3).lean().exec(),
    ]);
    const items = [
      ...picks.map((p) => ({ emoji: '🎁', text: 'An elf drew their Secret Santa child', at: new Date(p.createdAt) })),
      ...mails.map((m) => ({ emoji: '✉️', text: 'A secret letter flew through the North Pole', at: new Date(m.createdAt) })),
      ...wishlists.map((w) => ({ emoji: '💝', text: 'Someone polished their Dream Gifts', at: new Date(w.updatedAt) })),
    ];
    return items
      .sort((a, b) => b.at.getTime() - a.at.getTime())
      .slice(0, 6)
      .map((i) => ({ ...i, at: i.at.toISOString() }));
  }

  async getVillageHome(user: Participant) {
    const now = new Date();
    const [
      event,
      announcements,
      elfTips,
      totalCount,
      pickedCount,
      myPick,
      points,
      activeQuestionsCount,
      myAnswersCount,
      activity,
      adventOpenedToday,
      triviaRemaining,
      tasksPending,
    ] = await Promise.all([
      this.eventModel.findOne().lean().exec(),
      this.announcementModel
        .find({ isActive: true })
        .sort({ sortOrder: 1, id: 1 })
        .lean()
        .exec(),
      this.elfTipModel.find({ isActive: true }).lean().exec(),
      this.participantModel.countDocuments().exec(),
      this.pickModel.countDocuments().exec(),
      this.pickModel.findOne({ pickerId: user.id }).lean().exec(),
      this.pointsService.totalFor(user.id),
      this.questionModel.countDocuments({ isActive: true }).exec(),
      this.answerModel.countDocuments({ participantId: user.id }).exec(),
      this.recentActivity(now),
      this.gamesService.adventOpenedToday(user.id),
      this.gamesService.triviaRemaining(user.id),
      this.tasksService.pendingCount(user.id),
    ]);
    const [rank, { nextBadge }] = await Promise.all([
      this.pointsService.rankFor(points),
      this.pointsService.badgeProgress(points),
    ]);

    const revealAt = event ? new Date(event.revealAt) : null;
    const wishlistCutoffAt = event ? new Date(event.wishlistCutoffAt) : null;
    const secondsToReveal = revealAt
      ? Math.max(0, Math.floor((revealAt.getTime() - now.getTime()) / 1000))
      : 0;

    const percentage =
      totalCount > 0 ? Math.round((pickedCount / totalCount) * 100) : 0;

    const tipsByScreen = elfTips.reduce<Record<string, string>>((acc, tip) => {
      acc[tip.screenKey] = tip.tipText;
      return acc;
    }, {});

    return {
      serverTime: now.toISOString(),
      event: event
        ? {
            eventName: event.eventName,
            timezone: event.timezone,
            giftBudget: event.giftBudget,
            revealAt: revealAt!.toISOString(),
            wishlistCutoffAt: wishlistCutoffAt!.toISOString(),
            instructionsText: event.instructionsText,
            isRevealed: event.isRevealed,
            secondsToReveal,
          }
        : null,
      user: {
        id: user.id,
        name: user.name,
        category: user.category,
        role: user.role,
        points,
        rank,
        nextBadge,
        hasPicked: Boolean(myPick),
        onboardingCompleted:
          activeQuestionsCount === 0 || myAnswersCount >= activeQuestionsCount,
      },
      workshopProgress: {
        pickedCount,
        totalCount,
        percentage,
      },
      games: { adventOpenedToday, triviaRemaining, tasksPending },
      activity,
      announcements: announcements.map((a) => ({
        id: a.id,
        title: a.title,
        body: a.body,
      })),
      elfTips: tipsByScreen,
    };
  }
}
