import { BackupPreview } from '../model/Models';

export const BACKUP_FORMAT: string = 'wordsprout-backup';
export const BACKUP_SCHEMA_VERSION: number = 1;
const MAX_BOOKS: number = 200;
const MAX_LISTS: number = 10000;
const MAX_ENTRIES: number = 200000;
const MAX_LOGS: number = 500000;

export interface BackupProgressData {
  state: number;
  dueAt: number | null;
  stability: number;
  difficulty: number;
  reps: number;
  lapses: number;
  lastReviewAt: number | null;
  lastRating: number | null;
  starred: boolean;
  notebook: boolean;
  firstStudiedAt: number | null;
  notebookAt: number | null;
}

export interface BackupEntryData {
  id: number;
  ord: number;
  seqLabel: string;
  word: string;
  phonetic: string | null;
  meaning: string;
  isDerivative: boolean;
  parentSeq: string | null;
  progress?: BackupProgressData;
}

export interface BackupListData {
  id: number;
  ord: number;
  unit: string | null;
  title: string;
  entries: BackupEntryData[];
}

export interface BackupPlanData {
  dailyLists: number;
  targetDate: number | null;
}

export interface BackupBookData {
  id: number;
  title: string;
  author: string | null;
  source: string | null;
  importedAt: number;
  lists: BackupListData[];
  plan?: BackupPlanData;
}

export interface BackupLogData {
  id: number;
  entryId: number;
  bookId: number;
  word: string;
  ts: number;
  day: number;
  rating: number;
  mode: string;
  phase: string;
}

export interface ParsedBackup {
  preview: BackupPreview;
  books: BackupBookData[];
  logs: BackupLogData[];
  activeBookId: number | null;
  reviewMode: string | null;
}

function hasField(obj: Record<string, Object>, key: string): boolean {
  return Object.keys(obj).indexOf(key) >= 0;
}

function fieldOf(obj: Record<string, Object>, key: string): Object | null {
  if (!hasField(obj, key)) {
    return null;
  }
  const v = obj[key];
  if (v === undefined || v === null) {
    return null;
  }
  return v;
}

function asRecord(value: Object | null): Record<string, Object> | null {
  if (value === null || value === undefined) {
    return null;
  }
  if (typeof value !== 'object' || Array.isArray(value)) {
    return null;
  }
  return value as Record<string, Object>;
}

function asArray(value: Object | null): Object[] | null {
  if (value === null || value === undefined) {
    return null;
  }
  if (!Array.isArray(value)) {
    return null;
  }
  return value as Object[];
}

function isIntegerNumber(v: Object | null): boolean {
  if (v === null || typeof v !== 'number') {
    return false;
  }
  const n = v as number;
  return Number.isFinite(n) && Math.floor(n) === n;
}

function reqLong(obj: Record<string, Object>, key: string, path: string): number {
  const v = fieldOf(obj, key);
  if (!isIntegerNumber(v)) {
    throw new Error(`备份文件损坏：${path} 缺失或不是数字`);
  }
  return v as number;
}

function reqInt(obj: Record<string, Object>, key: string, path: string): number {
  const v = fieldOf(obj, key);
  if (!isIntegerNumber(v)) {
    throw new Error(`备份文件损坏：${path} 缺失或不是整数`);
  }
  const n = v as number;
  if (n < -2147483648 || n > 2147483647) {
    throw new Error(`备份文件损坏：${path} 缺失或不是整数`);
  }
  return n;
}

function reqDouble(obj: Record<string, Object>, key: string, path: string): number {
  const v = fieldOf(obj, key);
  if (v === null || typeof v !== 'number') {
    throw new Error(`备份文件损坏：${path} 缺失或不是数字`);
  }
  const n = v as number;
  if (!Number.isFinite(n)) {
    throw new Error(`备份文件损坏：${path} 缺失或不是数字`);
  }
  return n;
}

function reqString(obj: Record<string, Object>, key: string, path: string): string {
  const v = fieldOf(obj, key);
  if (v === null || typeof v !== 'string') {
    throw new Error(`备份文件损坏：${path} 缺失或不是文本`);
  }
  return v as string;
}

function optNullableString(obj: Record<string, Object>, key: string): string | null {
  const v = fieldOf(obj, key);
  if (v === null) {
    return null;
  }
  if (typeof v !== 'string') {
    throw new Error(`备份文件损坏：${key} 不是文本`);
  }
  return v as string;
}

function optNullableLong(obj: Record<string, Object>, key: string): number | null {
  const v = fieldOf(obj, key);
  if (v === null) {
    return null;
  }
  if (!isIntegerNumber(v)) {
    throw new Error(`备份文件损坏：${key} 不是数字`);
  }
  return v as number;
}

