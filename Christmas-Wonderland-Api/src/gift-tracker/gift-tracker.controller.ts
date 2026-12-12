import { Body, Controller, Get, Put, Req, UseGuards } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { IsEnum } from 'class-validator';
import { Model } from 'mongoose';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { DatabaseService } from '../database/database.service';
import { GiftStatus, GiftTracker, GiftTrackerDocument } from '../entities/gift-tracker.entity';
import { Participant } from '../entities/participant.entity';

class UpdateGiftStatusDto {
  @IsEnum(GiftStatus)
  status: GiftStatus;
}

@Controller('gift-tracker')
@UseGuards(JwtAuthGuard)
export class GiftTrackerController {
  constructor(
    private readonly db: DatabaseService,
    @InjectModel(GiftTracker.name)
    private readonly trackerModel: Model<GiftTrackerDocument>,
  ) {}

  @Get()
  async getMyStatus(@Req() req: { user: Participant }) {
    const tracker = await this.trackerModel
      .findOne({ pickerId: req.user.id })
      .lean()
      .exec();
    return { status: tracker?.status ?? GiftStatus.NOT_STARTED };
  }

  @Put()
  async updateMyStatus(
    @Req() req: { user: Participant },
    @Body() dto: UpdateGiftStatusDto,
  ) {
    const existing = await this.trackerModel
      .findOne({ pickerId: req.user.id })
      .exec();
    if (existing) {
      existing.status = dto.status;
      await existing.save();
      return { status: existing.status };
    }
    const id = await this.db.nextId('gift_trackers');
    const created = await this.trackerModel.create({
      id,
      pickerId: req.user.id,
      status: dto.status,
    });
    return { status: created.status };
  }
}
