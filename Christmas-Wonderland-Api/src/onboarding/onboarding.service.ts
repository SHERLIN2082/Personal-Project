import { Injectable } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { DatabaseService } from '../database/database.service';
import { Participant } from '../entities/participant.entity';
import { PointsTransaction, PointsTransactionDocument } from '../entities/points-transaction.entity';
import { ProfileAnswer, ProfileAnswerDocument } from '../entities/profile-answer.entity';
import { ProfileQuestion, ProfileQuestionDocument } from '../entities/profile-question.entity';

export interface SubmitAnswerItem {
  questionId: number;
  answerText: string;
}

@Injectable()
export class OnboardingService {
  constructor(
    private readonly db: DatabaseService,
    @InjectModel(ProfileQuestion.name)
    private readonly questionModel: Model<ProfileQuestionDocument>,
    @InjectModel(ProfileAnswer.name)
    private readonly answerModel: Model<ProfileAnswerDocument>,
    @InjectModel(PointsTransaction.name)
    private readonly pointsModel: Model<PointsTransactionDocument>,
  ) {}

  async getQuestions(userId: number) {
    const [questions, answers] = await Promise.all([
      this.questionModel
        .find({ isActive: true })
        .sort({ sortOrder: 1, id: 1 })
        .lean()
        .exec(),
      this.answerModel.find({ participantId: userId }).lean().exec(),
    ]);

    const answerMap = new Map(answers.map((a) => [a.questionId, a.answerText]));

    return questions.map((q) => ({
      id: q.id,
      questionText: q.questionText,
      options: q.optionsJson ?? [],
      pointsReward: q.pointsReward,
      myAnswer: answerMap.get(q.id) ?? null,
    }));
  }

  async submitAnswers(user: Participant, items: SubmitAnswerItem[]) {
    return this.db.inTransaction(async (session) => {
      const questions = await this.questionModel
        .find({ isActive: true })
        .session(session ?? null)
        .lean()
        .exec();
      const questionMap = new Map(questions.map((q) => [q.id, q]));

      let pointsAwarded = 0;

      for (const item of items) {
        const question = questionMap.get(item.questionId);
        if (!question) continue;

        const existing = await this.answerModel
          .findOne({ participantId: user.id, questionId: item.questionId })
          .session(session ?? null)
          .exec();

        if (existing) {
          existing.answerText = item.answerText.trim();
          await existing.save({ session });
        } else {
          const answerId = await this.db.nextId('profile_answers', session);
          await this.answerModel.create(
            [
              {
                id: answerId,
                participantId: user.id,
                questionId: item.questionId,
                answerText: item.answerText.trim(),
              },
            ],
            { session },
          );
          if (question.pointsReward > 0) {
            pointsAwarded += question.pointsReward;
            const ptId = await this.db.nextId('points_transactions', session);
            await this.pointsModel.create(
              [
                {
                  id: ptId,
                  participantId: user.id,
                  amount: question.pointsReward,
                  reason: `ONBOARDING_Q_${question.id}`,
                },
              ],
              { session },
            );
          }
        }
      }

      return { pointsAwarded };
    }, `participant:${user.id}`);
  }
}
