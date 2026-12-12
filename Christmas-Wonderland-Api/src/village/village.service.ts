import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { MoreThan, Repository } from 'typeorm';
import { Announcement } from '../entities/announcement.entity';
import { ElfTip } from '../entities/elf-tip.entity';
import { MailMessage } from '../entities/mail-message.entity';
import { Wishlist } from '../entities/wishlist.entity';
import { GamesService } from '../games/games.service';
import { PointsService } from '../points/points.service';
import { TasksService } from '../tasks/tasks.service';
import { EventConfig } from '../entities/event-config.entity';
import { Participant } from '../entities/participant.entity';
import { Pick } from '../entities/pick.entity';
import { ProfileAnswer } from '../entities/profile-answer.entity';
import { ProfileQuestion } from '../entities/profile-question.entity';

@Injectable()
export class VillageService {
  constructor(
    @InjectRepository(EventConfig)
    private readonly eventRepo: Repository<EventConfig>,
    @InjectRepository(Announcement)
    private readonly announcementRepo: Repository<Announcement>,
    @InjectRepository(ElfTip)
    private readonly elfTipRepo: Repository<ElfTip>,
    @InjectRepository(Participant)
    private readonly participantRepo: Repository<Participant>,
    @InjectRepository(Pick)
    private readonly pickRepo: Repository<Pick>,
    @InjectRepository(ProfileQuestion)
    private readonly questionRepo: Repository<ProfileQuestion>,
    @InjectRepository(ProfileAnswer)
    private readonly answerRepo: Repository<ProfileAnswer>,
    @InjectRepository(MailMessage)
    private readonly mailRepo: Repository<MailMessage>,
    @InjectRepository(Wishlist)
    private readonly wishlistRepo: Repository<Wishlist>,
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
      this.pickRepo.find({ where: { createdAt: MoreThan(since) }, order: { createdAt: 'DESC' }, take: 4 }),
      this.mailRepo.find({ where: { createdAt: MoreThan(since) }, order: { createdAt: 'DESC' }, take: 3 }),
      this.wishlistRepo.find({ where: { updatedAt: MoreThan(since) }, order: { updatedAt: 'DESC' }, take: 3 }),
    ]);
    const items = [
      ...picks.map((p) => ({ emoji: '🎁', text: 'An elf drew their Secret Santa child', at: p.createdAt })),
      ...mails.map((m) => ({ emoji: '✉️', text: 'A secret letter flew through the North Pole', at: m.createdAt })),
      ...wishlists.map((w) => ({ emoji: '💝', text: 'Someone polished their Dream Gifts', at: w.updatedAt })),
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
      this.eventRepo.findOne({ where: {} }),
      this.announcementRepo.find({
        where: { isActive: true },
        order: { sortOrder: 'ASC', id: 'ASC' },
      }),
      this.elfTipRepo.find({ where: { isActive: true } }),
      this.participantRepo.count(),
      this.pickRepo.count(),
      this.pickRepo.findOne({ where: { pickerId: user.id } }),
      this.pointsService.totalFor(user.id),
      this.questionRepo.count({ where: { isActive: true } }),
      this.answerRepo.count({ where: { participantId: user.id } }),
      this.recentActivity(now),
      this.gamesService.adventOpenedToday(user.id),
      this.gamesService.triviaRemaining(user.id),
      this.tasksService.pendingCount(user.id),
    ]);
    const [rank, { nextBadge }] = await Promise.all([
      this.pointsService.rankFor(points),
      this.pointsService.badgeProgress(points),
    ]);

    const secondsToReveal = event
      ? Math.max(0, Math.floor((event.revealAt.getTime() - now.getTime()) / 1000))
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
            revealAt: event.revealAt.toISOString(),
            wishlistCutoffAt: event.wishlistCutoffAt.toISOString(),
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
