import { Controller, Get, Req, UseGuards } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { EventConfig } from '../entities/event-config.entity';
import { Participant } from '../entities/participant.entity';
import { Pick } from '../entities/pick.entity';
import { NotificationsService } from '../notifications/notifications.service';

@Controller('reveal')
@UseGuards(JwtAuthGuard)
export class RevealController {
  constructor(
    @InjectRepository(EventConfig)
    private readonly eventRepo: Repository<EventConfig>,
    @InjectRepository(Pick)
    private readonly pickRepo: Repository<Pick>,
    private readonly notifications: NotificationsService,
  ) {}

  @Get()
  async getReveal(@Req() req: { user: Participant }) {
    this.notifications.nudgeRevealCheck();
    const event = await this.eventRepo.findOne({ where: {} });
    const now = new Date();
    const isRevealed = Boolean(
      event && (event.isRevealed || now >= event.revealAt),
    );

    if (!isRevealed) {
      const secondsToReveal = event
        ? Math.max(0, Math.floor((event.revealAt.getTime() - now.getTime()) / 1000))
        : 0;
      return { isRevealed: false, secondsToReveal, mySanta: null };
    }

    const pick = await this.pickRepo.findOne({
      where: { receiverId: req.user.id },
      relations: ['picker'],
    });

    return {
      isRevealed: true,
      secondsToReveal: 0,
      mySanta: pick?.picker
        ? { name: pick.picker.name, category: pick.picker.category }
        : null,
    };
  }
}
