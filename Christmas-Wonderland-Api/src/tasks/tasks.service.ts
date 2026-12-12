import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { DataSource, In, Not, Repository } from 'typeorm';
import { lockParticipant } from '../common/event-date';
import { AdminTask, TaskAudience } from '../entities/admin-task.entity';
import { AuditLog } from '../entities/audit-log.entity';
import { Participant, ParticipantCategory } from '../entities/participant.entity';
import { PointsTransaction } from '../entities/points-transaction.entity';
import { TaskAssignment, TaskStatus } from '../entities/task-assignment.entity';
import { NotificationsService } from '../notifications/notifications.service';
import { Pick } from '../entities/pick.entity';
import { SANTA_MAX_OPEN_TASKS, SANTA_TASK_POINTS } from './santa-task.rules';
import { CreateSantaTaskDto, CreateTaskDto } from './tasks.dto';

type Actor = { id: number; email: string | null };

export function taskReason(taskId: number): string {
  return `TASK_${taskId}`;
}

@Injectable()
export class TasksService {
  private readonly logger = new Logger(TasksService.name);

  constructor(
    private readonly dataSource: DataSource,
    @InjectRepository(AdminTask)
    private readonly taskRepo: Repository<AdminTask>,
    @InjectRepository(TaskAssignment)
    private readonly assignmentRepo: Repository<TaskAssignment>,
    @InjectRepository(Participant)
    private readonly participantRepo: Repository<Participant>,
    private readonly notifications: NotificationsService,
  ) {}

  // ── Admin ────────────────────────────────────────────────────────────
  private async resolveTargets(dto: CreateTaskDto): Promise<Participant[]> {
    switch (dto.audience) {
      case TaskAudience.ALL:
        return this.participantRepo.find({ order: { name: 'ASC' } });
      case TaskAudience.PEOPLE: {
        const ids = [...new Set(dto.participantIds ?? [])];
        const people = await this.participantRepo.find({ where: { id: In(ids) } });
        if (people.length !== ids.length) {
          throw new BadRequestException('Some selected people no longer exist');
        }
        return people;
      }
      default:
        return this.participantRepo.find({
          where: { category: dto.audience as unknown as ParticipantCategory },
          order: { name: 'ASC' },
        });
    }
  }

  async create(admin: Actor, dto: CreateTaskDto) {
    const targets = await this.resolveTargets(dto);
    if (targets.length === 0) throw new BadRequestException('Nobody matches that audience');
    const dueAt = dto.dueAt ? new Date(dto.dueAt) : null;

    const task = await this.dataSource.transaction(async (m) => {
      const saved = await m.save(
        AdminTask,
        m.create(AdminTask, {
          title: dto.title.trim(),
          description: (dto.description ?? '').trim(),
          pointsReward: dto.pointsReward,
          dueAt,
          audience: dto.audience,
          createdById: admin.id,
        }),
      );
      await m.insert(
        TaskAssignment,
        targets.map((p) => ({ taskId: saved.id, participantId: p.id })),
      );
      await m.save(
        AuditLog,
        m.create(AuditLog, {
          actorId: admin.id,
          actorEmail: admin.email ?? '',
          action: `TASK_CREATED id=${saved.id} assignees=${targets.length}`,
        }),
      );
      return saved;
    });

    let emailed = 0;
    if (dto.notify !== false) {
      try {
        emailed = (await this.notifications.taskAssigned(admin, task, targets)).recipients;
      } catch (e) {
        // Another email batch is running: the task still exists, just no email.
        this.logger.warn(`Task ${task.id} created without email: ${(e as Error).message}`);
      }
    }
    return { id: task.id, assignees: targets.length, emailed };
  }

  async list() {
    const tasks = await this.taskRepo.find({
      where: { isActive: true, audience: Not(TaskAudience.SANTA) },
      order: { createdAt: 'DESC' },
    });
    if (tasks.length === 0) return [];
    const counts = await this.assignmentRepo
      .createQueryBuilder('a')
      .select('a.task_id', 'taskId')
      .addSelect('COUNT(*)', 'total')
      .addSelect(`SUM(CASE WHEN a.status = '${TaskStatus.COMPLETED}' THEN 1 ELSE 0 END)`, 'done')
      .where('a.task_id IN (:...ids)', { ids: tasks.map((t) => t.id) })
      .groupBy('a.task_id')
      .getRawMany<{ taskId: string; total: string; done: string }>();
    const byTask = new Map(counts.map((c) => [Number(c.taskId), c]));
    return tasks.map((t) => ({
      ...this.view(t),
      assignees: Number(byTask.get(t.id)?.total ?? 0),
      completed: Number(byTask.get(t.id)?.done ?? 0),
    }));
  }