function optNullableInt(obj: Record<string, Object>, key: string): number | null {
  const v = fieldOf(obj, key);
  if (v === null) {
    return null;
  }
  if (!isIntegerNumber(v)) {
    throw new Error(`备份文件损坏：${key} 不是整数`);
  }
  return v as number;
}

function optInt(obj: Record<string, Object>, key: string, def: number): number {
  const v = fieldOf(obj, key);
  if (!isIntegerNumber(v)) {
    return def;
  }
  return v as number;
}

function optDouble(obj: Record<string, Object>, key: string, def: number): number {
  const v = fieldOf(obj, key);
  if (v === null || typeof v !== 'number') {
    return def;
  }
  const n = v as number;
  return Number.isFinite(n) ? n : def;
}

function optBoolean(obj: Record<string, Object>, key: string, def: boolean): boolean {
  const v = fieldOf(obj, key);
  if (v === null || typeof v !== 'boolean') {
    return def;
  }
  return v as boolean;
}

function optString(obj: Record<string, Object>, key: string, def: string): string {
  const v = fieldOf(obj, key);
  if (v === null || typeof v !== 'string') {
    return def;
  }
  return v as string;
}

function normalizePlanDaily(value: number): number {
  if (value <= 0.5) {
    return 0.5;
  }
  if (value >= 1.5) {
    return 2.0;
  }
  return 1.0;
}

interface ExportPrefsData {
  activeBookId: number | null;
  reviewMode: string;
}

interface ExportRootData {
  format: string;
  schemaVersion: number;
  exportedAt: number;
  books: BackupBookData[];
  reviewLog: BackupLogData[];
  prefs: ExportPrefsData;
}

export class BackupCodec {
  static exportJson(
    books: BackupBookData[],
    logs: BackupLogData[],
    activeBookId: number,
    reviewMode: string
  ): string {
    const prefs: ExportPrefsData = {
      activeBookId: activeBookId > 0 ? activeBookId : null,
      reviewMode: reviewMode,
    };
    const root: ExportRootData = {
      format: BACKUP_FORMAT,
      schemaVersion: BACKUP_SCHEMA_VERSION,
      exportedAt: Date.now(),
      books: books,
      reviewLog: logs,
      prefs: prefs,
    };
    return JSON.stringify(root);
  }

  static preview(json: string): BackupPreview {
    return BackupCodec.parse(json).preview;
  }

