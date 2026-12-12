import 'dotenv/config';
import * as fs from 'fs';
import * as path from 'path';
import { dbSsl } from '../common/db-ssl';
import { DataSource, EntityTarget, ObjectLiteral } from 'typeorm';
import { Announcement } from '../entities/announcement.entity';
import { AdminTask } from '../entities/admin-task.entity';
import { AuditLog } from '../entities/audit-log.entity';
import { Badge } from '../entities/badge.entity';
import { ElfTip } from '../entities/elf-tip.entity';
import { EventConfig } from '../entities/event-config.entity';
import { GiftTracker } from '../entities/gift-tracker.entity';
import { GuessAttempt } from '../entities/guess-attempt.entity';
import { MailMessage } from '../entities/mail-message.entity';
import { MissionTemplate } from '../entities/mission-template.entity';
import { Participant } from '../entities/participant.entity';
import { ParticipantMission } from '../entities/participant-mission.entity';
import { Pick } from '../entities/pick.entity';
import { PointsTransaction } from '../entities/points-transaction.entity';
import { ProfileAnswer } from '../entities/profile-answer.entity';
import { ProfileQuestion } from '../entities/profile-question.entity';
import { TriviaQuestion } from '../entities/trivia-question.entity';
import { TaskAssignment } from '../entities/task-assignment.entity';
import { Wishlist } from '../entities/wishlist.entity';

/**
 * Loads the event content (event config, announcements, elf tips, quiz,
 * trivia, missions, badges) from seed/*.json. Idempotent: rows are matched
 * on a natural key and updated in place, so it is safe to re-run after
 * editing the JSON.
 */
function readJson<T>(file: string): T {
  const full = path.resolve(process.cwd(), 'seed', file);
  return JSON.parse(fs.readFileSync(full, 'utf-8')) as T;
}

async function upsertBy<T extends ObjectLiteral>(
  ds: DataSource,
  entity: EntityTarget<T>,
  key: keyof T & string,
  rows: Partial<T>[],
): Promise<{ created: number; updated: number }> {
  const repo = ds.getRepository(entity);
  let created = 0;
  let updated = 0;
  for (const row of rows) {
    const existing = await repo.findOne({ where: { [key]: row[key] } as never });
    if (existing) {
      repo.merge(existing, row as never);
      await repo.save(existing);
      updated++;
    } else {
      await repo.save(repo.create(row as never));
      created++;
    }
  }
  return { created, updated };
}

async function run() {
  const ds = new DataSource({
    type: 'mysql',
    url: process.env.DATABASE_URL,
    entities: [
      Participant, Pick, AuditLog, EventConfig, Announcement, ProfileQuestion, ProfileAnswer,
      Wishlist, MailMessage, PointsTransaction, ElfTip, MissionTemplate, ParticipantMission,
      GuessAttempt, Badge, TriviaQuestion, GiftTracker, AdminTask, TaskAssignment,
    ],
    // Same convention as `npm run seed`: make sure every table exists.
    synchronize: true,
    charset: 'utf8mb4',
    // DATETIMEs are UTC on the server (CURRENT_TIMESTAMP); read/write them as UTC
    // regardless of the Node host's timezone.
    timezone: 'Z',
    ssl: dbSsl(),
    extra: { allowPublicKeyRetrieval: true },
  });
  await ds.initialize();

  // Event config is a single row.
  const cfg = readJson<Omit<EventConfig, 'id' | 'revealAt' | 'wishlistCutoffAt'> & {
    revealAt: string;
    wishlistCutoffAt: string;
  }>('event_config.json');
  const eventRepo = ds.getRepository(EventConfig);
  const event = (await eventRepo.findOne({ where: {} })) ?? eventRepo.create();
  eventRepo.merge(event, {
    ...cfg,
    revealAt: new Date(cfg.revealAt),
    wishlistCutoffAt: new Date(cfg.wishlistCutoffAt),
  });
  await eventRepo.save(event);
  console.log('event_config: saved');

  const report = (name: string, r: { created: number; updated: number }) =>
    console.log(`${name}: ${r.created} created, ${r.updated} updated`);

  report('announcements', await upsertBy(ds, Announcement, 'title', readJson('announcements.json')));
  report('elf_tips', await upsertBy(ds, ElfTip, 'screenKey', readJson('elf_tips.json')));
  report('profile_questions', await upsertBy(ds, ProfileQuestion, 'questionText', readJson('profile_questions.json')));
  report('badges', await upsertBy(ds, Badge, 'name', readJson('badges.json')));
  report('trivia_questions', await upsertBy(ds, TriviaQuestion, 'questionText', readJson('trivia.json')));
  report('mission_templates', await upsertBy(ds, MissionTemplate, 'title', readJson('missions.json')));

  await ds.destroy();
}

run().catch((err) => {
  console.error('Content seed failed:', err);
  process.exit(1);
});
