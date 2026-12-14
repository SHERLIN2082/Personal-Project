import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { DatabaseService } from '../database/database.service';
import { EventConfig, EventConfigDocument } from '../entities/event-config.entity';
import { Participant, ParticipantDocument } from '../entities/participant.entity';
import { Pick, PickDocument } from '../entities/pick.entity';
import { PointsTransaction, PointsTransactionDocument } from '../entities/points-transaction.entity';
import { ProfileAnswer, ProfileAnswerDocument } from '../entities/profile-answer.entity';
import { ProfileQuestion, ProfileQuestionDocument } from '../entities/profile-question.entity';
import { Wishlist, WishlistDocument, WishlistItem } from '../entities/wishlist.entity';

export interface UpdateWishlistDto {
  interests?: string;
  hobbies?: string;
  favoriteColors?: string;
  favoriteBrands?: string;
  items?: WishlistItem[];
  doNotWant?: string;
}

/** Trims every field, drops empty ones and blank spec rows. */
function cleanItems(items: WishlistItem[] | undefined): WishlistItem[] | undefined {
  if (!items) return undefined;
  return items
    .map((i) => {
      const t = (s?: string) => (s ?? '').trim();
      const specs = (i.specs ?? [])
        .map((s) => ({ label: t(s.label), value: t(s.value) }))
        .filter((s) => s.value.length > 0);
      const item: WishlistItem = { title: t(i.title) };
      if (t(i.brand)) item.brand = t(i.brand);
      if (specs.length) item.specs = specs;
      if (i.quantity && i.quantity > 1) item.quantity = i.quantity;
      if (t(i.budget)) item.budget = t(i.budget);
      if (i.priority) item.priority = i.priority;
      if (t(i.link)) item.link = t(i.link);
      if (t(i.notes)) item.notes = t(i.notes);
      return item;
    })
    .filter((i) => i.title.length > 0);
}

@Injectable()
export class WishlistService {
  constructor(
    private readonly db: DatabaseService,
    @InjectModel(Wishlist.name)
    private readonly wishlistModel: Model<WishlistDocument>,
    @InjectModel(EventConfig.name)
    private readonly eventModel: Model<EventConfigDocument>,
    @InjectModel(Pick.name)
    private readonly pickModel: Model<PickDocument>,
    @InjectModel(Participant.name)
    private readonly participantModel: Model<ParticipantDocument>,
    @InjectModel(PointsTransaction.name)
    private readonly pointsModel: Model<PointsTransactionDocument>,
    @InjectModel(ProfileAnswer.name)
    private readonly answerModel: Model<ProfileAnswerDocument>,
    @InjectModel(ProfileQuestion.name)
    private readonly questionModel: Model<ProfileQuestionDocument>,
  ) {}

  async getMyWishlist(userId: number) {
    const [wishlist, event] = await Promise.all([
      this.wishlistModel.findOne({ participantId: userId }).lean().exec(),
      this.eventModel.findOne().lean().exec(),
    ]);

    const now = new Date();
    const cutoff = event ? new Date(event.wishlistCutoffAt) : null;
    const canEdit = cutoff ? now < cutoff : true;

    return {
      canEdit,
      cutoffAt: cutoff?.toISOString() ?? null,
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
    const event = await this.eventModel.findOne().lean().exec();
    if (event && new Date() >= new Date(event.wishlistCutoffAt)) {
      throw new BadRequestException('Wishlist editing cutoff has passed');
    }

    const items = cleanItems(dto.items);

    return this.db.inTransaction(async (session) => {
      const existing = await this.wishlistModel
        .findOne({ participantId: userId })
        .session(session ?? null)
        .exec();

      const isFirstTime = !existing;
      if (existing) {
        existing.interests = dto.interests ?? existing.interests ?? null;
        existing.hobbies = dto.hobbies ?? existing.hobbies ?? null;
        existing.favoriteColors = dto.favoriteColors ?? existing.favoriteColors ?? null;
        existing.favoriteBrands = dto.favoriteBrands ?? existing.favoriteBrands ?? null;
        existing.itemsJson = items ?? existing.itemsJson ?? [];
        existing.doNotWant = dto.doNotWant ?? existing.doNotWant ?? null;
        await existing.save({ session });
      } else {
        const wlId = await this.db.nextId('wishlists', session);
        await this.wishlistModel.create(
          [
            {
              id: wlId,
              participantId: userId,
              interests: dto.interests ?? null,
              hobbies: dto.hobbies ?? null,
              favoriteColors: dto.favoriteColors ?? null,
              favoriteBrands: dto.favoriteBrands ?? null,
              itemsJson: items ?? [],
              doNotWant: dto.doNotWant ?? null,
            },
          ],
          { session },
        );
      }

      if (isFirstTime) {
        const ptId = await this.db.nextId('points_transactions', session);
        await this.pointsModel.create(
          [
            {
              id: ptId,
              participantId: userId,
              amount: 25,
              reason: 'WISHLIST_SUBMITTED',
            },
          ],
          { session },
        );
      }

      return { saved: true, pointsAwarded: isFirstTime ? 25 : 0 };
    }, `participant:${userId}`);
  }

  async getChildProfile(pickerId: number) {
    const pick = await this.pickModel.findOne({ pickerId }).lean().exec();
    const child = pick
      ? await this.participantModel.findOne({ id: pick.receiverId }).lean().exec()
      : null;

    if (!pick || !child) {
      throw new NotFoundException('You have not picked a Secret Santa child yet');
    }

    const [wishlist, answers, questions] = await Promise.all([
      this.wishlistModel.findOne({ participantId: child.id }).lean().exec(),
      this.answerModel.find({ participantId: child.id }).lean().exec(),
      this.questionModel.find({ isActive: true }).lean().exec(),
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
