import { BadRequestException, Body, Controller, Get, Post, Req, UseGuards } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { IsInt, IsPositive } from 'class-validator';
import { Model } from 'mongoose';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { DatabaseService } from '../database/database.service';
import { GuessAttempt, GuessAttemptDocument } from '../entities/guess-attempt.entity';
import { Participant, ParticipantDocument } from '../entities/participant.entity';
import { Pick, PickDocument } from '../entities/pick.entity';
import { PointsTransaction, PointsTransactionDocument } from '../entities/points-transaction.entity';
import { ProfileAnswer, ProfileAnswerDocument } from '../entities/profile-answer.entity';

const MAX_ATTEMPTS = 3;
const CORRECT_GUESS_POINTS = 50;

class GuessDto {
  @IsInt()
  @IsPositive()
  guessedParticipantId: number;
}

@Controller('guess')
@UseGuards(JwtAuthGuard)
export class GuessController {
  constructor(
    private readonly db: DatabaseService,
    @InjectModel(Pick.name)
    private readonly pickModel: Model<PickDocument>,
    @InjectModel(GuessAttempt.name)
    private readonly guessModel: Model<GuessAttemptDocument>,
    @InjectModel(ProfileAnswer.name)
    private readonly answerModel: Model<ProfileAnswerDocument>,
    @InjectModel(Participant.name)
    private readonly participantModel: Model<ParticipantDocument>,
    @InjectModel(PointsTransaction.name)
    private readonly pointsModel: Model<PointsTransactionDocument>,
  ) {}

  @Get('clues')
  async getClues(@Req() req: { user: Participant }) {
    const [santaPick, attempts, participants] = await Promise.all([
      this.pickModel.findOne({ receiverId: req.user.id }).lean().exec(),
      this.guessModel.find({ participantId: req.user.id }).lean().exec(),
      this.participantModel
        .find({}, { _id: 0, id: 1, name: 1 })
        .sort({ name: 1 })
        .lean()
        .exec(),
    ]);

    const clues = santaPick
      ? (
          await this.answerModel
            .find({ participantId: santaPick.pickerId })
            .limit(3)
            .lean()
            .exec()
        ).map((a) => a.answerText)
      : [];

    return {
      hasSanta: Boolean(santaPick),
      clues,
      attemptsUsed: attempts.length,
      maxAttempts: MAX_ATTEMPTS,
      alreadyGuessedCorrectly: attempts.some((a) => a.isCorrect),
      candidates: participants
        .filter((p) => p.id !== req.user.id)
        .map((p) => ({ id: p.id, name: p.name })),
    };
  }

  @Post()
  async submitGuess(@Req() req: { user: Participant }, @Body() dto: GuessDto) {
    if (dto.guessedParticipantId === req.user.id) {
      throw new BadRequestException("You can't be your own Secret Santa!");
    }
    return this.db.inTransaction(async (session) => {
      const attempts = await this.guessModel
        .find({ participantId: req.user.id })
        .session(session ?? null)
        .lean()
        .exec();
      if (attempts.some((a) => a.isCorrect)) {
        throw new BadRequestException('You already found your Secret Santa');
      }
      if (attempts.length >= MAX_ATTEMPTS) {
        throw new BadRequestException('No guesses remaining');
      }

      const santaPick = await this.pickModel
        .findOne({ receiverId: req.user.id })
        .session(session ?? null)
        .lean()
        .exec();
      if (!santaPick) {
        throw new BadRequestException('Nobody has drawn you yet');
      }
      const isCorrect = santaPick.pickerId === dto.guessedParticipantId;

      const guessId = await this.db.nextId('guess_attempts', session);
      await this.guessModel.create(
        [
          {
            id: guessId,
            participantId: req.user.id,
            guessedParticipantId: dto.guessedParticipantId,
            isCorrect,
          },
        ],
        { session },
      );

      if (isCorrect) {
        const ptId = await this.db.nextId('points_transactions', session);
        await this.pointsModel.create(
          [
            {
              id: ptId,
              participantId: req.user.id,
              amount: CORRECT_GUESS_POINTS,
              reason: 'CORRECT_SANTA_GUESS',
            },
          ],
          { session },
        );
      }

      return {
        isCorrect,
        pointsAwarded: isCorrect ? CORRECT_GUESS_POINTS : 0,
        attemptsRemaining: MAX_ATTEMPTS - (attempts.length + 1),
      };
    }, `participant:${req.user.id}`);
  }
}
