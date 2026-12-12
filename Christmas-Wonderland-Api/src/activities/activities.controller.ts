import {
  BadRequestException,
  Body,
  Controller,
  Get,
  Param,
  ParseIntPipe,
  Patch,
  Post,
  Put,
  Req,
  UseGuards,
} from '@nestjs/common';
import { AdminGuard } from '../auth/admin.guard';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { Participant } from '../entities/participant.entity';
import { ActiveDto, AnnouncementDto, MissionDto, TriviaDto } from './activities.dto';
import { ActivitiesService, ActivityKind } from './activities.service';

const KINDS: ActivityKind[] = ['missions', 'announcements', 'trivia'];

/** Admin only: missions, announcements and trivia. */
@Controller('admin/activities')
@UseGuards(JwtAuthGuard, AdminGuard)
export class ActivitiesController {
  constructor(private readonly activities: ActivitiesService) {}

  @Get()
  all() {
    return this.activities.all();
  }

  @Post('missions')
  addMission(@Req() req: { user: Participant }, @Body() dto: MissionDto) {
    return this.activities.saveMission(req.user, dto);
  }

  @Put('missions/:id')
  editMission(@Req() req: { user: Participant }, @Param('id', ParseIntPipe) id: number, @Body() dto: MissionDto) {
    return this.activities.saveMission(req.user, dto, id);
  }

  @Post('announcements')
  addAnnouncement(@Req() req: { user: Participant }, @Body() dto: AnnouncementDto) {
    return this.activities.saveAnnouncement(req.user, dto);
  }

  @Put('announcements/:id')
  editAnnouncement(
    @Req() req: { user: Participant },
    @Param('id', ParseIntPipe) id: number,
    @Body() dto: AnnouncementDto,
  ) {
    return this.activities.saveAnnouncement(req.user, dto, id);
  }

  @Post('trivia')
  addTrivia(@Req() req: { user: Participant }, @Body() dto: TriviaDto) {
    return this.activities.saveTrivia(req.user, dto);
  }

  @Put('trivia/:id')
  editTrivia(@Req() req: { user: Participant }, @Param('id', ParseIntPipe) id: number, @Body() dto: TriviaDto) {
    return this.activities.saveTrivia(req.user, dto, id);
  }

  /** Switch a mission, announcement or trivia question on or off. */
  @Patch(':kind/:id/active')
  setActive(
    @Req() req: { user: Participant },
    @Param('kind') kind: string,
    @Param('id', ParseIntPipe) id: number,
    @Body() dto: ActiveDto,
  ) {
    if (!KINDS.includes(kind as ActivityKind)) throw new BadRequestException('Unknown activity type');
    return this.activities.setActive(req.user, kind as ActivityKind, id, dto.isActive);
  }
}
