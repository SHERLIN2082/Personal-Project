import {
  ConflictException,
  Injectable,
  Logger,
  OnModuleDestroy,
  OnModuleInit,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { DatabaseService } from '../database/database.service';
import { AdminTask } from '../entities/admin-task.entity';
import { AuditLog, AuditLogDocument } from '../entities/audit-log.entity';
import { EventConfig, EventConfigDocument } from '../entities/event-config.entity';
import { MailSenderRole } from '../entities/mail-message.entity';
import { Participant, ParticipantDocument } from '../entities/participant.entity';
import { Pick, PickDocument } from '../entities/pick.entity';
import { SANTA_TASK_POINTS } from '../tasks/santa-task.rules';
import { BulkResult, EmailService } from './email.service';
import { FestiveEmail, festiveEmail } from './email.templates';

export const REVEAL_EMAIL_ACTION = 'EMAIL_REVEAL_SENT';
/** At most one "you've got mail" email per recipient per thread in this window. */
const MAIL_NOTIFY_COOLDOWN_MS = 30 * 60 * 1000;
const REVEAL_CHECK_INTERVAL_MS = 60 * 1000;

type Actor = { id: number; email: string | null };

@Injectable()
export class NotificationsService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(NotificationsService.name);
  private readonly appUrl: string | undefined;
  private readonly lastMailNotice = new Map<string, number>();
  private bulkJobRunning = false;
  private revealTimer: NodeJS.Timeout | null = null;

  constructor(
    private readonly email: EmailService,
    config: ConfigService,
    private readonly db: DatabaseService,
    @InjectModel(Participant.name)
    private readonly participantModel: Model<ParticipantDocument>,
    @InjectModel(Pick.name)
    private readonly pickModel: Model<PickDocument>,
    @InjectModel(AuditLog.name)
    private readonly auditModel: Model<AuditLogDocument>,
    @InjectModel(EventConfig.name)
    private readonly eventModel: Model<EventConfigDocument>,
  ) {
    this.appUrl = config.get<string>('APP_URL') || undefined;
  }

  private cta() {
    return this.appUrl ? { ctaLabel: 'Open Christmas Wonderland', ctaUrl: this.appUrl } : {};
  }

  private firstName(name: string): string {
    return name.trim().split(/\s+/)[0] ?? name;
  }

  private async logAudit(actor: Actor | undefined, action: string) {
    const id = await this.db.nextId('audit_log');
    await this.auditModel.create({
      id,
      actorId: actor?.id ?? 0,
      actorEmail: actor?.email || 'system',
      action,
    });
  }

  /** Tells a child their Secret Santa set them a task. Fire-and-forget. */
  notifySantaTask(childId: number, title: string): void {
    void (async () => {
      const child = await this.participantModel.findOne({ id: childId }).lean().exec();
      if (!child?.email) return;
      await this.email.send(
        child.email,
        festiveEmail({
          subject: '🎅 Your Secret Santa set you a task!',
          emoji: '🎅',
          heading: 'A task from your Secret Santa',
          greetingName: this.firstName(child.name),
          paragraphs: [
            `Your Secret Santa has a little challenge for you: “${title}”.`,
            `Complete it for ${SANTA_TASK_POINTS} points. You'll find it on the Missions tab.`,
          ],
          ...this.cta(),
        }),
      );
    })().catch((e) => this.logger.error(`Santa task email failed: ${(e as Error).message}`));
  }

  // ── Reveal watcher: emails everyone once when the reveal time passes ──
  onModuleInit() {
    if (process.env.NODE_ENV === 'test' || process.env.VERCEL) return;
    this.revealTimer = setInterval(() => {
      this.checkRevealTime().catch((e) => this.logger.error(`Reveal check failed: ${e.message}`));
    }, REVEAL_CHECK_INTERVAL_MS);
  }

  onModuleDestroy() {
    if (this.revealTimer) clearInterval(this.revealTimer);
  }

  private lastRevealCheck = 0;

  /**
   * Cheap, throttled reveal check that can be called on any request.
   * On Cloud Run the background timer only runs while an instance is awake,
   * so the app's own traffic also triggers the reveal email.
   */
  nudgeRevealCheck(): void {
    const now = Date.now();
    if (now - this.lastRevealCheck < REVEAL_CHECK_INTERVAL_MS) return;
    this.lastRevealCheck = now;
    this.checkRevealTime().catch((e) => this.logger.error(`Reveal check failed: ${e.message}`));
  }

  private async checkRevealTime() {
    const event = await this.eventModel.findOne().lean().exec();
    if (!event) return;
    if (event.isRevealed || new Date() >= new Date(event.revealAt)) {
      await this.announceReveal();
    }
  }

  // ── 1. New North Pole Mail ───────────────────────────────────────────
  /**
   * Tells the recipient they have a new anonymous letter. Fire-and-forget:
   * never blocks or fails the request that sent the letter.
   */
  notifyNewMail(pick: Pick, senderRole: MailSenderRole): void {
    const recipientId = senderRole === MailSenderRole.SANTA ? pick.receiverId : pick.pickerId;
    const key = `${pick.id}:${recipientId}`;
    const now = Date.now();
    const last = this.lastMailNotice.get(key);
    if (last && now - last < MAIL_NOTIFY_COOLDOWN_MS) return;
    this.lastMailNotice.set(key, now);

    void (async () => {
      const recipient = await this.participantModel.findOne({ id: recipientId }).lean().exec();
      if (!recipient?.email) return;
      const fromSanta = senderRole === MailSenderRole.SANTA;
      await this.email.send(
        recipient.email,
        festiveEmail({
          subject: fromSanta
            ? '🎅 Your Secret Santa sent you a letter!'
            : '✉️ Your Secret Santa child wrote back!',
          emoji: fromSanta ? '🎅' : '✉️',
          heading: fromSanta ? 'A letter from the North Pole' : 'Your child replied!',
          greetingName: this.firstName(recipient.name),
          paragraphs: [
            fromSanta
              ? 'Your mysterious Secret Santa just slipped a letter into your North Pole Mail. Who could it be?'
              : 'The person you are Secret Santa for has written back to you in North Pole Mail.',
            'Open the app to read it and reply. Your identity stays a secret!',
          ],
          ...this.cta(),
        }),
      );
    })().catch((e) => this.logger.error(`Mail notification failed: ${e.message}`));
  }

  // ── 2. Grand Reveal ──────────────────────────────────────────────────
  /** Emails everyone that the reveal is open. Runs at most once per event (tracked in audit_log). */
  async announceReveal(actor?: Actor): Promise<boolean> {
    if (this.bulkJobRunning) return false;
    const already = await this.auditModel.findOne({ action: REVEAL_EMAIL_ACTION }).lean().exec();
    if (already) return false;

    // Claim first so a restart or a second trigger can't send twice.
    await this.logAudit(actor, REVEAL_EMAIL_ACTION);
    this.runBulk(
      'EMAIL_REVEAL',
      actor,
      () => this.participantModel.find().sort({ id: 1 }).lean().exec(),
      (p) =>
        festiveEmail({
          subject: '🎁 The Grand Reveal is open!',
          emoji: '🎁',
          heading: 'The Grand Reveal is here!',
          greetingName: this.firstName(p.name),
          paragraphs: [
            'The wait is over. Open Christmas Wonderland and unwrap the vault to find out who your Secret Santa was!',
            'Merry Christmas from all the elves. 🎄',
          ],
          ...this.cta(),
        }),
    );
    return true;
  }

  // ── 3. Admin broadcast ───────────────────────────────────────────────
  async broadcast(actor: Actor, subject: string, message: string) {
    return this.startBulk(
      'EMAIL_BROADCAST',
      actor,
      () => this.participantModel.find().sort({ id: 1 }).lean().exec(),
      (p) =>
        festiveEmail({
          subject,
          emoji: '📣',
          heading: subject,
          greetingName: this.firstName(p.name),
          paragraphs: message.split(/\n{2,}/),
          ...this.cta(),
        }),
    );
  }

  // ── 4. Draw reminder ─────────────────────────────────────────────────
  /** Participants who haven't drawn their Secret Santa child yet. */
  async pendingDrawers(): Promise<Participant[]> {
    const pickedIds = await this.pickModel.distinct('pickerId').exec();
    return this.participantModel
      .find({
        email: { $ne: null },
        id: { $nin: pickedIds },
      })
      .sort({ id: 1 })
      .lean()
      .exec();
  }

  async drawReminder(actor: Actor) {
    return this.startBulk('EMAIL_DRAW_REMINDER', actor, () => this.pendingDrawers(), (p) =>
      festiveEmail({
        subject: "🎄 Don't forget to draw your Secret Santa child!",
        emoji: '🎄',
        heading: 'Your ornament is waiting',
        greetingName: this.firstName(p.name),
        paragraphs: [
          "You haven't drawn your Secret Santa child yet. The mystery ornaments are going fast!",
          'Open Christmas Wonderland, pick an ornament from the deck and start planning a wonderful surprise.',
        ],
        ...this.cta(),
      }),
    );
  }

  // ── 5. New task from an admin ───────────────────────────────────────
  async taskAssigned(actor: Actor, task: AdminTask, recipients: Participant[]) {
    const due = task.dueAt
      ? new Date(task.dueAt).toLocaleDateString('en-IN', {
          day: 'numeric',
          month: 'short',
          timeZone: 'Asia/Kolkata',
        })
      : null;
    return this.startBulk('EMAIL_TASK', actor, async () => recipients, (p) =>
      festiveEmail({
        subject: `📋 New task: ${task.title}`,
        emoji: '📋',
        heading: task.title,
        greetingName: this.firstName(p.name),
        paragraphs: [
          'The North Pole has a new task for you!',
          ...(task.description ? [task.description] : []),
          [
            task.pointsReward > 0 ? `Worth ${task.pointsReward} points.` : '',
            due ? `Due by ${due}.` : '',
          ]
            .filter(Boolean)
            .join(' ') || 'Open the app to see the details.',
          "You'll find it on the Missions tab. Mark it done when you've finished.",
        ],
        ...this.cta(),
      }),
    );
  }

  // ── Bulk job plumbing ────────────────────────────────────────────────
  /** Starts a bulk send in the background and returns how many will be emailed. */
  private async startBulk(
    action: string,
    actor: Actor | undefined,
    load: () => Promise<Participant[]>,
    build: (p: Participant) => FestiveEmail,
  ) {
    if (this.bulkJobRunning) {
      throw new ConflictException('Another email batch is still sending. Try again in a minute.');
    }
    // People added without an email can't be reached.
    const recipients = (await load()).filter((p) => p.email);
    this.runBulk(action, actor, async () => recipients, build);
    return { recipients: recipients.length, emailEnabled: this.email.enabled };
  }

  private runBulk(
    action: string,
    actor: Actor | undefined,
    load: () => Promise<Participant[]>,
    build: (p: Participant) => FestiveEmail,
  ) {
    this.bulkJobRunning = true;
    void (async () => {
      let result: BulkResult = { sent: 0, failed: 0 };
      try {
        const recipients = (await load()).filter(
          (p): p is Participant & { email: string } => Boolean(p.email),
        );
        result = await this.email.sendBulk<Participant & { email: string }>(recipients, build);
        this.logger.log(`${action}: sent=${result.sent} failed=${result.failed}`);
      } finally {
        this.bulkJobRunning = false;
        await this.logAudit(actor, `${action} sent=${result.sent} failed=${result.failed}`);
      }
    })().catch((e) => this.logger.error(`${action} failed: ${e.message}`));
  }
}
