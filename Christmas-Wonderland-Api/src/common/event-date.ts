import { EntityManager } from 'typeorm';
import { Participant } from '../entities/participant.entity';

export interface LocalDate {
  year: number;
  month: number; // 1-12
  day: number;
  iso: string; // YYYY-MM-DD
}

/**
 * Calendar date of `at` in the event's timezone (falls back to UTC for an
 * unknown zone), so "today" flips at local midnight for everyone.
 */
export function localDate(at: Date, timeZone = 'UTC'): LocalDate {
  let iso: string;
  try {
    iso = new Intl.DateTimeFormat('en-CA', {
      timeZone,
      year: 'numeric',
      month: '2-digit',
      day: '2-digit',
    }).format(at);
  } catch {
    iso = at.toISOString().slice(0, 10);
  }
  const [year, month, day] = iso.split('-').map(Number);
  return { year, month, day, iso };
}

/**
 * Serialises point-awarding work per participant (SELECT … FOR UPDATE on
 * their row), so double-taps can't claim the same reward twice.
 */
export async function lockParticipant(
  manager: EntityManager,
  participantId: number,
): Promise<void> {
  await manager
    .createQueryBuilder(Participant, 'p')
    .setLock('pessimistic_write')
    .where('p.id = :id', { id: participantId })
    .getOne();
}
