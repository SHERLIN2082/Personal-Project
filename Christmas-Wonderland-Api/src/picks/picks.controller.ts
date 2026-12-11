import {
  Body,
  Controller,
  Get,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { Participant } from '../entities/participant.entity';
import { CreatePickDto } from './dto/create-pick.dto';
import { PicksService } from './picks.service';

@Controller('picks')
@UseGuards(JwtAuthGuard)
export class PicksController {
  constructor(private readonly picksService: PicksService) {}

  @Get('available')
  async getAvailable(@Req() req: { user: Participant }) {
    return this.picksService.getAvailable(req.user);
  }

  @Get('me')
  async getMyPick(@Req() req: { user: Participant }) {
    return this.picksService.getMyPick(req.user.id);
  }

  @Post()
  async createPick(
    @Req() req: { user: Participant },
    @Body() dto: CreatePickDto,
  ) {
    return this.picksService.createPick(req.user, dto.receiverId);
  }
}
