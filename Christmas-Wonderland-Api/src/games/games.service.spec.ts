import { localDate } from '../common/event-date';
import { adventDoors, adventReason } from './games.service';

describe('localDate', () => {
  it('uses the event timezone to decide the calendar day', () => {
    // 20:00 UTC on 10 Dec is already 11 Dec in India (UTC+5:30).
    const at = new Date('2026-12-10T20:00:00.000Z');
    expect(localDate(at, 'UTC').iso).toBe('2026-12-10');
    expect(localDate(at, 'Asia/Kolkata')).toEqual({ year: 2026, month: 12, day: 11, iso: '2026-12-11' });
  });

  it('falls back to UTC for an unknown timezone', () => {
    expect(localDate(new Date('2026-12-10T20:00:00.000Z'), 'Not/AZone').iso).toBe('2026-12-10');
  });
});

describe('adventDoors', () => {
  const dec = (day: number) => ({ year: 2026, month: 12, day, iso: `2026-12-${day}` });

  it('marks opened, today, missed and locked doors in December', () => {
    const doors = adventDoors(dec(11), new Map([[3, 15]]));
    expect(doors).toHaveLength(24);
    expect(doors[2]).toEqual({ day: 3, state: 'opened', points: 15 });
    expect(doors[9].state).toBe('missed');
    expect(doors[10].state).toBe('today');
    expect(doors[11].state).toBe('locked');
  });

  it('does not offer a door to open once today is already opened', () => {
    const doors = adventDoors(dec(11), new Map([[11, 20]]));
    expect(doors.some((d) => d.state === 'today')).toBe(false);
    expect(doors[10].state).toBe('opened');
  });

  it('keeps every door locked before December and missed after Christmas', () => {
    expect(adventDoors({ year: 2026, month: 11, day: 20, iso: '' }, new Map()).every((d) => d.state === 'locked')).toBe(true);
    const after = adventDoors(dec(28), new Map([[1, 5]]));
    expect(after[0].state).toBe('opened');
    expect(after.slice(1).every((d) => d.state === 'missed')).toBe(true);
  });

  it('builds per-year reasons', () => {
    expect(adventReason(2026, 7)).toBe('ADVENT_2026_7');
  });
});
