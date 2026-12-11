import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { InjectRepository } from '@nestjs/typeorm';
import { DataSource, Repository } from 'typeorm';
import { Participant } from '../entities/participant.entity';
import { Pick } from '../entities/pick.entity';

export interface AvailableParticipantDto {
  id: number;
  name: string;
  category: string;
}

@Injectable()
export class PicksService {
  private readonly sharedPool: boolean;

  constructor(
    private readonly dataSource: DataSource,
    private readonly configService: ConfigService,
    @InjectRepository(Participant)
    private readonly participantRepo: Repository<Participant>,
    @InjectRepository(Pick)
    private readonly pickRepo: Repository<Pick>,
  ) {
    this.sharedPool =
      this.configService.get<string>('SHARED_POOL', 'true').toLowerCase() !==
      'false';
  }

  async getAvailable(user: Participant): Promise<AvailableParticipantDto[]> {
    const existingPick = await this.pickRepo.findOne({
      where: { pickerId: user.id },
    });
    if (existingPick) {
      return [];
    }

    const qb = this.participantRepo
      .createQueryBuilder('p')
      .leftJoin(Pick, 'pk', 'pk.receiver_id = p.id')
      .where('pk.id IS NULL')
      .andWhere('p.id <> :userId', { userId: user.id });

    if (!this.sharedPool) {
      qb.andWhere('p.category = :category', { category: user.category });
    }

    const available = await qb.select(['p.id', 'p.name', 'p.category']).getMany();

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
    const pick = await this.pickRepo.findOne({
      where: { pickerId: userId },
      relations: ['receiver'],
    });

    if (!pick || !pick.receiver) {
      return null;
    }

    return {
      id: pick.receiver.id,
      name: pick.receiver.name,
      category: pick.receiver.category,
    };
  }

  async createPick(
    picker: Participant,
    receiverId: number,
  ): Promise<AvailableParticipantDto> {
    if (picker.id === receiverId) {
      throw new BadRequestException('You cannot pick yourself');
    }

    return this.dataSource.transaction(async (manager) => {
      // Lock pool participants in deterministic order to prevent deadlocks
      const poolQuery = manager
        .createQueryBuilder(Participant, 'p')
        .setLock('pessimistic_write')
        .orderBy('p.id', 'ASC');

      if (!this.sharedPool) {
        poolQuery.where('p.category = :category', { category: picker.category });
      }

      const poolParticipants = await poolQuery.getMany();
      const receiver = poolParticipants.find((p) => p.id === receiverId);
      if (!receiver) {
        throw new NotFoundException('Selected participant not found in pool');
      }

      const poolIds = poolParticipants.map((p) => p.id);
      const existingPicks = await manager
        .createQueryBuilder(Pick, 'pk')
        .setLock('pessimistic_write')
        .where('pk.picker_id IN (:...poolIds)', { poolIds })
        .getMany();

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

      const newPick = manager.create(Pick, {
        pickerId: picker.id,
        receiverId,
      });
      await manager.save(Pick, newPick);

      return {
        id: receiver.id,
        name: receiver.name,
        category: receiver.category,
      };
    });
  }
}
