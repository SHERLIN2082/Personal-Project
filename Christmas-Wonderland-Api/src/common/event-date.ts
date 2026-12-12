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