  static parse(json: string): ParsedBackup {
    let parsedRoot: Object | null = null;
    try {
      parsedRoot = JSON.parse(json) as Object | null;
    } catch (e) {
      throw new Error('不是有效的 JSON 文件');
    }
    const root = asRecord(parsedRoot);
    if (root === null) {
      throw new Error('不是有效的 JSON 文件');
    }
    const format = fieldOf(root, 'format');
    if (typeof format !== 'string' || (format as string) !== BACKUP_FORMAT) {
      throw new Error('不是词芽备份文件（format 不匹配）');
    }
    const schemaRaw = fieldOf(root, 'schemaVersion');
    let schema = -1;
    if (isIntegerNumber(schemaRaw)) {
      schema = schemaRaw as number;
    }
    if (schema !== BACKUP_SCHEMA_VERSION) {
      throw new Error(`备份版本不支持（schemaVersion=${schema}）`);
    }
    let exportedAt: number | null = null;
    if (hasField(root, 'exportedAt') && fieldOf(root, 'exportedAt') !== null) {
      const v = fieldOf(root, 'exportedAt');
      if (!isIntegerNumber(v)) {
        throw new Error('备份文件损坏：exportedAt 不是数字');
      }
      exportedAt = v as number;
    }

    const booksArr = asArray(fieldOf(root, 'books'));
    if (booksArr === null) {
      throw new Error('备份文件缺少 books 列表');
    }
    if (booksArr.length > MAX_BOOKS) {
      throw new Error('备份中的词书数量异常');
    }

    const books: BackupBookData[] = [];
    const bookIds = new Set<number>();
    const bookTitles = new Set<string>();
    const listIds = new Set<number>();
    const entryIds = new Set<number>();
    let listCount = 0;
    let entryCount = 0;

    for (let bi = 0; bi < booksArr.length; bi++) {
      const b = asRecord(booksArr[bi]);
      if (b === null) {
        throw new Error(`备份文件损坏：books[${bi}] 不是对象`);
      }
      const bookId = reqLong(b, 'id', `books[${bi}].id`);
      if (bookId <= 0) {
        throw new Error('备份文件损坏：词书 id 无效');
      }
      if (bookIds.has(bookId)) {
        throw new Error(`备份中存在重复的词书 id：${bookId}`);
      }
      bookIds.add(bookId);
      const title = reqString(b, 'title', `books[${bi}].title`).trim();
      if (title.length === 0) {
        throw new Error('备份文件损坏：词书标题为空');
      }
      if (bookTitles.has(title)) {
        throw new Error(`备份中存在同名词书《${title}》`);
      }
      bookTitles.add(title);
      const author = optNullableString(b, 'author');
      const source = optNullableString(b, 'source');
      const importedAt = reqLong(b, 'importedAt', `books[${bi}].importedAt`);
      const listsArr = asArray(fieldOf(b, 'lists'));
      if (listsArr === null) {
        throw new Error(`备份文件损坏：词书《${title}》缺少 lists`);
      }
      const lists: BackupListData[] = [];
      for (let li = 0; li < listsArr.length; li++) {
        listCount++;
        if (listCount > MAX_LISTS) {
          throw new Error('备份中的 List 数量异常');
        }
        const l = asRecord(listsArr[li]);
        if (l === null) {
          throw new Error(`备份文件损坏：lists[${li}] 不是对象`);
        }
        const listId = reqLong(l, 'id', `lists[${li}].id`);
        if (listId <= 0) {
          throw new Error('备份文件损坏：List id 无效');
        }
        if (listIds.has(listId)) {
          throw new Error(`备份中存在重复的 List id：${listId}`);
        }
        listIds.add(listId);
        const listTitle = reqString(l, 'title', `lists[${li}].title`).trim();
        if (listTitle.length === 0) {
          throw new Error('备份文件损坏：List 标题为空');
        }
        const entriesArr = asArray(fieldOf(l, 'entries'));
        if (entriesArr === null) {
          throw new Error(`备份文件损坏：List「${listTitle}」缺少 entries`);
        }
        const entries: BackupEntryData[] = [];
        for (let ei = 0; ei < entriesArr.length; ei++) {
          entryCount++;
          if (entryCount > MAX_ENTRIES) {
            throw new Error('备份中的词条数量异常');
          }
          const e = asRecord(entriesArr[ei]);
          if (e === null) {
            throw new Error(`备份文件损坏：entries[${ei}] 不是对象`);
          }
          const entryId = reqLong(e, 'id', `entries[${ei}].id`);
          if (entryId <= 0) {
            throw new Error('备份文件损坏：词条 id 无效');
          }
          if (entryIds.has(entryId)) {
            throw new Error(`备份中存在重复的词条 id：${entryId}`);
          }
          entryIds.add(entryId);
          const word = reqString(e, 'word', `entries[${ei}].word`);
          const meaning = reqString(e, 'meaning', `entries[${ei}].meaning`);
          if (word.trim().length === 0 || meaning.trim().length === 0) {
            throw new Error('备份文件损坏：词条单词或释义为空');
          }
          let seqLabel = optString(e, 'seqLabel', '');
          if (seqLabel.trim().length === 0) {
            seqLabel = `${ei + 1}`;
          }
          const derivative = optBoolean(e, 'isDerivative', false);
          let progress: BackupProgressData | undefined = undefined;
          const progressObj = asRecord(fieldOf(e, 'progress'));
          if (progressObj !== null) {
            progress = BackupCodec.parseProgress(progressObj, entryId);
          }
          const entry: BackupEntryData = {
            id: entryId,
            ord: optInt(e, 'ord', ei),
            seqLabel: seqLabel,
            word: word,
            phonetic: optNullableString(e, 'phonetic'),
            meaning: meaning,
            isDerivative: derivative,
            parentSeq: optNullableString(e, 'parentSeq'),
          };
          if (progress !== undefined) {
            entry.progress = progress;
          }
          entries.push(entry);
        }
        lists.push({
          id: listId,
          ord: optInt(l, 'ord', li),
          unit: optNullableString(l, 'unit'),
          title: listTitle,
          entries: entries,
        });
      }
      let plan: BackupPlanData | undefined = undefined;
      const planObj = asRecord(fieldOf(b, 'plan'));
      if (planObj !== null) {
        const daily = reqDouble(planObj, 'dailyLists', `books[${bi}].plan.dailyLists`);
        if (!Number.isFinite(daily) || daily <= 0.0) {
          throw new Error('备份文件损坏：每日 List 计划无效');
        }
        plan = {
          dailyLists: normalizePlanDaily(daily),
          targetDate: optNullableLong(planObj, 'targetDate'),
        };
      }
      const book: BackupBookData = {
        id: bookId,
        title: title,
        author: author,
        source: source,
        importedAt: importedAt,
        lists: lists,
      };
      if (plan !== undefined) {
        book.plan = plan;
      }
      books.push(book);
    }

    let logs: BackupLogData[] = [];
    const logsArrVal = fieldOf(root, 'reviewLog');
    if (logsArrVal !== null) {
      const logsArr = asArray(logsArrVal);
      if (logsArr === null) {
        // Android optJSONArray returns null for non-array and defaults to empty JSONArray.
        logs = [];
      } else {
        if (logsArr.length > MAX_LOGS) {
          throw new Error('备份中的复习记录数量异常');
        }
        const logIds = new Set<number>();
        for (let i = 0; i < logsArr.length; i++) {
          const o = asRecord(logsArr[i]);
          if (o === null) {
            throw new Error(`备份文件损坏：reviewLog[${i}] 不是对象`);
          }
          const logId = reqLong(o, 'id', `reviewLog[${i}].id`);
          if (logId <= 0) {
            throw new Error('备份文件损坏：复习记录 id 无效');
          }
          if (logIds.has(logId)) {
            throw new Error(`备份中存在重复的复习记录 id：${logId}`);
          }
          logIds.add(logId);
          const rating = reqInt(o, 'rating', `reviewLog[${i}].rating`);
          if (rating < 1 || rating > 3) {
            throw new Error('备份文件损坏：评分值无效');
          }
          logs.push({
            id: logId,
            entryId: reqLong(o, 'entryId', `reviewLog[${i}].entryId`),
            bookId: reqLong(o, 'bookId', `reviewLog[${i}].bookId`),
            word: reqString(o, 'word', `reviewLog[${i}].word`),
            ts: reqLong(o, 'ts', `reviewLog[${i}].ts`),
            day: reqInt(o, 'day', `reviewLog[${i}].day`),
            rating: rating,
            mode: reqString(o, 'mode', `reviewLog[${i}].mode`),
            phase: reqString(o, 'phase', `reviewLog[${i}].phase`),
          });
        }
      }
    }

    let activeBookId: number | null = null;
    let reviewMode: string | null = null;
    const prefs = asRecord(fieldOf(root, 'prefs'));
    if (prefs !== null) {
      const ab = optNullableLong(prefs, 'activeBookId');
      activeBookId = ab !== null && ab > 0 ? ab : null;
      reviewMode = optNullableString(prefs, 'reviewMode');
      if (reviewMode !== null && reviewMode !== 'FLIP' && reviewMode !== 'CHOICE' && reviewMode !== 'SPELL') {
        throw new Error('备份文件损坏：复习模式无效');
      }
    }

    const preview: BackupPreview = {
      bookCount: books.length,
      listCount: listCount,
      entryCount: entryCount,
      logCount: logs.length,
      exportedAt: exportedAt,
      activeBookId: activeBookId,
      reviewMode: reviewMode,
    };
    return {
      preview: preview,
      books: books,
      logs: logs,
      activeBookId: activeBookId,
      reviewMode: reviewMode,
    };
  }

