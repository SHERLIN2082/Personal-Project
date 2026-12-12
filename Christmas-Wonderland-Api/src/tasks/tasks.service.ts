import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { DatabaseService } from '../database/database.service';
import { AdminTask, AdminTaskDocument, TaskAudience } from '../entities/admin-task.entity';
import { AuditLog, AuditLogDocument } from '../entities/audit-log.entity';
import { Participant, ParticipantCategory, ParticipantDocument } from '../entities/participant.entity';
import { Pick, PickDocument } from '../entities/pick.entity';
import { PointsTransaction, PointsTransactionDocument } from '../entities/points-transaction.entity';
import { TaskAssignment, TaskAssignmentDocument, TaskStatus } from '../entities/task-assignment.entity';
import { NotificationsService } from '../notifications/notifications.service';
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
    private readonly db: DatabaseService,
    @InjectModel(AdminTask.name)
    private readonly taskModel: Model<AdminTaskDocument>,
    @InjectModel(TaskAssignment.name)
    private readonly assignmentModel: Model<TaskAssignmentDocument>,
    @InjectModel(Participant.name)
    private readonly participantModel: Model<ParticipantDocument>,
    @InjectModel(Pick.name)
    private readonly pickModel: Model<PickDocument>,
    @InjectModel(AuditLog.name)
    private readonly auditModel: Model<AuditLogDocument>,
    @InjectModel(PointsTransaction.name)
    private readonly pointsModel: Model<PointsTransactionDocument>,
    private readonly notifications: NotificationsService,
  ) {}

  // ── Admin ────────────────────────────────────────────────────────────
  private async resolveTargets(dto: CreateTaskDto): Promise<Participant[]> {
    switch (dto.audience) {
      case TaskAudience.ALL:
        return this.participantModel.find().sort({ name: 1 }).lean().exec();
      case TaskAudience.PEOPLE: {
        const ids = [...new Set(dto.participantIds ?? [])];
        const people = await this.participantModel
          .find({ id: { $in: ids } })
          .lean()
          .exec();
        if (people.length !== ids.length) {
          throw new BadRequestException('Some selected people no longer exist');
        }
        return people;
      }
      default:
        return this.participantModel
          .find({ category: dto.audience as unknown as ParticipantCategory })
          .sort({ name: 1 })
          .lean()
          .exec();
    }
  }

  async create(admin: Actor, dto: CreateTaskDto) {
    const targets = await this.resolveTargets(dto);
    if (targets.length === 0) throw new BadRequestException('Nobody matches that audience');
    const dueAt = dto.dueAt ? new Date(dto.dueAt) : null;

    const task = await this.db.inTransaction(async (session) => {
      const taskId = await this.db.nextId('admin_tasks', session);
      const [saved] = await this.taskModel.create(
        [
          {
            id: taskId,
            title: dto.title.trim(),
            description: (dto.description ?? '').trim(),
            pointsReward: dto.pointsReward,
            dueAt,
            audience: dto.audience,
            createdById: admin.id,
          },
        ],
        { session },
      );

      const assignStartId = await this.db.nextIds('task_assignments', targets.length, session);
      await this.assignmentModel.insertMany(
        targets.map((p, idx) => ({
          id: assignStartId + idx,
          taskId: saved.id,
          participantId: p.id,
        })),
        { session },
      );

      const auditId = await this.db.nextId('audit_log', session);
      await this.auditModel.create(
        [
          {
            id: auditId,
            actorId: admin.id,
            actorEmail: admin.email ?? '',
            action: `TASK_CREATED id=${saved.id} assignees=${targets.length}`,
          },
        ],
        { session },
      );
      return saved.toObject();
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
    const tasks = await this.taskModel
      .find({ isActive: true, audience: { $ne: TaskAudience.SANTA } })
      .sort({ createdAt: -1 })
      .lean()
      .exec();
    if (tasks.length === 0) return [];

    const counts = await this.assignmentModel
      .aggregate<{ _id: number; total: number; done: number }>([
        { $match: { taskId: { $in: tasks.map((t) => t.id) } } },
        {
          $group: {
            _id: '$taskId',
            total: { $sum: 1 },
            done: {
              $sum: {
                $cond: [{ $eq: ['$status', TaskStatus.COMPLETED] }, 1, 0],
              },
            },
          },
        },
      ])
      .exec();

    const byTask = new Map(counts.map((c) => [c._id, c]));
    return tasks.map((t) => ({
      ...this.view(t),
      assignees: Number(byTask.get(t.id)?.total ?? 0),
      completed: Number(byTask.get(t.id)?.done ?? 0),
    }));
  }

  async detail(taskId: number) {
    const task = await this.taskModel
      .findOne({ id: taskId, isActive: true, audience: { $ne: TaskAudience.SANTA } })
      .lean()
      .exec();
    if (!task) throw new NotFoundException('Task not found');

    const rows = await this.assignmentModel
      .aggregate<{
        id: number;
        name: string;
        category: string;
        status: string;
        completedAt: Date | null;
      }>([
        { $match: { taskId } },
        {
          $lookup: {
            from: 'participants',
            localField: 'participantId',
            foreignField: 'id',
            as: 'p',
          },
        },
        { $unwind: '$p' },
        {
          $project: {
            _id: 0,
            id: '$p.id',
            name: '$p.name',
            category: '$p.category',
            status: 1,
            completedAt: 1,
          },
        },
        { $sort: { status: -1, name: 1 } },
      ])
      .exec();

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
    const task = await this.taskModel
      .findOneAndUpdate(
        { id: taskId, isActive: true, audience: { $ne: TaskAudience.SANTA } },
        { $set: { isActive: false } },
        { new: true },
      )
      .exec();
    if (!task) throw new NotFoundException('Task not found');

    const auditId = await this.db.nextId('audit_log');
    await this.auditModel.create({
      id: auditId,
      actorId: admin.id,
      actorEmail: admin.email ?? '',
      action: `TASK_WITHDRAWN id=${taskId}`,
    });
    return { withdrawn: true };
  }

  // ── Participants ─────────────────────────────────────────────────────
  async mine(userId: number) {
    const rows = await this.assignmentModel
      .aggregate<{
        id: number;
        title: string;
        description: string;
        pointsReward: number;
        dueAt: Date | null;
        createdAt: Date;
        status: string;
        completedAt: Date | null;
        audience: string;
      }>([
        { $match: { participantId: userId } },
        {
          $lookup: {
            from: 'admin_tasks',
            localField: 'taskId',
            foreignField: 'id',
            as: 't',
          },
        },
        { $unwind: '$t' },
        { $match: { 't.isActive': true } },
        {
          $project: {
            _id: 0,
            id: '$t.id',
            title: '$t.title',
            description: '$t.description',
            pointsReward: '$t.pointsReward',
            dueAt: '$t.dueAt',
            createdAt: '$t.createdAt',
            audience: '$t.audience',
            status: 1,
            completedAt: 1,
          },
        },
      ])
      .exec();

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
    const rows = await this.assignmentModel
      .aggregate<{ count: number }>([
        { $match: { participantId: userId, status: TaskStatus.ASSIGNED } },
        {
          $lookup: {
            from: 'admin_tasks',
            localField: 'taskId',
            foreignField: 'id',
            as: 't',
          },
        },
        { $unwind: '$t' },
        { $match: { 't.isActive': true } },
        { $count: 'count' },
      ])
      .exec();
    return rows[0]?.count ?? 0;
  }

  /** Marks the task done and awards its points exactly once. */
  async complete(userId: number, taskId: number) {
    return this.db.inTransaction(async (session) => {
      const task = await this.taskModel
        .findOne({ id: taskId, isActive: true })
        .session(session ?? null)
        .lean()
        .exec();
      const assignment = task
        ? await this.assignmentModel
            .findOne({ taskId, participantId: userId })
            .session(session ?? null)
            .exec()
        : null;
      if (!task || !assignment) throw new NotFoundException('Task not found');
      if (assignment.status === TaskStatus.COMPLETED) {
        return { done: true, pointsAwarded: 0 };
      }

      assignment.status = TaskStatus.COMPLETED;
      assignment.completedAt = new Date();
      await assignment.save({ session });
      if (task.pointsReward > 0) {
        const ptId = await this.db.nextId('points_transactions', session);
        await this.pointsModel.create(
          [
            {
              id: ptId,
              participantId: userId,
              amount: task.pointsReward,
              reason: taskReason(task.id),
            },
          ],
          { session },
        );
      }
      return { done: true, pointsAwarded: task.pointsReward };
    }, `participant:${userId}`);
  }

  // ── Secret Santa → child ─────────────────────────────────────────────
  private async childOf(santaId: number): Promise<number> {
    const pick = await this.pickModel
      .findOne({ pickerId: santaId })
      .lean()
      .exec();
    if (!pick) throw new ForbiddenException('Draw your Secret Santa child first');
    return pick.receiverId;
  }

  /** Tasks this Santa has set for their current child. */
  async forChild(santaId: number) {
    const childId = await this.childOf(santaId);
    const rows = await this.assignmentModel
      .aggregate<{
        id: number;
        title: string;
        description: string;
        dueAt: Date | null;
        createdAt: Date;
        status: string;
        completedAt: Date | null;
      }>([
        { $match: { participantId: childId } },
        {
          $lookup: {
            from: 'admin_tasks',
            localField: 'taskId',
            foreignField: 'id',
            as: 't',
          },
        },
        { $unwind: '$t' },
        {
          $match: {
            't.isActive': true,
            't.audience': TaskAudience.SANTA,
            't.createdById': santaId,
          },
        },
        {
          $project: {
            _id: 0,
            id: '$t.id',
            title: '$t.title',
            description: '$t.description',
            dueAt: '$t.dueAt',
            createdAt: '$t.createdAt',
            status: 1,
            completedAt: 1,
          },
        },
        { $sort: { createdAt: -1 } },
      ])
      .exec();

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
    const task = await this.db.inTransaction(async (session) => {
      const openRows = await this.assignmentModel
        .aggregate<{ count: number }>([
          { $match: { participantId: childId, status: TaskStatus.ASSIGNED } },
          {
            $lookup: {
              from: 'admin_tasks',
              localField: 'taskId',
              foreignField: 'id',
              as: 't',
            },
          },
          { $unwind: '$t' },
          {
            $match: {
              't.isActive': true,
              't.audience': TaskAudience.SANTA,
              't.createdById': santa.id,
            },
          },
          { $count: 'count' },
        ])
        .session(session ?? null)
        .exec();

      const open = openRows[0]?.count ?? 0;
      if (open >= SANTA_MAX_OPEN_TASKS) {
        throw new ConflictException(
          `You can have ${SANTA_MAX_OPEN_TASKS} unfinished tasks at a time. Wait for your child to finish one.`,
        );
      }

      const taskId = await this.db.nextId('admin_tasks', session);
      const [saved] = await this.taskModel.create(
        [
          {
            id: taskId,
            title: dto.title.trim(),
            description: (dto.description ?? '').trim(),
            pointsReward: SANTA_TASK_POINTS,
            dueAt,
            audience: TaskAudience.SANTA,
            createdById: santa.id,
          },
        ],
        { session },
      );

      const assignId = await this.db.nextId('task_assignments', session);
      await this.assignmentModel.create(
        [{ id: assignId, taskId: saved.id, participantId: childId }],
        { session },
      );
      return saved.toObject();
    }, `participant:${santa.id}`);
    this.notifications.notifySantaTask(childId, task.title);
    return { id: task.id };
  }

  /** A Santa can take back a task their child hasn't finished yet. */
  async withdrawForChild(santaId: number, taskId: number) {
    const task = await this.taskModel
      .findOne({
        id: taskId,
        isActive: true,
        audience: TaskAudience.SANTA,
        createdById: santaId,
      })
      .exec();
    if (!task) throw new NotFoundException('Task not found');
    const done = await this.assignmentModel
      .countDocuments({ taskId, status: TaskStatus.COMPLETED })
      .exec();
    if (done > 0) throw new ConflictException('Your child already finished this one');
    task.isActive = false;
    await task.save();
    return { withdrawn: true };
  }

  private view(t: AdminTask) {
    return {
      id: t.id,
      title: t.title,
      description: t.description,
      pointsReward: t.pointsReward,
      dueAt: t.dueAt ? new Date(t.dueAt).toISOString() : null,
      audience: t.audience,
      createdAt: new Date(t.createdAt).toISOString(),
    };
  }
}
