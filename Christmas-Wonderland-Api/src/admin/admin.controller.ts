import { Body, Controller, Get, Post, Put, Req, UseGuards } from '@nestjs/common';
import { IsBoolean, IsNotEmpty, IsString, MaxLength } from 'class-validator';
import { NotificationsService } from '../notifications/notifications.service';
import { AdminGuard } from '../auth/admin.guard';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { Participant } from '../entities/participant.entity';
import { AdminService } from './admin.service';

class SetRevealDto {
  @IsBoolean()
  isRevealed: boolean;
}

class BroadcastDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(150)
  subject: string;

  @IsString()
  @IsNotEmpty()
  @MaxLength(5000)
  message: string;
}

@Controller('admin')
@UseGuards(JwtAuthGuard, AdminGuard)
export class AdminController {
  constructor(
    private readonly adminService: AdminService,
    private readonly notifications: NotificationsService,
  ) {}

  @Post('auto-complete')
  async autoComplete(@Req() req: { user: Participant }) {
    return this.adminService.autoComplete(req.user);
  }

  @Get('mapping')
  async getMapping(@Req() req: { user: Participant }) {
    return this.adminService.getMapping(req.user);
  }

  @Get('stats')
  async getStats() {
    return this.adminService.getStats();
  }

  @Put('reveal')
  async setRevealed(@Req() req: { user: Participant }, @Body() dto: SetRevealDto) {
    const result = await this.adminService.setRevealed(req.user, dto.isRevealed);
    // Emails everyone the first time the reveal opens (never twice).
    if (result.isRevealed) await this.notifications.announceReveal(req.user);
    return result;
  }

  /** Everyone, for the "assign to specific people" picker. */
  @Get('participants')
  async participants() {
    return this.adminService.listParticipants();
  }

  @Get('notify/summary')
  async notifySummary() {
    const pending = await this.notifications.pendingDrawers();
    return { pendingDrawers: pending.length };
  }

  @Post('notify/broadcast')
  async broadcast(@Req() req: { user: Participant }, @Body() dto: BroadcastDto) {
    return this.notifications.broadcast(req.user, dto.subject.trim(), dto.message.trim());
  }

  @Post('notify/draw-reminder')
  async drawReminder(@Req() req: { user: Participant }) {
    return this.notifications.drawReminder(req.user);
  }
}
