import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { DataSource, Repository } from 'typeorm';
import { Participant } from '../entities/participant.entity';
import { PointsTransaction } from '../entities/points-transaction.entity';
import { ProfileAnswer } from '../entities/profile-answer.entity';
import { ProfileQuestion } from '../entities/profile-question.entity';

export interface SubmitAnswerItem {
  questionId: number;
  answerText: string;
}

@Injectable()
export class OnboardingService {
  constructor(
    private readonly dataSource: DataSource,
    @InjectRepository(ProfileQuestion)
    private readonly questionRepo: Repository<ProfileQuestion>,
    @InjectRepository(ProfileAnswer)
    private readonly answerRepo: Repository<ProfileAnswer>,
  ) {}

  async getQuestions(userId: number) {
    const [questions, answers] = await Promise.all([
      this.questionRepo.find({
        where: { isActive: true },
        order: { sortOrder: 'ASC', id: 'ASC' },
      }),
      this.answerRepo.find({ where: { participantId: userId } }),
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
    return this.dataSource.transaction(async (manager) => {
      const questions = await manager.find(ProfileQuestion, {
        where: { isActive: true },
      });
      const questionMap = new Map(questions.map((q) => [q.id, q]));

      let pointsAwarded = 0;

      for (const item of items) {
        const question = questionMap.get(item.questionId);
        if (!question) continue;

        const existing = await manager.findOne(ProfileAnswer, {
          where: { participantId: user.id, questionId: item.questionId },
        });

        if (existing) {
          existing.answerText = item.answerText.trim();
          await manager.save(ProfileAnswer, existing);
        } else {
          await manager.save(
            ProfileAnswer,
            manager.create(ProfileAnswer, {
              participantId: user.id,
              questionId: item.questionId,
              answerText: item.answerText.trim(),
            }),
          );
          if (question.pointsReward > 0) {
            pointsAwarded += question.pointsReward;
            await manager.save(
              PointsTransaction,
              manager.create(PointsTransaction, {
                participantId: user.id,
                amount: question.pointsReward,
                reason: `ONBOARDING_Q_${question.id}`,
              }),
            );
          }
        }
      }

      return { pointsAwarded };
    });
  }
}
