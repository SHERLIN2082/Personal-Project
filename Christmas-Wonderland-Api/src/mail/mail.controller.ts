import {
  Body,
  Controller,
  Get,
  Param,
  ParseIntPipe,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import { IsIn, IsNotEmpty, IsString, MaxLength } from 'class-validator';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { Participant } from '../entities/participant.entity';
import { MailService } from './mail.service';

class SendMailDto {
  @IsIn(['CHILD', 'SANTA'])
  thread: 'CHILD' | 'SANTA';

  @IsString()
  @IsNotEmpty()
  @MaxLength(1000)
  body: string;
}

class ReactMailDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(16)
  reaction: string;
}

@Controller('mail')
@UseGuards(JwtAuthGuard)
export class MailController {
  constructor(private readonly mailService: MailService) {}

  @Get('threads')
  async getThreads(@Req() req: { user: Participant }) {
    return this.mailService.getThreads(req.user.id);
  }

  @Post('send')
  async sendMessage(
    @Req() req: { user: Participant },
    @Body() dto: SendMailDto,
  ) {
    return this.mailService.sendMessage(req.user.id, dto.thread, dto.body);
  }

  @Post(':id/react')
  async react(
    @Req() req: { user: Participant },
    @Param('id', ParseIntPipe) id: number,
    @Body() dto: ReactMailDto,
  ) {
    return this.mailService.reactToMessage(req.user.id, id, dto.reaction);
  }
}
