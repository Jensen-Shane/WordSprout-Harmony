export const DAY_MS: number = 24 * 60 * 60 * 1000;

const WEEKDAYS: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];

export function pad2(value: number): string {
  return value < 10 ? `0${value}` : `${value}`;
}

/** 本地日期对应的 epoch day（1970-01-01 为 0）。 */
export function epochDayOfMs(ms: number): number {
  const d = new Date(ms);
  return Math.floor(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) / DAY_MS);
}

/** 本地日期格式化用的 UTC 零点时间戳（避免夏令时/时区影响日期运算）。 */
export function utcMsOfEpochDay(epochDay: number): number {
  return epochDay * DAY_MS;
}

export function localMidnightMs(epochDay: number): number {
  const d = new Date(utcMsOfEpochDay(epochDay));
  return new Date(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate()).getTime();
}

export function yearOfEpochDay(epochDay: number): number {
  return new Date(utcMsOfEpochDay(epochDay)).getUTCFullYear();
}

export function monthOfEpochDay(epochDay: number): number {
  return new Date(utcMsOfEpochDay(epochDay)).getUTCMonth() + 1;
}

export function dayOfMonthOfEpochDay(epochDay: number): number {
  return new Date(utcMsOfEpochDay(epochDay)).getUTCDate();
}

export function weekdayOfEpochDay(epochDay: number): number {
  return new Date(utcMsOfEpochDay(epochDay)).getUTCDay();
}

export function weekdayLabel(epochDay: number): string {
  return WEEKDAYS[weekdayOfEpochDay(epochDay)];
}

export function formatEpochDay(epochDay: number): string {
  return `${yearOfEpochDay(epochDay)}-${pad2(monthOfEpochDay(epochDay))}-${pad2(dayOfMonthOfEpochDay(epochDay))}`;
}

export function formatEpochDayShort(epochDay: number): string {
  return `${monthOfEpochDay(epochDay)}月${dayOfMonthOfEpochDay(epochDay)}日`;
}

export function formatEpochDayWithWeek(epochDay: number): string {
  return `${formatEpochDayShort(epochDay)} ${weekdayLabel(epochDay)}`;
}

export function formatTimestamp(ms: number): string {
  const d = new Date(ms);
  return `${d.getFullYear()}-${pad2(d.getMonth() + 1)}-${pad2(d.getDate())} ${pad2(d.getHours())}:${pad2(d.getMinutes())}`;
}

export function formatClock(hour: number, minute: number): string {
  return `${pad2(hour)}:${pad2(minute)}`;
}

export function dayIntOfMs(ms: number): number {
  const d = new Date(ms);
  return d.getFullYear() * 10000 + (d.getMonth() + 1) * 100 + d.getDate();
}

/** 解析 YYYYMMDD 形式的 day 整数。 */
export function partsOfDayInt(day: number): number[] {
  const y = Math.floor(day / 10000);
  const m = Math.floor((day % 10000) / 100);
  const d = day % 100;
  return [y, m, d];
}
