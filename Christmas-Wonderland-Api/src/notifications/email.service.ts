import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import * as nodemailer from 'nodemailer';
import { FestiveEmail } from './email.templates';

export interface BulkResult {
  sent: number;
  failed: number;
}

/**
 * Thin wrapper over nodemailer. When SMTP isn't configured, emails are only
 * logged, so local development works without credentials.
 */
@Injectable()
export class EmailService {
  private readonly logger = new Logger(EmailService.name);
  private readonly transporter: nodemailer.Transporter | null;
  private readonly from: string;
  /** Pause between messages in bulk sends, to stay under SMTP rate limits. */
  readonly bulkDelayMs: number;

  constructor(config: ConfigService) {
    const host = config.get<string>('SMTP_HOST');
    const user = config.get<string>('SMTP_USER');
    const pass = config.get<string>('SMTP_PASS');
    const enabled = config.get<string>('EMAIL_ENABLED', 'true') !== 'false';

    this.from = config.get<string>('SMTP_FROM') || `"Christmas Wonderland" <${user ?? 'no-reply@localhost'}>`;
    this.bulkDelayMs = Number(config.get<string>('EMAIL_BULK_DELAY_MS', '400'));

    if (enabled && host && user && pass) {
      const port = Number(config.get<string>('SMTP_PORT', '587'));
      this.transporter = nodemailer.createTransport({
        host,
        port,
        secure: config.get<string>('SMTP_SECURE', port === 465 ? 'true' : 'false') === 'true',
        auth: { user, pass },
        pool: true,
        maxConnections: 2,
      });
      this.logger.log(`Email enabled via ${host}:${port}`);
    } else {
      this.transporter = null;
      this.logger.warn('Email disabled (SMTP_HOST/SMTP_USER/SMTP_PASS not set, or EMAIL_ENABLED=false); emails will only be logged');
    }
  }

  get enabled(): boolean {
    return this.transporter !== null;
  }

  /** Checks the SMTP login without sending anything. */
  async verify(): Promise<boolean> {
    if (!this.transporter) return false;
    await this.transporter.verify();
    return true;
  }

  /** Sends one email; never throws (failures are logged and reported as false). */
  async send(to: string, email: FestiveEmail): Promise<boolean> {
    if (!this.transporter) {
      this.logger.log(`[email disabled] to=${to} subject="${email.subject}"`);
      return true;
    }
    try {
      await this.transporter.sendMail({
        from: this.from,
        to,
        subject: email.subject,
        html: email.html,
        text: email.text,
      });
      return true;
    } catch (err) {
      this.logger.error(`Failed to email ${to}: ${(err as Error).message}`);
      return false;
    }
  }

  /**
   * Sends one personalised email per recipient (never one email with
   * everyone in To/CC, so addresses aren't exposed).
   */
  async sendBulk<T extends { email: string }>(
    recipients: T[],
    build: (r: T) => FestiveEmail,
  ): Promise<BulkResult> {
    let sent = 0;
    let failed = 0;
    for (const [i, r] of recipients.entries()) {
      if ((await this.send(r.email, build(r)))) sent++;
      else failed++;
      if (this.transporter && i < recipients.length - 1 && this.bulkDelayMs > 0) {
        await new Promise((res) => setTimeout(res, this.bulkDelayMs));
      }
    }
    return { sent, failed };
  }
}
