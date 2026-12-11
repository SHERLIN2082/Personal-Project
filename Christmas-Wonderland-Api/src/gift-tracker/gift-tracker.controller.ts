import { Body, Controller, Get, Put, Req, UseGuards } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { IsEnum } from 'class-validator';
import { Repository } from 'typeorm';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { GiftStatus, GiftTracker } from '../entities/gift-tracker.entity';
import { Participant } from '../entities/participant.entity';

class UpdateGiftStatusDto {
  @IsEnum(GiftStatus)
  status: GiftStatus;
}

@Controller('gift-tracker')
@UseGuards(JwtAuthGuard)
export class GiftTrackerController {
  constructor(
    @InjectRepository(GiftTracker)
    private readonly trackerRepo: Repository<GiftTracker>,
  ) {}

  @Get()
  async getMyStatus(@Req() req: { user: Participant }) {
    const tracker = await this.trackerRepo.findOne({
      where: { pickerId: req.user.id },
    });
    return { status: tracker?.status ?? GiftStatus.NOT_STARTED };
  }

  @Put()
  async updateMyStatus(
    @Req() req: { user: Participant },
    @Body() dto: UpdateGiftStatusDto,
  ) {
    let tracker = await this.trackerRepo.findOne({
      where: { pickerId: req.user.id },
    });
    if (!tracker) {
      tracker = this.trackerRepo.create({ pickerId: req.user.id });
    }
    tracker.status = dto.status;
    await this.trackerRepo.save(tracker);
    return { status: tracker.status };
  }
}
