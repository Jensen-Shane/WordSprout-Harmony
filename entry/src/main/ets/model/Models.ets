export interface ImportIssue {
  code: string;
  where: string;
  message: string;
}

export interface ParsedEntry {
  no: string;
  word: string;
  phonetic: string | null;
  meaning: string;
  derivative: boolean;
  parentNo: string | null;
}

export interface ParsedList {
  unit: string | null;
  title: string;
  entries: ParsedEntry[];
}

export interface ParsedBook {
  title: string;
  author: string | null;
  source: string | null;
  lists: ParsedList[];
  entryCount: number;
  mainCount: number;
  derivativeCount: number;
}

export interface ParseOutcome {
  ok: boolean;
  book: ParsedBook | null;
  errors: ImportIssue[];
  warnings: ImportIssue[];
}

export interface BookSummary {
  id: number;
  title: string;
  author: string | null;
  source: string | null;
  importedAt: number;
  listCount: number;
  entryCount: number;
  learnedCount: number;
}

export interface ListSummary {
  id: number;
  ord: number;
  unit: string | null;
  title: string;
  entryCount: number;
  learnedCount: number;
}

export interface EntryDetail {
  id: number;
  ord: number;
  no: string;
  word: string;
  phonetic: string | null;
  meaning: string;
  derivative: boolean;
  parentNo: string | null;
  starred: boolean;
}

export interface NotebookEntry {
  id: number;
  word: string;
  phonetic: string | null;
  meaning: string;
  derivative: boolean;
  bookTitle: string;
  listTitle: string;
  unit: string | null;
  starred: boolean;
  autoAdded: boolean;
}

export interface BookPlan {
  dailyLists: number;
  targetEpochDay: number | null;
}

export interface RatingOutcome {
  dueAt: number;
  reps: number;
  lapses: number;
  stability: number;
  difficulty: number;
  starred: boolean;
  notebook: boolean;
}

export interface DailyStat {
  day: number;
  total: number;
  newCount: number;
  reviewCount: number;
  again: number;
  hard: number;
  good: number;
}

export interface StatsSnapshot {
  totalEntries: number;
  learnedCount: number;
  totalReviews: number;
  totalNew: number;
  totalReviewPhase: number;
  totalAgain: number;
  totalHard: number;
  totalGood: number;
  notebookCount: number;
  daily: DailyStat[];
  dueTimestamps: number[];
}

export interface BackupPreview {
  bookCount: number;
  listCount: number;
  entryCount: number;
  logCount: number;
  exportedAt: number | null;
  activeBookId: number | null;
  reviewMode: string | null;
}

export interface PendingBackup {
  json: string;
  preview: BackupPreview;
}

export interface PlanEntry {
  listId: number;
  listOrd: number;
  listUnit: string | null;
  listTitle: string;
  entryId: number;
  ord: number;
  no: string;
  word: string;
  phonetic: string | null;
  meaning: string;
  derivative: boolean;
  parentNo: string | null;
  state: number;
  reps: number;
  lapses: number;
  stability: number;
  difficulty: number;
  dueAt: number | null;
  starred: boolean;
  notebook: boolean;
  firstStudiedAt: number | null;
}

export interface StudyItem {
  entryId: number;
  bookId: number;
  bookTitle: string;
  listId: number;
  listTitle: string;
  unit: string | null;
  no: string;
  ord: number;
  word: string;
  phonetic: string | null;
  meaning: string;
  derivative: boolean;
  parentNo: string | null;
  starred: boolean;
  state: number;
  reps: number;
  lapses: number;
  stability: number;
  difficulty: number;
  dueAt: number | null;
}

export interface LockedTask {
  listTitle: string;
  unit: string | null;
  chunkLabel: string | null;
  remainingCount: number;
  totalCount: number;
}

export interface NewTask {
  bookId: number;
  listId: number;
  listTitle: string;
  unit: string | null;
  chunkLabel: string | null;
  totalCount: number;
  remainingCount: number;
  learnedCount: number;
  extraUnlockAfterCurrent: number;
  nextChunkTitle: string | null;
}

export interface TodayPlan {
  activeBookId: number | null;
  activeBookTitle: string | null;
  dailyLists: number;
  targetEpochDay: number | null;
  newTask: NewTask | null;
  lockedNext: LockedTask | null;
  bookFinished: boolean;
  newDoneToday: number;
  dueCount: number;
  estimatedFinishEpochDay: number | null;
  todayEpochDay: number;
}

export interface StudyCard {
  item: StudyItem;
  options: string[];
  answerIndex: number;
}

export interface CardAnswer {
  rating: number;
  chosenIndex: number;
  hasChosenIndex: boolean;
  input: string;
}

export interface StudySession {
  kind: string; // NEW / REVIEW
  mode: string; // FLIP / CHOICE / SPELL
  title: string;
  subtitle: string;
  cards: StudyCard[];
  index: number;
  revealed: boolean;
  answers: Map<number, CardAnswer>;
  pending: boolean;
  finished: boolean;
}

export interface StudyModeOption {
  value: string;
  label: string;
}

export const MODE_FLIP: string = 'FLIP';
export const MODE_CHOICE: string = 'CHOICE';
export const MODE_SPELL: string = 'SPELL';

export const KIND_NEW: string = 'NEW';
export const KIND_REVIEW: string = 'REVIEW';

export function modeLabel(mode: string): string {
  if (mode === MODE_CHOICE) {
    return '选择';
  }
  if (mode === MODE_SPELL) {
    return '拼写';
  }
  return '翻卡';
}

export function chunkTitle(label: string | null, listTitle: string): string {
  if (label !== null && label.length > 0) {
    return `${listTitle} · ${label}`;
  }
  return listTitle;
}
