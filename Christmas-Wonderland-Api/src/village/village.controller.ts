import { Controller, Get, Req, UseGuards } from '@nestjs/common';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { Participant } from '../entities/participant.entity';
import { VillageService } from './village.service';
import { NotificationsService } from '../notifications/notifications.service';

@Controller('village')
@UseGuards(JwtAuthGuard)
export class VillageController {
  constructor(
    private readonly villageService: VillageService,
    private readonly notifications: NotificationsService,
  ) {}

  @Get()
  async getHome(@Req() req: { user: Participant }) {
    this.notifications.nudgeRevealCheck();
    return this.villageService.getVillageHome(req.user);
  }
}