  async detail(taskId: number) {
    const task = await this.taskRepo.findOne({
      where: { id: taskId, isActive: true, audience: Not(TaskAudience.SANTA) },
    });
    if (!task) throw new NotFoundException('Task not found');
    const rows = await this.assignmentRepo
      .createQueryBuilder('a')
      .innerJoin(Participant, 'p', 'p.id = a.participant_id')
      .select(['p.id AS id', 'p.name AS name', 'p.category AS category', 'a.status AS status', 'a.completed_at AS completedAt'])
      .where('a.task_id = :taskId', { taskId })
      .orderBy('a.status', 'DESC')
      .addOrderBy('p.name', 'ASC')
      .getRawMany<{ id: number; name: string; category: string; status: string; completedAt: Date | null }>();
    return {
      ...this.view(task),
      people: rows.map((r) => ({
        id: Number(r.id),
        name: r.name,
        category: r.category,
        done: r.status === TaskStatus.COMPLETED,
        completedAt: r.completedAt ? new Date(r.completedAt).toISOString() : null,
      })),
    };
  }

  async withdraw(admin: Actor, taskId: number) {
    const task = await this.taskRepo.findOne({
      where: { id: taskId, isActive: true, audience: Not(TaskAudience.SANTA) },
    });
    if (!task) throw new NotFoundException('Task not found');
    task.isActive = false;
    await this.taskRepo.save(task);
    await this.dataSource.getRepository(AuditLog).save({
      actorId: admin.id,
      actorEmail: admin.email ?? '',
      action: `TASK_WITHDRAWN id=${taskId}`,
    });
    return { withdrawn: true };
  }

  // ── Participants ─────────────────────────────────────────────────────
  async mine(userId: number) {
    const rows = await this.assignmentRepo
      .createQueryBuilder('a')
      .innerJoin(AdminTask, 't', 't.id = a.task_id AND t.is_active = 1')
      .select([
        't.id AS id', 't.title AS title', 't.description AS description',
        't.points_reward AS pointsReward', 't.due_at AS dueAt', 't.created_at AS createdAt',
        't.audience AS audience',
        'a.status AS status', 'a.completed_at AS completedAt',
      ])
      .where('a.participant_id = :userId', { userId })
      .getRawMany<{
        id: number; title: string; description: string; pointsReward: number;
        dueAt: Date | null; createdAt: Date; status: string; completedAt: Date | null; audience: string;
      }>();
    const now = Date.now();
    return rows
      .map((r) => {
        const done = r.status === TaskStatus.COMPLETED;
        const due = r.dueAt ? new Date(r.dueAt) : null;
        return {
          id: Number(r.id),
          title: r.title,
          description: r.description,
          pointsReward: Number(r.pointsReward),
          fromSanta: r.audience === TaskAudience.SANTA,
          dueAt: due?.toISOString() ?? null,
          overdue: !done && due !== null && due.getTime() < now,
          done,
          completedAt: r.completedAt ? new Date(r.completedAt).toISOString() : null,
          createdAt: new Date(r.createdAt).toISOString(),
        };
      })
      .sort(
        (a, b) =>
          Number(a.done) - Number(b.done) ||
          (a.dueAt ?? '9999').localeCompare(b.dueAt ?? '9999') ||
          b.createdAt.localeCompare(a.createdAt),
      );
  }

  async pendingCount(userId: number): Promise<number> {
    return this.assignmentRepo
      .createQueryBuilder('a')
      .innerJoin(AdminTask, 't', 't.id = a.task_id AND t.is_active = 1')
      .where('a.participant_id = :userId', { userId })
      .andWhere('a.status = :s', { s: TaskStatus.ASSIGNED })
      .getCount();
  }

  /** Marks the task done and awards its points exactly once. */
  async complete(userId: number, taskId: number) {
    return this.dataSource.transaction(async (m) => {
      await lockParticipant(m, userId);
      const task = await m.findOne(AdminTask, { where: { id: taskId, isActive: true } });
      const assignment = task
        ? await m.findOne(TaskAssignment, { where: { taskId, participantId: userId } })
        : null;
      if (!task || !assignment) throw new NotFoundException('Task not found');
      if (assignment.status === TaskStatus.COMPLETED) return { done: true, pointsAwarded: 0 };

      assignment.status = TaskStatus.COMPLETED;
      assignment.completedAt = new Date();
      await m.save(TaskAssignment, assignment);
      if (task.pointsReward > 0) {
        await m.save(
          PointsTransaction,
          m.create(PointsTransaction, {
            participantId: userId,
            amount: task.pointsReward,
            reason: taskReason(task.id),
          }),
        );
      }
      return { done: true, pointsAwarded: task.pointsReward };
    });
  }

