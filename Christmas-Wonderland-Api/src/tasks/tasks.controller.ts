import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseIntPipe,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import { AdminGuard } from '../auth/admin.guard';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { Participant } from '../entities/participant.entity';
import { CreateSantaTaskDto, CreateTaskDto } from './tasks.dto';
import { TasksService } from './tasks.service';

/** Tasks assigned to the signed-in participant. */
@Controller('tasks')
@UseGuards(JwtAuthGuard)
export class TasksController {
  constructor(private readonly tasks: TasksService) {}

  @Get()
  async mine(@Req() req: { user: Participant }) {
    return this.tasks.mine(req.user.id);
  }

  /** Secret Santa: tasks I've set for my child. */
  @Get('for-child')
  async forChild(@Req() req: { user: Participant }) {
    return this.tasks.forChild(req.user.id);
  }

  @Post('for-child')
  async createForChild(@Req() req: { user: Participant }, @Body() dto: CreateSantaTaskDto) {
    return this.tasks.createForChild(req.user, dto);
  }

  @Delete('for-child/:id')
  async withdrawForChild(@Req() req: { user: Participant }, @Param('id', ParseIntPipe) id: number) {
    return this.tasks.withdrawForChild(req.user.id, id);
  }

  @Post(':id/complete')
  async complete(@Req() req: { user: Participant }, @Param('id', ParseIntPipe) id: number) {
    return this.tasks.complete(req.user.id, id);
  }
}

/** Admin-only: create, track and withdraw tasks. */
@Controller('admin/tasks')
@UseGuards(JwtAuthGuard, AdminGuard)
export class AdminTasksController {
  constructor(private readonly tasks: TasksService) {}

  @Get()
  async list() {
    return this.tasks.list();
  }

  @Post()
  async create(@Req() req: { user: Participant }, @Body() dto: CreateTaskDto) {
    return this.tasks.create(req.user, dto);
  }

  @Get(':id')
  async detail(@Param('id', ParseIntPipe) id: number) {
    return this.tasks.detail(id);
  }

  @Delete(':id')
  async withdraw(@Req() req: { user: Participant }, @Param('id', ParseIntPipe) id: number) {
    return this.tasks.withdraw(req.user, id);
  }
}
