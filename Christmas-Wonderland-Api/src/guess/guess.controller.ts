import { BadRequestException, Body, Controller, Get, Post, Req, UseGuards } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { IsInt, IsPositive } from 'class-validator';
import { DataSource, Repository } from 'typeorm';
import { lockParticipant } from '../common/event-date';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { GuessAttempt } from '../entities/guess-attempt.entity';
import { Participant } from '../entities/participant.entity';
import { Pick } from '../entities/pick.entity';
import { PointsTransaction } from '../entities/points-transaction.entity';
import { ProfileAnswer } from '../entities/profile-answer.entity';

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
    private readonly dataSource: DataSource,
    @InjectRepository(Pick)
    private readonly pickRepo: Repository<Pick>,
    @InjectRepository(GuessAttempt)
    private readonly guessRepo: Repository<GuessAttempt>,
    @InjectRepository(ProfileAnswer)
    private readonly answerRepo: Repository<ProfileAnswer>,
    @InjectRepository(Participant)
    private readonly participantRepo: Repository<Participant>,
  ) {}

  @Get('clues')
  async getClues(@Req() req: { user: Participant }) {
    const [santaPick, attempts, participants] = await Promise.all([
      this.pickRepo.findOne({ where: { receiverId: req.user.id } }),
      this.guessRepo.find({ where: { participantId: req.user.id } }),
      this.participantRepo.find({ select: ['id', 'name'], order: { name: 'ASC' } }),
    ]);

    const clues = santaPick
      ? (await this.answerRepo.find({ where: { participantId: santaPick.pickerId } }))
          .slice(0, 3)
          .map((a) => a.answerText)
      : [];

    return {
      hasSanta: Boolean(santaPick),
      clues,
      attemptsUsed: attempts.length,
      maxAttempts: MAX_ATTEMPTS,
      alreadyGuessedCorrectly: attempts.some((a) => a.isCorrect),
      candidates: participants.filter((p) => p.id !== req.user.id),
    };
  }

  @Post()
  async submitGuess(@Req() req: { user: Participant }, @Body() dto: GuessDto) {
    if (dto.guessedParticipantId === req.user.id) {
      throw new BadRequestException('You can\'t be your own Secret Santa!');
    }
    return this.dataSource.transaction(async (manager) => {
      await lockParticipant(manager, req.user.id);
      const attempts = await manager.find(GuessAttempt, {
        where: { participantId: req.user.id },
      });
      if (attempts.some((a) => a.isCorrect)) {
        throw new BadRequestException('You already found your Secret Santa');
      }
      if (attempts.length >= MAX_ATTEMPTS) {
        throw new BadRequestException('No guesses remaining');
      }

      const santaPick = await manager.findOne(Pick, { where: { receiverId: req.user.id } });
      if (!santaPick) {
        throw new BadRequestException('Nobody has drawn you yet');
      }
      const isCorrect = santaPick.pickerId === dto.guessedParticipantId;

      await manager.save(
        GuessAttempt,
        manager.create(GuessAttempt, {
          participantId: req.user.id,
          guessedParticipantId: dto.guessedParticipantId,
          isCorrect,
        }),
      );

      if (isCorrect) {
        await manager.save(
          PointsTransaction,
          manager.create(PointsTransaction, {
            participantId: req.user.id,
            amount: CORRECT_GUESS_POINTS,
            reason: 'CORRECT_SANTA_GUESS',
          }),
        );
      }

      return {
        isCorrect,
        pointsAwarded: isCorrect ? CORRECT_GUESS_POINTS : 0,
        attemptsRemaining: MAX_ATTEMPTS - (attempts.length + 1),
      };
    });
  }
}
