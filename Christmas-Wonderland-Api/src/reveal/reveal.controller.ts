import { Controller, Get, Req, UseGuards } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { EventConfig, EventConfigDocument } from '../entities/event-config.entity';
import { Participant, ParticipantDocument } from '../entities/participant.entity';
import { Pick, PickDocument } from '../entities/pick.entity';
import { NotificationsService } from '../notifications/notifications.service';

@Controller('reveal')
@UseGuards(JwtAuthGuard)
export class RevealController {
  constructor(
    @InjectModel(EventConfig.name)
    private readonly eventModel: Model<EventConfigDocument>,
    @InjectModel(Pick.name)
    private readonly pickModel: Model<PickDocument>,
    @InjectModel(Participant.name)
    private readonly participantModel: Model<ParticipantDocument>,
    private readonly notifications: NotificationsService,
  ) {}

  @Get()
  async getReveal(@Req() req: { user: Participant }) {
    this.notifications.nudgeRevealCheck();
    const event = await this.eventModel.findOne().lean().exec();
    const now = new Date();
    const revealAt = event ? new Date(event.revealAt) : null;
    const isRevealed = Boolean(
      event && revealAt && (event.isRevealed || now >= revealAt),
    );

    if (!isRevealed) {
      const secondsToReveal = revealAt
        ? Math.max(0, Math.floor((revealAt.getTime() - now.getTime()) / 1000))
        : 0;
      return { isRevealed: false, secondsToReveal, mySanta: null };
    }

    const pick = await this.pickModel
      .findOne({ receiverId: req.user.id })
      .lean()
      .exec();
    const picker = pick
      ? await this.participantModel
          .findOne({ id: pick.pickerId }, { _id: 0, name: 1, category: 1 })
          .lean()
          .exec()
      : null;

    return {
      isRevealed: true,
      secondsToReveal: 0,
      mySanta: picker ? { name: picker.name, category: picker.category } : null,
    };
  }
}
