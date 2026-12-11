import { Body, Controller, Get, Post, Req, UseGuards } from '@nestjs/common';
import { Type } from 'class-transformer';
import { IsArray, IsInt, IsNotEmpty, IsString, ValidateNested } from 'class-validator';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { Participant } from '../entities/participant.entity';
import { OnboardingService } from './onboarding.service';

class AnswerItemDto {
  @IsInt()
  questionId: number;

  @IsString()
  @IsNotEmpty()
  answerText: string;
}

class SubmitAnswersDto {
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => AnswerItemDto)
  answers: AnswerItemDto[];
}

@Controller('onboarding')
@UseGuards(JwtAuthGuard)
export class OnboardingController {
  constructor(private readonly onboardingService: OnboardingService) {}

  @Get('questions')
  async getQuestions(@Req() req: { user: Participant }) {
    return this.onboardingService.getQuestions(req.user.id);
  }

  @Post('answers')
  async submitAnswers(
    @Req() req: { user: Participant },
    @Body() dto: SubmitAnswersDto,
  ) {
    return this.onboardingService.submitAnswers(req.user, dto.answers);
  }
}
