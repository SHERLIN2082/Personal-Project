import 'dotenv/config';
import * as fs from 'fs';
import * as path from 'path';
import mongoose from 'mongoose';
import { Counter, CounterSchema } from '../database/counter.schema';
import { allocateIds } from '../database/database.service';
import {
  Participant,
  ParticipantCategory,
  ParticipantRole,
  ParticipantSchema,
} from '../entities/participant.entity';

/**
 * Imports participants from seed/participants.json:
 *   [{ "name", "email", "category": "Employee"|"Consultant"|"Intern", "empId" }]
 * Matches on lower-cased email and updates in place, so it is safe to re-run.
 * Never deletes anyone, and never demotes an existing admin.
 * Rows without an email are added too (they can be drawn but can't sign in)
 * and matched on empId, or on name + category when there is no empId.
 * Skips (and reports) emails outside ALLOWED_EMAIL_DOMAIN and emails
 * already seen earlier in the file.
 */
interface Row {
  name: string;
  email?: string | null;
  category: string;
  empId?: string | null;
}

async function run() {
  const file = path.resolve(process.cwd(), 'seed', 'participants.json');
  const rows = JSON.parse(fs.readFileSync(file, 'utf-8')) as Row[];
  const domain = (process.env.ALLOWED_EMAIL_DOMAIN ?? '').trim().toLowerCase();
  const adminEmails = new Set(
    (process.env.ADMIN_EMAILS ?? '').split(',').map((e) => e.trim().toLowerCase()).filter(Boolean),
  );
  const categories = new Set<string>(Object.values(ParticipantCategory));

  const uri = process.env.MONGODB_URI || process.env.DATABASE_URL;
  if (!uri) {
    throw new Error('MONGODB_URI or DATABASE_URL must be set');
  }
  await mongoose.connect(uri);

  mongoose.model(Counter.name, CounterSchema);
  const ParticipantModel = mongoose.model(Participant.name, ParticipantSchema);
  await ParticipantModel.syncIndexes();

  const seen = new Map<string, string>();
  const skipped: string[] = [];
  const noEmail: string[] = [];
  let created = 0;
  let updated = 0;

  for (const r of rows) {
    const name = (r.name ?? '').trim();
    const email = (r.email ?? '').trim().toLowerCase();
    const label = `${name || '(no name)'} <${email || 'no email'}>`;
    if (!name) {
      skipped.push(`${label}: missing name`);
      continue;
    }
    if (email && !email.includes('@')) {
      skipped.push(`${label}: invalid email`);
      continue;
    }
    if (email && domain && !email.endsWith(`@${domain}`)) {
      skipped.push(`${label}: not an @${domain} address, so they could never sign in`);
      continue;
    }
    if (email && seen.has(email)) {
      skipped.push(`${label}: same email as ${seen.get(email)}`);
      continue;
    }
    if (!categories.has(r.category)) {
      skipped.push(`${label}: unknown category "${r.category}"`);
      continue;
    }
    if (email) seen.set(email, name);

    const empId = r.empId ?? null;
    const existing = email
      ? await ParticipantModel.findOne({ email }).exec()
      : await ParticipantModel.findOne(
          empId
            ? { empId, email: null }
            : { name, category: r.category as ParticipantCategory, email: null },
        ).exec();
    if (!email) noEmail.push(name);
    const role =
      (email && adminEmails.has(email)) || existing?.role === ParticipantRole.ADMIN
        ? ParticipantRole.ADMIN
        : ParticipantRole.USER;
    if (existing) {
      existing.name = name;
      existing.category = r.category as ParticipantCategory;
      existing.empId = empId;
      existing.role = role;
      await existing.save();
      updated++;
    } else {
      const id = await allocateIds(mongoose.connection, 'participants', 1);
      await ParticipantModel.create({
        id,
        name,
        email: email || null,
        category: r.category as ParticipantCategory,
        empId,
        role,
      });
      created++;
    }
  }

  const total = await ParticipantModel.countDocuments().exec();
  console.log(`participants: ${created} created, ${updated} updated, ${skipped.length} skipped (collection now has ${total})`);
  for (const s of skipped) console.log(`  skipped: ${s}`);
  if (noEmail.length) {
    console.log(`  added without email (can be drawn, can't sign in): ${noEmail.join(', ')}`);
  }
  await mongoose.disconnect();
}

run().catch((err) => {
  console.error('Participant import failed:', err);
  process.exit(1);
});
