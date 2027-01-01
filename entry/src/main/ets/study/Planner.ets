import { BookPlan, LockedTask, NewTask, PlanEntry, TodayPlan } from '../model/Models';
import { todayEpochDay } from './Scheduler';
import { localMidnightMs } from './DateUtil';

export interface PlanChunk {
  listId: number;
  listOrd: number;
  unit: string | null;
  listTitle: string;
  start: number;
  end: number;
  label: string | null;
  entries: PlanEntry[];
}

export function normalizeDailyLists(value: number): number {
  if (value <= 0.5) {
    return 0.5;
  }
  if (value >= 1.5) {
    return 2.0;
  }
  return 1.0;
}

export function dailyListsLabel(value: number): string {
  if (value <= 0.5) {
    return '0.5 个 List';
  }
  if (value >= 1.5) {
    return '2 个 List';
  }
  return '1 个 List';
}

export function capacityOf(dailyLists: number): number {
  if (dailyLists <= 0.5) {
    return 1;
  }
  if (dailyLists >= 2.0) {
    return 2;
  }
  return 1;
}

function ceilDiv(a: number, b: number): number {
  if (a <= 0) {
    return 0;
  }
  return Math.floor((a + b - 1) / b);
}

export function chunkTitle(chunk: PlanChunk): string {
  if (chunk.label !== null && chunk.label.length > 0) {
    return `${chunk.listTitle} · ${chunk.label}`;
  }
  return chunk.listTitle;
}

export function buildChunks(entries: PlanEntry[], dailyLists: number): PlanChunk[] {
  if (entries.length === 0) {
    return [];
  }
  const grouped = new Map<number, PlanEntry[]>();
  const order: number[] = [];
  for (const entry of entries) {
    let list = grouped.get(entry.listId);
    if (list === undefined) {
      list = [];
      grouped.set(entry.listId, list);
      order.push(entry.listId);
    }
    list.push(entry);
  }
  const halfMode = dailyLists <= 0.5;
  const chunks: PlanChunk[] = [];
  for (const listId of order) {
    const listEntries = grouped.get(listId);
    if (listEntries === undefined || listEntries.length === 0) {
      continue;
    }
    const first = listEntries[0];
    if (!halfMode || listEntries.length === 1) {
      chunks.push({
        listId: first.listId,
        listOrd: first.listOrd,
        unit: first.listUnit,
        listTitle: first.listTitle,
        start: 0,
        end: listEntries.length,
        label: null,
        entries: listEntries.slice(0, listEntries.length),
      });
    } else {
      const mid = Math.floor((listEntries.length + 1) / 2);
      chunks.push({
        listId: first.listId,
        listOrd: first.listOrd,
        unit: first.listUnit,
        listTitle: first.listTitle,
        start: 0,
        end: mid,
        label: '前半',
        entries: listEntries.slice(0, mid),
      });
      chunks.push({
        listId: first.listId,
        listOrd: first.listOrd,
        unit: first.listUnit,
        listTitle: first.listTitle,
        start: mid,
        end: listEntries.length,
        label: '后半',
        entries: listEntries.slice(mid, listEntries.length),
      });
    }
  }
  return chunks;
}