  // ── Secret Santa → child ─────────────────────────────────────────────
  private async childOf(santaId: number): Promise<number> {
    const pick = await this.dataSource.getRepository(Pick).findOne({ where: { pickerId: santaId } });
    if (!pick) throw new ForbiddenException('Draw your Secret Santa child first');
    return pick.receiverId;
  }

  /** Tasks this Santa has set for their current child. */
  async forChild(santaId: number) {
    const childId = await this.childOf(santaId);
    const rows = await this.assignmentRepo
      .createQueryBuilder('a')
      .innerJoin(AdminTask, 't', 't.id = a.task_id AND t.is_active = 1')
      .select([
        't.id AS id', 't.title AS title', 't.description AS description', 't.due_at AS dueAt',
        't.created_at AS createdAt', 'a.status AS status', 'a.completed_at AS completedAt',
      ])
      .where('t.audience = :aud AND t.created_by_id = :santaId AND a.participant_id = :childId', {
        aud: TaskAudience.SANTA,
        santaId,
        childId,
      })
      .orderBy('t.created_at', 'DESC')
      .getRawMany<{
        id: number; title: string; description: string; dueAt: Date | null;
        createdAt: Date; status: string; completedAt: Date | null;
      }>();
    const tasks = rows.map((r) => ({
      id: Number(r.id),
      title: r.title,
      description: r.description,
      dueAt: r.dueAt ? new Date(r.dueAt).toISOString() : null,
      done: r.status === TaskStatus.COMPLETED,
      completedAt: r.completedAt ? new Date(r.completedAt).toISOString() : null,
      createdAt: new Date(r.createdAt).toISOString(),
    }));
    const open = tasks.filter((t) => !t.done).length;
    return {
      tasks,
      pointsPerTask: SANTA_TASK_POINTS,
      maxOpen: SANTA_MAX_OPEN_TASKS,
      canAddMore: open < SANTA_MAX_OPEN_TASKS,
    };
  }

  async createForChild(santa: Actor, dto: CreateSantaTaskDto) {
    const childId = await this.childOf(santa.id);
    const dueAt = dto.dueAt ? new Date(dto.dueAt) : null;
    const task = await this.dataSource.transaction(async (m) => {
      // Serialises this Santa's requests so the open-task cap can't be raced.
      await lockParticipant(m, santa.id);
      const open = await m
        .createQueryBuilder(TaskAssignment, 'a')
        .innerJoin(AdminTask, 't', 't.id = a.task_id AND t.is_active = 1')
        .where('t.audience = :aud AND t.created_by_id = :santaId AND a.participant_id = :childId', {
          aud: TaskAudience.SANTA,
          santaId: santa.id,
          childId,
        })
        .andWhere('a.status = :s', { s: TaskStatus.ASSIGNED })
        .getCount();
      if (open >= SANTA_MAX_OPEN_TASKS) {
        throw new ConflictException(
          `You can have ${SANTA_MAX_OPEN_TASKS} unfinished tasks at a time. Wait for your child to finish one.`,
        );
      }
      const saved = await m.save(
        AdminTask,
        m.create(AdminTask, {
          title: dto.title.trim(),
          description: (dto.description ?? '').trim(),
          pointsReward: SANTA_TASK_POINTS,
          dueAt,
          audience: TaskAudience.SANTA,
          createdById: santa.id,
        }),
      );
      await m.insert(TaskAssignment, { taskId: saved.id, participantId: childId });
      return saved;
    });
    this.notifications.notifySantaTask(childId, task.title);
    return { id: task.id };
  }

  /** A Santa can take back a task their child hasn't finished yet. */
  async withdrawForChild(santaId: number, taskId: number) {
    const task = await this.taskRepo.findOne({
      where: { id: taskId, isActive: true, audience: TaskAudience.SANTA, createdById: santaId },
    });
    if (!task) throw new NotFoundException('Task not found');
    const done = await this.assignmentRepo.count({ where: { taskId, status: TaskStatus.COMPLETED } });
    if (done > 0) throw new ConflictException('Your child already finished this one');
    task.isActive = false;
    await this.taskRepo.save(task);
    return { withdrawn: true };
  }

  private view(t: AdminTask) {
    return {
      id: t.id,
      title: t.title,
      description: t.description,
      pointsReward: t.pointsReward,
      dueAt: t.dueAt?.toISOString() ?? null,
      audience: t.audience,
      createdAt: t.createdAt.toISOString(),
    };
  }
}
