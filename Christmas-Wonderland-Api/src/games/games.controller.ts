import { Body, Controller, Get, Post, Req, UseGuards } from '@nestjs/common';
import { IsInt, IsString } from 'class-validator';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { Participant } from '../entities/participant.entity';
import { GamesService } from './games.service';

class TriviaAnswerDto {
  @IsInt()
  questionId: number;

  @IsString()
  selectedOption: string;
}

@Controller('games')
@UseGuards(JwtAuthGuard)
export class GamesController {
  constructor(private readonly gamesService: GamesService) {}

  @Get('trivia')
  async getTrivia(@Req() req: { user: Participant }) {
    return this.gamesService.getTrivia(req.user.id);
  }

  @Post('trivia/answer')
  async answerTrivia(@Req() req: { user: Participant }, @Body() dto: TriviaAnswerDto) {
    return this.gamesService.answerTrivia(req.user.id, dto.questionId, dto.selectedOption);
  }

  @Get('advent')
  async getAdvent(@Req() req: { user: Participant }) {
    return this.gamesService.getAdvent(req.user.id);
  }

  @Post('advent/open')
  async openAdvent(@Req() req: { user: Participant }) {
    return this.gamesService.openAdvent(req.user.id);
  }
}
