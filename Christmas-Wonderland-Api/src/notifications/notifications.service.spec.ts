import { ConflictException } from '@nestjs/common';
import { MailSenderRole } from '../entities/mail-message.entity';
import { escapeHtml, festiveEmail } from './email.templates';
import { NotificationsService, REVEAL_EMAIL_ACTION } from './notifications.service';

const flush = () => new Promise((r) => setTimeout(r, 0));

function chain(value: unknown) {
  return {
    sort: () => chain(value),
    lean: () => chain(value),
    exec: async () => value,
  };
}

function setup() {
  const people = [
    { id: 1, name: 'Alice Frost', email: 'alice@x.test' },
    { id: 2, name: 'Bob Holly', email: 'bob@x.test' },
    { id: 3, name: 'Cara Snow', email: null },
  ];
  const picks = [{ id: 1, pickerId: 1, receiverId: 2 }];
  const audit: { action: string }[] = [];
  let nextAuditId = 1;

  const email = {
    enabled: true,
    send: jest.fn().mockResolvedValue(true),
    sendBulk: jest.fn().mockImplementation(async (rs: unknown[], build: (r: unknown) => unknown) => {
      rs.forEach(build);
      return { sent: rs.length, failed: 0 };
    }),
  };
  const db = {
    nextId: jest.fn(async () => nextAuditId++),
  };
  const participantModel = {
    findOne: jest.fn(({ id }: { id: number }) =>
      chain(people.find((p) => p.id === id) ?? null),
    ),
    find: jest.fn((filter?: { email?: unknown; id?: { $nin: number[] } }) => {
      if (filter?.id?.$nin) {
        const excluded = new Set(filter.id.$nin);
        return chain(people.filter((p) => p.email !== null && !excluded.has(p.id)));
      }
      return chain(people);
    }),
  };
  const pickModel = {
    distinct: jest.fn(() => ({
      exec: async () => picks.map((pk) => pk.pickerId),
    })),
  };
  const auditModel = {
    findOne: jest.fn(({ action }: { action: string }) =>
      chain(audit.find((a) => a.action === action) ?? null),
    ),
    create: jest.fn(async (x: { action: string }) => (audit.push(x), x)),
  };
  const config = { get: (k: string) => (k === 'APP_URL' ? 'https://wonderland.example' : undefined) };
  const svc = new NotificationsService(
    email as never,
    config as never,
    db as never,
    participantModel as never,
    pickModel as never,
    auditModel as never,
    {} as never,
  );
  return { svc, email, audit };
}

describe('email templates', () => {
  it('escapes user-provided text', () => {
    expect(escapeHtml('<b>"Hi" & \'bye\'</b>')).toBe('&lt;b&gt;&quot;Hi&quot; &amp; &#39;bye&#39;&lt;/b&gt;');
    const mail = festiveEmail({ subject: 'S', emoji: '🎄', heading: '<script>', paragraphs: ['a <i>b</i>'] });
    expect(mail.html).not.toContain('<script>');
    expect(mail.html).toContain('a &lt;i&gt;b&lt;/i&gt;');
    expect(mail.text).toContain('a <i>b</i>');
  });
});

describe('NotificationsService', () => {
  const pick = { id: 7, pickerId: 1, receiverId: 2 } as never;

  it('emails the child when their Santa writes, without naming the Santa', async () => {
    const { svc, email } = setup();
    svc.notifyNewMail(pick, MailSenderRole.SANTA);
    await flush();
    expect(email.send).toHaveBeenCalledTimes(1);
    const [to, mail] = email.send.mock.calls[0];
    expect(to).toBe('bob@x.test');
    expect(mail.subject).toContain('Secret Santa sent you a letter');
    expect(mail.html).not.toContain('Alice');
    expect(mail.html).toContain('https://wonderland.example');
  });

  it('emails the Santa when the child replies, at most once per cooldown', async () => {
    const { svc, email } = setup();
    svc.notifyNewMail(pick, MailSenderRole.CHILD);
    svc.notifyNewMail(pick, MailSenderRole.CHILD);
    await flush();
    expect(email.send).toHaveBeenCalledTimes(1);
    expect(email.send.mock.calls[0][0]).toBe('alice@x.test');
    expect(email.send.mock.calls[0][1].html).not.toContain('Bob');
  });

  it('announces the reveal only once', async () => {
    const { svc, email, audit } = setup();
    expect(await svc.announceReveal()).toBe(true);
    await flush();
    await flush();
    expect(await svc.announceReveal()).toBe(false);
    expect(email.sendBulk).toHaveBeenCalledTimes(1);
    expect(audit.filter((a) => a.action === REVEAL_EMAIL_ACTION)).toHaveLength(1);
  });

  it('sends draw reminders only to people who have not drawn', async () => {
    const { svc, email } = setup();
    const res = await svc.drawReminder({ id: 1, email: 'alice@x.test' });
    expect(res).toEqual({ recipients: 1, emailEnabled: true });
    await flush();
    expect(email.sendBulk.mock.calls[0][0]).toEqual([expect.objectContaining({ id: 2 })]);
  });

  it('skips people who have no email', async () => {
    const { svc, email } = setup();
    const res = await svc.broadcast({ id: 1, email: 'a' }, 'Hello', 'World');
    expect(res.recipients).toBe(2);
    await flush();
    expect(email.sendBulk.mock.calls[0][0].map((p: { id: number }) => p.id)).toEqual([1, 2]);

    svc.notifyNewMail({ id: 9, pickerId: 3, receiverId: 1 } as never, MailSenderRole.CHILD);
    await flush();
    expect(email.send).not.toHaveBeenCalled();
  });

  it('refuses a second batch while one is sending', async () => {
    const { svc, email } = setup();
    email.sendBulk.mockImplementation(() => new Promise(() => undefined));
    await svc.broadcast({ id: 1, email: 'a' }, 'Hello', 'World');
    await flush();
    await expect(svc.broadcast({ id: 1, email: 'a' }, 'Hello', 'Again')).rejects.toBeInstanceOf(ConflictException);
  });
});
