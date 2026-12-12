import 'dotenv/config';
import * as fs from 'fs';
import * as path from 'path';
import mongoose, { Model } from 'mongoose';
import { Counter, CounterSchema } from '../database/counter.schema';
import { allocateIds } from '../database/database.service';
import { ALL_MODEL_DEFINITIONS } from '../entities';
import { Announcement } from '../entities/announcement.entity';
import { Badge } from '../entities/badge.entity';
import { ElfTip } from '../entities/elf-tip.entity';
import { EventConfig } from '../entities/event-config.entity';
import { MissionTemplate } from '../entities/mission-template.entity';
import { ProfileQuestion } from '../entities/profile-question.entity';
import { TriviaQuestion } from '../entities/trivia-question.entity';

/**
 * Loads the event content (event config, announcements, elf tips, quiz,
 * trivia, missions, badges) from seed/*.json. Idempotent: documents are matched
 * on a natural key and updated in place, so it is safe to re-run after
 * editing the JSON.
 */
function readJson<T>(file: string): T {
  const full = path.resolve(process.cwd(), 'seed', file);
  return JSON.parse(fs.readFileSync(full, 'utf-8')) as T;
}

async function upsertBy<T>(
  model: Model<any>,
  sequenceName: string,
  key: keyof T & string,
  rows: Partial<T>[],
): Promise<{ created: number; updated: number }> {
  let created = 0;
  let updated = 0;
  for (const row of rows) {
    const existing = await model.findOne({ [key]: row[key] }).exec();
    if (existing) {
      Object.assign(existing, row);
      await existing.save();
      updated++;
    } else {
      const id = await allocateIds(mongoose.connection, sequenceName, 1);
      await model.create({ id, ...row });
      created++;
    }
  }
  return { created, updated };
}

async function run() {
  const uri = process.env.MONGODB_URI || process.env.DATABASE_URL;
  if (!uri) {
    throw new Error('MONGODB_URI or DATABASE_URL must be set');
  }
  await mongoose.connect(uri);

  mongoose.model(Counter.name, CounterSchema);
  for (const def of ALL_MODEL_DEFINITIONS) {
    const m = mongoose.model(def.name, def.schema);
    await m.syncIndexes();
  }

  // Event config is a single document.
  const cfg = readJson<
    Omit<EventConfig, 'id' | 'revealAt' | 'wishlistCutoffAt'> & {
      revealAt: string;
      wishlistCutoffAt: string;
    }
  >('event_config.json');
  const EventModel = mongoose.model(EventConfig.name);
  const existingEvent = await EventModel.findOne().exec();
  const eventPayload = {
    ...cfg,
    revealAt: new Date(cfg.revealAt),
    wishlistCutoffAt: new Date(cfg.wishlistCutoffAt),
  };
  if (existingEvent) {
    Object.assign(existingEvent, eventPayload);
    await existingEvent.save();
  } else {
    const id = await allocateIds(mongoose.connection, 'event_config', 1);
    await EventModel.create({ id, ...eventPayload });
  }
  console.log('event_config: saved');

  const report = (name: string, r: { created: number; updated: number }) =>
    console.log(`${name}: ${r.created} created, ${r.updated} updated`);

  report(
    'announcements',
    await upsertBy<Announcement>(mongoose.model(Announcement.name), 'announcements', 'title', readJson('announcements.json')),
  );
  report(
    'elf_tips',
    await upsertBy<ElfTip>(mongoose.model(ElfTip.name), 'elf_tips', 'screenKey', readJson('elf_tips.json')),
  );
  report(
    'profile_questions',
    await upsertBy<ProfileQuestion>(mongoose.model(ProfileQuestion.name), 'profile_questions', 'questionText', readJson('profile_questions.json')),
  );
  report(
    'badges',
    await upsertBy<Badge>(mongoose.model(Badge.name), 'badges', 'name', readJson('badges.json')),
  );
  report(
    'trivia_questions',
    await upsertBy<TriviaQuestion>(mongoose.model(TriviaQuestion.name), 'trivia_questions', 'questionText', readJson('trivia.json')),
  );
  report(
    'mission_templates',
    await upsertBy<MissionTemplate>(mongoose.model(MissionTemplate.name), 'mission_templates', 'title', readJson('missions.json')),
  );

  await mongoose.disconnect();
}

run().catch((err) => {
  console.error('Content seed failed:', err);
  process.exit(1);
});
