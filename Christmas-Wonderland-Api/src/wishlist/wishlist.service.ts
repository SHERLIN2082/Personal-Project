import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { DataSource, Repository } from 'typeorm';
import { EventConfig } from '../entities/event-config.entity';
import { Pick } from '../entities/pick.entity';
import { PointsTransaction } from '../entities/points-transaction.entity';
import { ProfileAnswer } from '../entities/profile-answer.entity';
import { ProfileQuestion } from '../entities/profile-question.entity';
import { Wishlist, WishlistItem } from '../entities/wishlist.entity';

export interface UpdateWishlistDto {
  interests?: string;
  hobbies?: string;
  favoriteColors?: string;
  favoriteBrands?: string;
  items?: WishlistItem[];
  doNotWant?: string;
}

@Injectable()
export class WishlistService {
  constructor(
    private readonly dataSource: DataSource,
    @InjectRepository(Wishlist)
    private readonly wishlistRepo: Repository<Wishlist>,
    @InjectRepository(EventConfig)
    private readonly eventRepo: Repository<EventConfig>,
    @InjectRepository(Pick)
    private readonly pickRepo: Repository<Pick>,
    @InjectRepository(ProfileAnswer)
    private readonly answerRepo: Repository<ProfileAnswer>,
    @InjectRepository(ProfileQuestion)
    private readonly questionRepo: Repository<ProfileQuestion>,
  ) {}

  async getMyWishlist(userId: number) {
    const [wishlist, event] = await Promise.all([
      this.wishlistRepo.findOne({ where: { participantId: userId } }),
      this.eventRepo.findOne({ where: {} }),
    ]);

    const now = new Date();
    const canEdit = event ? now < event.wishlistCutoffAt : true;

    return {
      canEdit,
      cutoffAt: event?.wishlistCutoffAt.toISOString() ?? null,
      wishlist: wishlist
        ? {
            interests: wishlist.interests ?? '',
            hobbies: wishlist.hobbies ?? '',
            favoriteColors: wishlist.favoriteColors ?? '',
            favoriteBrands: wishlist.favoriteBrands ?? '',
            items: wishlist.itemsJson ?? [],
            doNotWant: wishlist.doNotWant ?? '',
          }
        : null,
    };
  }

  async updateMyWishlist(userId: number, dto: UpdateWishlistDto) {
    const event = await this.eventRepo.findOne({ where: {} });
    if (event && new Date() >= event.wishlistCutoffAt) {
      throw new BadRequestException('Wishlist editing cutoff has passed');
    }

    return this.dataSource.transaction(async (manager) => {
      let wishlist = await manager.findOne(Wishlist, {
        where: { participantId: userId },
      });

      const isFirstTime = !wishlist;
      if (!wishlist) {
        wishlist = manager.create(Wishlist, { participantId: userId });
      }

      wishlist.interests = dto.interests ?? wishlist.interests ?? null;
      wishlist.hobbies = dto.hobbies ?? wishlist.hobbies ?? null;
      wishlist.favoriteColors = dto.favoriteColors ?? wishlist.favoriteColors ?? null;
      wishlist.favoriteBrands = dto.favoriteBrands ?? wishlist.favoriteBrands ?? null;
      wishlist.itemsJson = dto.items ?? wishlist.itemsJson ?? [];
      wishlist.doNotWant = dto.doNotWant ?? wishlist.doNotWant ?? null;

      await manager.save(Wishlist, wishlist);

      if (isFirstTime) {
        await manager.save(
          PointsTransaction,
          manager.create(PointsTransaction, {
            participantId: userId,
            amount: 25,
            reason: 'WISHLIST_SUBMITTED',
          }),
        );
      }

      return { saved: true, pointsAwarded: isFirstTime ? 25 : 0 };
    });
  }

  async getChildProfile(pickerId: number) {
    const pick = await this.pickRepo.findOne({
      where: { pickerId },
      relations: ['receiver'],
    });
    if (!pick || !pick.receiver) {
      throw new NotFoundException('You have not picked a Secret Santa child yet');
    }

    const child = pick.receiver;
    const [wishlist, answers, questions] = await Promise.all([
      this.wishlistRepo.findOne({ where: { participantId: child.id } }),
      this.answerRepo.find({ where: { participantId: child.id } }),
      this.questionRepo.find({ where: { isActive: true } }),
    ]);

    const qMap = new Map(questions.map((q) => [q.id, q.questionText]));

    return {
      child: {
        id: child.id,
        name: child.name,
        category: child.category,
      },
      wishlist: wishlist
        ? {
            interests: wishlist.interests ?? '',
            hobbies: wishlist.hobbies ?? '',
            favoriteColors: wishlist.favoriteColors ?? '',
            favoriteBrands: wishlist.favoriteBrands ?? '',
            items: wishlist.itemsJson ?? [],
            doNotWant: wishlist.doNotWant ?? '',
          }
        : null,
      clues: answers
        .map((a) => ({
          question: qMap.get(a.questionId) ?? '',
          answer: a.answerText,
        }))
        .filter((c) => c.question.length > 0),
    };
  }
}