export function buildTodayPlan(
  bookId: number | null,
  bookTitle: string | null,
  entries: PlanEntry[],
  plan: BookPlan,
  dueCount: number,
  now: number
): TodayPlan {
  const today = todayEpochDay(now);
  const startOfToday = localMidnightMs(today);
  if (bookId === null || entries.length === 0) {
    return {
      activeBookId: bookId,
      activeBookTitle: bookTitle,
      dailyLists: plan.dailyLists,
      targetEpochDay: plan.targetEpochDay,
      newTask: null,
      lockedNext: null,
      bookFinished: false,
      newDoneToday: 0,
      dueCount: dueCount,
      estimatedFinishEpochDay: null,
      todayEpochDay: today,
    };
  }

  const dailyLists = normalizeDailyLists(plan.dailyLists);
  const capacity = capacityOf(dailyLists);
  const chunks = buildChunks(entries, dailyLists);

  let touchedToday = 0;
  for (const chunk of chunks) {
    let touched = false;
    for (const e of chunk.entries) {
      if (e.firstStudiedAt !== null && e.firstStudiedAt >= startOfToday) {
        touched = true;
        break;
      }
    }
    if (touched) {
      touchedToday++;
    }
  }

  let newDoneToday = 0;
  for (const e of entries) {
    if (e.firstStudiedAt !== null && e.firstStudiedAt >= startOfToday) {
      newDoneToday++;
    }
  }

  let currentIndex = -1;
  for (let i = 0; i < chunks.length; i++) {
    for (const e of chunks[i].entries) {
      if (e.state === 0) {
        currentIndex = i;
        break;
      }
    }
    if (currentIndex >= 0) {
      break;
    }
  }

  if (currentIndex < 0) {
    return {
      activeBookId: bookId,
      activeBookTitle: bookTitle,
      dailyLists: dailyLists,
      targetEpochDay: plan.targetEpochDay,
      newTask: null,
      lockedNext: null,
      bookFinished: true,
      newDoneToday: newDoneToday,
      dueCount: dueCount,
      estimatedFinishEpochDay: null,
      todayEpochDay: today,
    };
  }

  const current = chunks[currentIndex];
  let remaining = 0;
  for (const e of current.entries) {
    if (e.state === 0) {
      remaining++;
    }
  }
  const learned = current.entries.length - remaining;
  let currentTouchedToday = false;
  for (const e of current.entries) {
    if (e.firstStudiedAt !== null && e.firstStudiedAt >= startOfToday) {
      currentTouchedToday = true;
      break;
    }
  }
  const lockedForToday = learned === 0 && !currentTouchedToday && touchedToday >= capacity;
  const nextChunk: PlanChunk | null = currentIndex + 1 < chunks.length ? chunks[currentIndex + 1] : null;

  let newTask: NewTask | null = null;
  let lockedNext: LockedTask | null = null;
  if (lockedForToday) {
    lockedNext = {
      listTitle: current.listTitle,
      unit: current.unit,
      chunkLabel: current.label,
      remainingCount: remaining,
      totalCount: current.entries.length,
    };
  } else {
    const afterTouched = touchedToday + (currentTouchedToday ? 0 : 1);
    const extra = Math.max(0, capacity - afterTouched);
    newTask = {
      bookId: bookId,
      listId: current.listId,
      listTitle: current.listTitle,
      unit: current.unit,
      chunkLabel: current.label,
      totalCount: current.entries.length,
      remainingCount: remaining,
      learnedCount: learned,
      extraUnlockAfterCurrent: nextChunk !== null ? extra : 0,
      nextChunkTitle: nextChunk !== null ? chunkTitle(nextChunk) : null,
    };
  }

  let remainingChunks = 0;
  for (const chunk of chunks) {
    for (const e of chunk.entries) {
      if (e.state === 0) {
        remainingChunks++;
        break;
      }
    }
  }
  const todaySlots = Math.max(0, capacity - touchedToday);
  let remainingAfterToday = 0;
  if (remainingChunks > 0) {
    if (lockedForToday) {
      remainingAfterToday = remainingChunks;
    } else if (todaySlots <= 0) {
      remainingAfterToday = Math.max(0, remainingChunks - 1);
    } else {
      remainingAfterToday = Math.max(0, remainingChunks - Math.min(remainingChunks, todaySlots));
    }
  }
  const estimatedFinish = remainingChunks <= 0 ? null : today + ceilDiv(remainingAfterToday, capacity);

  return {
    activeBookId: bookId,
    activeBookTitle: bookTitle,
    dailyLists: dailyLists,
    targetEpochDay: plan.targetEpochDay,
    newTask: newTask,
    lockedNext: lockedNext,
    bookFinished: false,
    newDoneToday: newDoneToday,
    dueCount: dueCount,
    estimatedFinishEpochDay: estimatedFinish,
    todayEpochDay: today,
  };
}
