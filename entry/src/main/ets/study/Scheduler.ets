import { dayIntOfMs, epochDayOfMs, localMidnightMs } from './DateUtil';

export const AGAIN: number = 1;
export const HARD: number = 2;
export const GOOD: number = 3;

export interface CalcResult {
  dueDays: number;
  stability: number;
  difficulty: number;
  lapses: number;
}

export function calcSchedule(
  reps: number,
  lapses: number,
  stability: number,
  difficulty: number,
  rating: number
): CalcResult {
  if (reps <= 0) {
    if (rating === AGAIN) {
      return { dueDays: 1, stability: 1.0, difficulty: 6.0, lapses: lapses + 1 };
    }
    if (rating === HARD) {
      return { dueDays: 1, stability: 1.0, difficulty: 5.2, lapses: lapses };
    }
    return { dueDays: 3, stability: 3.0, difficulty: 4.85, lapses: lapses };
  }
  const s = Number.isFinite(stability) && stability > 0 ? Math.max(1.0, stability) : 1.0;
  const d = Number.isFinite(difficulty) && difficulty > 0 ? Math.min(10.0, Math.max(1.0, difficulty)) : 5.0;
  if (rating === AGAIN) {
    return {
      dueDays: 1,
      stability: Math.max(1.0, s * 0.25),
      difficulty: Math.min(10.0, d + 1.0),
      lapses: lapses + 1,
    };
  }
  if (rating === HARD) {
    const ns = Math.min(365.0, Math.max(s + 0.5, s * 1.2));
    return {
      dueDays: Math.max(1, Math.round(ns)),
      stability: ns,
      difficulty: Math.min(10.0, d + 0.2),
      lapses: lapses,
    };
  }
  const multiplier = Math.min(2.8, Math.max(1.8, 2.6 - 0.15 * (d - 3.0)));
  const ns = Math.min(365.0, Math.max(s + 1.0, s * multiplier));
  return {
    dueDays: Math.max(1, Math.round(ns)),
    stability: ns,
    difficulty: Math.max(1.0, d - 0.15),
    lapses: lapses,
  };
}

export function dueAtFor(now: number, dueDays: number): number {
  const today = epochDayOfMs(now);
  return localMidnightMs(today + dueDays);
}

export function startOfToday(now: number): number {
  return localMidnightMs(epochDayOfMs(now));
}

export function todayEpochDay(now: number): number {
  return epochDayOfMs(now);
}

export function dayInt(now: number): number {
  return dayIntOfMs(now);
}

export function dueDaysPreview(
  reps: number,
  lapses: number,
  stability: number,
  difficulty: number,
  rating: number
): number {
  return calcSchedule(reps, lapses, stability, difficulty, rating).dueDays;
}
