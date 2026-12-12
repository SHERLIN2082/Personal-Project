import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { DatabaseService } from '../database/database.service';
import { Participant, ParticipantDocument } from '../entities/participant.entity';
import { Pick, PickDocument } from '../entities/pick.entity';

export interface AvailableParticipantDto {
  id: number;
  name: string;
  category: string;
}

@Injectable()
export class PicksService {
  private readonly sharedPool: boolean;

  constructor(
    private readonly db: DatabaseService,
    private readonly configService: ConfigService,
    @InjectModel(Participant.name)
    private readonly participantModel: Model<ParticipantDocument>,
    @InjectModel(Pick.name)
    private readonly pickModel: Model<PickDocument>,
  ) {
    this.sharedPool =
      this.configService.get<string>('SHARED_POOL', 'true').toLowerCase() !==
      'false';
  }

  async getAvailable(user: Participant): Promise<AvailableParticipantDto[]> {
    const existingPick = await this.pickModel
      .findOne({ pickerId: user.id })
      .lean()
      .exec();
    if (existingPick) {
      return [];
    }

    const pickedReceiverIds = await this.pickModel.distinct('receiverId').exec();
    const filter: Record<string, unknown> = {
      id: { $nin: [user.id, ...pickedReceiverIds] },
    };
    if (!this.sharedPool) {
      filter.category = user.category;
    }

    const available = await this.participantModel
      .find(filter, { _id: 0, id: 1, name: 1, category: 1 })
      .lean()
      .exec();

    // Fisher-Yates shuffle for randomized order
    for (let i = available.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      [available[i], available[j]] = [available[j], available[i]];
    }

    return available.map((p) => ({
      id: p.id,
      name: p.name,
      category: p.category,
    }));
  }

  async getMyPick(userId: number): Promise<AvailableParticipantDto | null> {
    const pick = await this.pickModel
      .findOne({ pickerId: userId })
      .lean()
      .exec();
    if (!pick) {
      return null;
    }

    const receiver = await this.participantModel
      .findOne({ id: pick.receiverId }, { _id: 0, id: 1, name: 1, category: 1 })
      .lean()
      .exec();

    if (!receiver) {
      return null;
    }

    return {
      id: receiver.id,
      name: receiver.name,
      category: receiver.category,
    };
  }

  async createPick(
    picker: Participant,
    receiverId: number,
  ): Promise<AvailableParticipantDto> {
    if (picker.id === receiverId) {
      throw new BadRequestException('You cannot pick yourself');
    }

    return this.db.inTransaction(async (session) => {
      const poolFilter: Record<string, unknown> = this.sharedPool
        ? {}
        : { category: picker.category };

      const poolParticipants = await this.participantModel
        .find(poolFilter)
        .sort({ id: 1 })
        .session(session ?? null)
        .lean()
        .exec();

      const receiver = poolParticipants.find((p) => p.id === receiverId);
      if (!receiver) {
        throw new NotFoundException('Selected participant not found in pool');
      }

      const poolIds = poolParticipants.map((p) => p.id);
      const existingPicks = await this.pickModel
        .find({ pickerId: { $in: poolIds } })
        .session(session ?? null)
        .lean()
        .exec();

      if (existingPicks.some((pk) => pk.pickerId === picker.id)) {
        throw new ConflictException('You have already made your pick');
      }

      if (existingPicks.some((pk) => pk.receiverId === receiverId)) {
        throw new ConflictException('This person has already been picked');
      }

      // Deadlock prevention: reject if this leaves exactly 1 unmatched picker
      // whose only remaining available card is themselves.
      const pickedPickerIds = new Set(existingPicks.map((pk) => pk.pickerId));
      pickedPickerIds.add(picker.id);

      const pickedReceiverIds = new Set(
        existingPicks.map((pk) => pk.receiverId),
      );
      pickedReceiverIds.add(receiverId);

      const remainingPickers = poolParticipants.filter(
        (p) => !pickedPickerIds.has(p.id),
      );
      const remainingReceivers = poolParticipants.filter(
        (p) => !pickedReceiverIds.has(p.id),
      );

      if (
        remainingPickers.length === 1 &&
        remainingReceivers.length === 1 &&
        remainingPickers[0].id === remainingReceivers[0].id
      ) {
        throw new BadRequestException('Please choose a different card');
      }

      const id = await this.db.nextId('picks', session);
      await this.pickModel.create(
        [
          {
            id,
            pickerId: picker.id,
            receiverId,
          },
        ],
        { session },
      );

      return {
        id: receiver.id,
        name: receiver.name,
        category: receiver.category,
      };
    }, 'draw');
  }
}