  private static parseProgress(obj: Record<string, Object>, entryId: number): BackupProgressData {
    const state = optInt(obj, 'state', 0);
    if (state < 0 || state > 1) {
      throw new Error(`备份文件损坏：词条 ${entryId} 的进度 state 无效`);
    }
    const lastRating = optNullableInt(obj, 'lastRating');
    if (lastRating !== null && (lastRating < 1 || lastRating > 3)) {
      throw new Error(`备份文件损坏：词条 ${entryId} 的评分无效`);
    }
    const stability = optDouble(obj, 'stability', 0.0);
    const difficulty = optDouble(obj, 'difficulty', 0.0);
    if (!Number.isFinite(stability) || stability < 0.0 || !Number.isFinite(difficulty) || difficulty < 0.0) {
      throw new Error(`备份文件损坏：词条 ${entryId} 的稳定度无效`);
    }
    const repsRaw = optInt(obj, 'reps', 0);
    const lapsesRaw = optInt(obj, 'lapses', 0);
    return {
      state: state,
      dueAt: optNullableLong(obj, 'dueAt'),
      stability: stability,
      difficulty: difficulty,
      reps: Math.max(0, repsRaw),
      lapses: Math.max(0, lapsesRaw),
      lastReviewAt: optNullableLong(obj, 'lastReviewAt'),
      lastRating: lastRating,
      starred: optBoolean(obj, 'starred', false),
      notebook: optBoolean(obj, 'notebook', false),
      firstStudiedAt: optNullableLong(obj, 'firstStudiedAt'),
      notebookAt: optNullableLong(obj, 'notebookAt'),
    };
  }
}
