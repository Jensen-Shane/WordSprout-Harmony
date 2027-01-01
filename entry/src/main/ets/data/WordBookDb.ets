import { common } from '@kit.AbilityKit';
import { relationalStore } from '@kit.ArkData';
import {
  BackupBookData,
  BackupCodec,
  BackupEntryData,
  BackupListData,
  BackupLogData,
  BackupPlanData,
  BackupProgressData,
  ParsedBackup,
} from './BackupCodec';
import {
  BackupPreview,
  BookPlan,
  BookSummary,
  DailyStat,
  EntryDetail,
  ListSummary,
  NotebookEntry,
  ParsedBook,
  PlanEntry,
  RatingOutcome,
  StatsSnapshot,
  StudyItem,
} from '../model/Models';
import { AGAIN, calcSchedule, dayInt, dueAtFor } from '../study/Scheduler';

const DB_NAME: string = 'wordsprout.db';

function nullableLong(rs: relationalStore.ResultSet, idx: number): number | null {
  return rs.isColumnNull(idx) ? null : rs.getLong(idx);
}

function nullableInt(rs: relationalStore.ResultSet, idx: number): number | null {
  return rs.isColumnNull(idx) ? null : rs.getLong(idx);
}

function nullableString(rs: relationalStore.ResultSet, idx: number): string | null {
  return rs.isColumnNull(idx) ? null : rs.getString(idx);
}

export class WordBookDb {
  private store: relationalStore.RdbStore | null = null;

  async init(context: common.UIAbilityContext): Promise<void> {
    if (this.store !== null) {
      return;
    }
    const config: relationalStore.StoreConfig = {
      name: DB_NAME,
      securityLevel: relationalStore.SecurityLevel.S1,
    };
    const s = await relationalStore.getRdbStore(context, config);
    await this.createSchema(s);
    this.store = s;
  }

  private requireStore(): relationalStore.RdbStore {
    if (this.store === null) {
      throw new Error('数据库尚未初始化');
    }
    return this.store;
  }

  private async createSchema(store: relationalStore.RdbStore): Promise<void> {
    await store.executeSql(
      'CREATE TABLE IF NOT EXISTS books(' +
        'id INTEGER PRIMARY KEY AUTOINCREMENT,' +
        'title TEXT NOT NULL UNIQUE,' +
        'author TEXT,' +
        'source TEXT,' +
        'imported_at INTEGER NOT NULL,' +
        'list_count INTEGER NOT NULL,' +
        'entry_count INTEGER NOT NULL)'
    );
    await store.executeSql(
      'CREATE TABLE IF NOT EXISTS lists(' +
        'id INTEGER PRIMARY KEY AUTOINCREMENT,' +
        'book_id INTEGER NOT NULL,' +
        'ord INTEGER NOT NULL,' +
        'unit TEXT,' +
        'title TEXT NOT NULL,' +
        'entry_count INTEGER NOT NULL)'
    );
    await store.executeSql('CREATE INDEX IF NOT EXISTS idx_lists_book ON lists(book_id, ord)');
    await store.executeSql(
      'CREATE TABLE IF NOT EXISTS entries(' +
        'id INTEGER PRIMARY KEY AUTOINCREMENT,' +
        'book_id INTEGER NOT NULL,' +
        'list_id INTEGER NOT NULL,' +
        'ord INTEGER NOT NULL,' +
        'seq_label TEXT NOT NULL,' +
        'word TEXT NOT NULL,' +
        'phonetic TEXT,' +
        'meaning TEXT NOT NULL,' +
        'is_derivative INTEGER NOT NULL DEFAULT 0,' +
        'parent_seq TEXT)'
    );
    await store.executeSql('CREATE INDEX IF NOT EXISTS idx_entries_list ON entries(list_id, ord)');
    await store.executeSql('CREATE INDEX IF NOT EXISTS idx_entries_book ON entries(book_id)');
    await store.executeSql(
      'CREATE TABLE IF NOT EXISTS progress(' +
        'entry_id INTEGER PRIMARY KEY,' +
        'state INTEGER NOT NULL DEFAULT 0,' +
        'due_at INTEGER,' +
        'stability REAL NOT NULL DEFAULT 0,' +
        'difficulty REAL NOT NULL DEFAULT 0,' +
        'reps INTEGER NOT NULL DEFAULT 0,' +
        'lapses INTEGER NOT NULL DEFAULT 0,' +
        'last_review_at INTEGER,' +
        'last_rating INTEGER,' +
        'starred INTEGER NOT NULL DEFAULT 0,' +
        'notebook INTEGER NOT NULL DEFAULT 0,' +
        'first_studied_at INTEGER,' +
        'notebook_at INTEGER)'
    );
    await store.executeSql(
      'CREATE TABLE IF NOT EXISTS book_plans(' +
        'book_id INTEGER PRIMARY KEY,' +
        'daily_lists REAL NOT NULL DEFAULT 1.0,' +
        'target_date INTEGER)'
    );
    await store.executeSql(
      'CREATE TABLE IF NOT EXISTS review_log(' +
        'id INTEGER PRIMARY KEY AUTOINCREMENT,' +
        'entry_id INTEGER NOT NULL,' +
        'book_id INTEGER NOT NULL,' +
        'word TEXT NOT NULL,' +
        'ts INTEGER NOT NULL,' +
        'day INTEGER NOT NULL,' +
        'rating INTEGER NOT NULL,' +
        'mode TEXT NOT NULL,' +
        'phase TEXT NOT NULL)'
    );
    await store.executeSql('CREATE INDEX IF NOT EXISTS idx_review_log_day ON review_log(day)');
    await store.executeSql('CREATE INDEX IF NOT EXISTS idx_review_log_entry ON review_log(entry_id)');
  }

  private async createWriteTx(): Promise<relationalStore.Transaction> {
    const store = this.requireStore();
    const options: relationalStore.TransactionOptions = {
      transactionType: relationalStore.TransactionType.IMMEDIATE,
    };
    return store.createTransaction(options);
  }

  // ---------- 词书导入与管理 ----------

  async importBook(book: ParsedBook): Promise<number> {
    const tx = await this.createWriteTx();
    let committed = false;
    try {
      let existingId: number | null = null;
      const rsBook = await tx.querySql('SELECT id FROM books WHERE title = ?', [book.title]);
      try {
        if (rsBook.goToNextRow()) {
          existingId = rsBook.getLong(0);
        }
      } finally {
        rsBook.close();
      }

      const oldProgress = new Map<string, BackupProgressData>();
      let oldPlan: BackupPlanData | null = null;
      if (existingId !== null) {
        const rsPlan = await tx.querySql(
          'SELECT daily_lists, target_date FROM book_plans WHERE book_id = ?',
          [existingId]
        );
        try {
          if (rsPlan.goToNextRow()) {
            oldPlan = {
              dailyLists: rsPlan.getDouble(0),
              targetDate: nullableLong(rsPlan, 1),
            };
          }
        } finally {
          rsPlan.close();
        }

        const rsProgress = await tx.querySql(
          'SELECT e.word, p.state, p.due_at, p.stability, p.difficulty, p.reps, p.lapses, ' +
            'p.last_review_at, p.last_rating, p.starred, p.notebook, p.first_studied_at, p.notebook_at ' +
            'FROM progress p JOIN entries e ON e.id = p.entry_id WHERE e.book_id = ?',
          [existingId]
        );
        try {
          while (rsProgress.goToNextRow()) {
            const word = rsProgress.getString(0).toLowerCase();
            if (oldProgress.has(word)) {
              continue;
            }
            oldProgress.set(word, {
              state: rsProgress.getLong(1),
              dueAt: nullableLong(rsProgress, 2),
              stability: rsProgress.getDouble(3),
              difficulty: rsProgress.getDouble(4),
              reps: rsProgress.getLong(5),
              lapses: rsProgress.getLong(6),
              lastReviewAt: nullableLong(rsProgress, 7),
              lastRating: nullableInt(rsProgress, 8),
              starred: rsProgress.getLong(9) !== 0,
              notebook: rsProgress.getLong(10) !== 0,
              firstStudiedAt: nullableLong(rsProgress, 11),
              notebookAt: nullableLong(rsProgress, 12),
            });
          }
        } finally {
          rsProgress.close();
        }

        await tx.execute(
          'DELETE FROM progress WHERE entry_id IN (SELECT id FROM entries WHERE book_id = ?)',
          [existingId]
        );
        await tx.execute('DELETE FROM entries WHERE book_id = ?', [existingId]);
        await tx.execute('DELETE FROM lists WHERE book_id = ?', [existingId]);
        await tx.execute('DELETE FROM book_plans WHERE book_id = ?', [existingId]);
        await tx.execute('DELETE FROM books WHERE id = ?', [existingId]);
      }

      const now = Date.now();
      const bookBucket: relationalStore.ValuesBucket = {
        title: book.title,
        author: book.author,
        source: book.source,
        imported_at: now,
        list_count: book.lists.length,
        entry_count: book.entryCount,
      };
      const bookId = await tx.insert('books', bookBucket);
      if (bookId <= 0) {
        throw new Error('写入词书失败');
      }

      if (oldPlan !== null) {
        const planBucket: relationalStore.ValuesBucket = {
          book_id: bookId,
          daily_lists: oldPlan.dailyLists,
          target_date: oldPlan.targetDate,
        };
        await tx.insert('book_plans', planBucket);
      }

      for (let li = 0; li < book.lists.length; li++) {
        const list = book.lists[li];
        const listBucket: relationalStore.ValuesBucket = {
          book_id: bookId,
          ord: li,
          unit: list.unit,
          title: list.title,
          entry_count: list.entries.length,
        };
        const listId = await tx.insert('lists', listBucket);
        if (listId <= 0) {
          throw new Error('写入 List 失败');
        }
        for (let ei = 0; ei < list.entries.length; ei++) {
          const entry = list.entries[ei];
          const entryBucket: relationalStore.ValuesBucket = {
            book_id: bookId,
            list_id: listId,
            ord: ei,
            seq_label: entry.no,
            word: entry.word,
            phonetic: entry.phonetic,
            meaning: entry.meaning,
            is_derivative: entry.derivative ? 1 : 0,
            parent_seq: entry.parentNo,
          };
          const entryId = await tx.insert('entries', entryBucket);
          if (entryId <= 0) {
            throw new Error('写入词条失败');
          }
          const snap = oldProgress.get(entry.word.toLowerCase());
          if (snap !== undefined) {
            const progressBucket: relationalStore.ValuesBucket = {
              entry_id: entryId,
              state: snap.state,
              due_at: snap.dueAt,
              stability: snap.stability,
              difficulty: snap.difficulty,
              reps: snap.reps,
              lapses: snap.lapses,
              last_review_at: snap.lastReviewAt,
              last_rating: snap.lastRating,
              starred: snap.starred ? 1 : 0,
              notebook: snap.notebook ? 1 : 0,
              first_studied_at: snap.firstStudiedAt,
              notebook_at: snap.notebookAt,
            };
            await tx.insert('progress', progressBucket);
          }
        }
      }

      await tx.commit();
      committed = true;
      return bookId;
    } finally {
      if (!committed) {
        try {
          await tx.rollback();
        } catch (rollbackErr) {
          // ignore rollback error
        }
      }
    }
  }

  async getBooks(): Promise<BookSummary[]> {
    const store = this.requireStore();
    const out: BookSummary[] = [];
    const rs = await store.querySql(
      'SELECT b.id, b.title, b.author, b.source, b.imported_at, b.list_count, b.entry_count, ' +
        '(SELECT COUNT(*) FROM progress p JOIN entries e ON e.id = p.entry_id ' +
        ' WHERE e.book_id = b.id AND p.state <> 0) AS learned ' +
        'FROM books b ORDER BY b.imported_at DESC, b.id DESC'
    );
    try {
      while (rs.goToNextRow()) {
        out.push({
          id: rs.getLong(0),
          title: rs.getString(1),
          author: nullableString(rs, 2),
          source: nullableString(rs, 3),
          importedAt: rs.getLong(4),
          listCount: rs.getLong(5),
          entryCount: rs.getLong(6),
          learnedCount: rs.getLong(7),
        });
      }
    } finally {
      rs.close();
    }
    return out;
  }

  async getListSummaries(bookId: number): Promise<ListSummary[]> {
    const store = this.requireStore();
    const out: ListSummary[] = [];
    const rs = await store.querySql(
      'SELECT l.id, l.ord, l.unit, l.title, l.entry_count, ' +
        '(SELECT COUNT(*) FROM progress p JOIN entries e ON e.id = p.entry_id ' +
        ' WHERE e.list_id = l.id AND p.state <> 0) AS learned ' +
        'FROM lists l WHERE l.book_id = ? ORDER BY l.ord',
      [bookId]
    );
    try {
      while (rs.goToNextRow()) {
        out.push({
          id: rs.getLong(0),
          ord: rs.getLong(1),
          unit: nullableString(rs, 2),
          title: rs.getString(3),
          entryCount: rs.getLong(4),
          learnedCount: rs.getLong(5),
        });
      }
    } finally {
      rs.close();
    }
    return out;
  }

  async getEntries(listId: number): Promise<EntryDetail[]> {
    const store = this.requireStore();
    const out: EntryDetail[] = [];
    const rs = await store.querySql(
      'SELECT e.id, e.ord, e.seq_label, e.word, e.phonetic, e.meaning, e.is_derivative, ' +
        'e.parent_seq, COALESCE(p.starred, 0) AS starred ' +
        'FROM entries e LEFT JOIN progress p ON p.entry_id = e.id ' +
        'WHERE e.list_id = ? ORDER BY e.ord',
      [listId]
    );
    try {
      while (rs.goToNextRow()) {
        out.push({
          id: rs.getLong(0),
          ord: rs.getLong(1),
          no: rs.getString(2),
          word: rs.getString(3),
          phonetic: nullableString(rs, 4),
          meaning: rs.getString(5),
          derivative: rs.getLong(6) !== 0,
          parentNo: nullableString(rs, 7),
          starred: rs.getLong(8) !== 0,
        });
      }
    } finally {
      rs.close();
    }
    return out;
  }

  async updateEntry(entryId: number, word: string, phonetic: string | null, meaning: string): Promise<void> {
    const store = this.requireStore();
    await store.executeSql(
      'UPDATE entries SET word = ?, phonetic = ?, meaning = ? WHERE id = ?',
      [word, phonetic, meaning, entryId]
    );
  }

  async deleteBook(bookId: number): Promise<void> {
    const tx = await this.createWriteTx();
    let committed = false;
    try {
      await tx.execute(
        'DELETE FROM progress WHERE entry_id IN (SELECT id FROM entries WHERE book_id = ?)',
        [bookId]
      );
      await tx.execute('DELETE FROM entries WHERE book_id = ?', [bookId]);
      await tx.execute('DELETE FROM lists WHERE book_id = ?', [bookId]);
      await tx.execute('DELETE FROM book_plans WHERE book_id = ?', [bookId]);
      await tx.execute('DELETE FROM books WHERE id = ?', [bookId]);
      await tx.commit();
      committed = true;
    } finally {
      if (!committed) {
        try {
          await tx.rollback();
        } catch (e) {
          // ignore
        }
      }
    }
  }

  // ---------- 学习计划 ----------

  async getBookPlan(bookId: number): Promise<BookPlan> {
    const store = this.requireStore();
    const rs = await store.querySql(
      'SELECT daily_lists, target_date FROM book_plans WHERE book_id = ?',
      [bookId]
    );
    try {
      if (rs.goToNextRow()) {
        return {
          dailyLists: rs.getDouble(0),
          targetEpochDay: nullableLong(rs, 1),
        };
      }
    } finally {
      rs.close();
    }
    return { dailyLists: 1.0, targetEpochDay: null };
  }

  async setDailyLists(bookId: number, value: number): Promise<void> {
    const store = this.requireStore();
    await store.executeSql(
      'INSERT INTO book_plans(book_id, daily_lists, target_date) VALUES(?, ?, NULL) ' +
        'ON CONFLICT(book_id) DO UPDATE SET daily_lists = excluded.daily_lists',
      [bookId, value]
    );
  }

  async setTargetEpochDay(bookId: number, epochDay: number | null): Promise<void> {
    const store = this.requireStore();
    await store.executeSql(
      'INSERT INTO book_plans(book_id, daily_lists, target_date) VALUES(?, 1.0, ?) ' +
        'ON CONFLICT(book_id) DO UPDATE SET target_date = excluded.target_date',
      [bookId, epochDay]
    );
  }

  async getPlanEntries(bookId: number): Promise<PlanEntry[]> {
    const store = this.requireStore();
    const out: PlanEntry[] = [];
    const rs = await store.querySql(
      'SELECT l.id, l.ord, l.unit, l.title, e.id, e.ord, e.seq_label, e.word, e.phonetic, e.meaning, ' +
        'e.is_derivative, e.parent_seq, COALESCE(p.state, 0), COALESCE(p.reps, 0), COALESCE(p.lapses, 0), ' +
        'COALESCE(p.stability, 0), COALESCE(p.difficulty, 0), p.due_at, COALESCE(p.starred, 0), ' +
        'COALESCE(p.notebook, 0), p.first_studied_at ' +
        'FROM entries e JOIN lists l ON l.id = e.list_id LEFT JOIN progress p ON p.entry_id = e.id ' +
        'WHERE l.book_id = ? ORDER BY l.ord, e.ord',
      [bookId]
    );
    try {
      while (rs.goToNextRow()) {
        out.push({
          listId: rs.getLong(0),
          listOrd: rs.getLong(1),
          listUnit: nullableString(rs, 2),
          listTitle: rs.getString(3),
          entryId: rs.getLong(4),
          ord: rs.getLong(5),
          no: rs.getString(6),
          word: rs.getString(7),
          phonetic: nullableString(rs, 8),
          meaning: rs.getString(9),
          derivative: rs.getLong(10) !== 0,
          parentNo: nullableString(rs, 11),
          state: rs.getLong(12),
          reps: rs.getLong(13),
          lapses: rs.getLong(14),
          stability: rs.getDouble(15),
          difficulty: rs.getDouble(16),
          dueAt: nullableLong(rs, 17),
          starred: rs.getLong(18) !== 0,
          notebook: rs.getLong(19) !== 0,
          firstStudiedAt: nullableLong(rs, 20),
        });
      }
    } finally {
      rs.close();
    }
    return out;
  }

  async getAllMeanings(): Promise<string[]> {
    const store = this.requireStore();
    const out: string[] = [];
    const rs = await store.querySql("SELECT DISTINCT meaning FROM entries WHERE length(trim(meaning)) > 0");
    try {
      while (rs.goToNextRow()) {
        out.push(rs.getString(0));
      }
    } finally {
      rs.close();
    }
    return out;
  }

  async countDue(now: number): Promise<number> {
    const store = this.requireStore();
    const rs = await store.querySql(
      'SELECT COUNT(*) FROM progress WHERE state <> 0 AND due_at IS NOT NULL AND due_at <= ?',
      [now]
    );
    try {
      if (rs.goToNextRow()) {
        return rs.getLong(0);
      }
    } finally {
      rs.close();
    }
    return 0;
  }

  async getDueItems(now: number): Promise<StudyItem[]> {
    const store = this.requireStore();
    const out: StudyItem[] = [];
    const rs = await store.querySql(
      'SELECT e.id, e.book_id, b.title, e.list_id, l.title, l.unit, e.seq_label, e.ord, ' +
        'e.word, e.phonetic, e.meaning, e.is_derivative, e.parent_seq, ' +
        'COALESCE(p.starred, 0), p.state, p.reps, p.lapses, p.stability, p.difficulty, p.due_at ' +
        'FROM progress p JOIN entries e ON e.id = p.entry_id JOIN lists l ON l.id = e.list_id ' +
        'JOIN books b ON b.id = e.book_id ' +
        'WHERE p.state <> 0 AND p.due_at IS NOT NULL AND p.due_at <= ? ' +
        'ORDER BY p.due_at ASC, e.book_id ASC, l.ord ASC, e.ord ASC',
      [now]
    );
    try {
      while (rs.goToNextRow()) {
        out.push({
          entryId: rs.getLong(0),
          bookId: rs.getLong(1),
          bookTitle: rs.getString(2),
          listId: rs.getLong(3),
          listTitle: rs.getString(4),
          unit: nullableString(rs, 5),
          no: rs.getString(6),
          ord: rs.getLong(7),
          word: rs.getString(8),
          phonetic: nullableString(rs, 9),
          meaning: rs.getString(10),
          derivative: rs.getLong(11) !== 0,
          parentNo: nullableString(rs, 12),
          starred: rs.getLong(13) !== 0,
          state: rs.getLong(14),
          reps: rs.getLong(15),
          lapses: rs.getLong(16),
          stability: rs.getDouble(17),
          difficulty: rs.getDouble(18),
          dueAt: nullableLong(rs, 19),
        });
      }
    } finally {
      rs.close();
    }
    return out;
  }

  async applyRating(
    entryId: number,
    bookId: number,
    word: string,
    rating: number,
    mode: string,
    phase: string,
    now: number
  ): Promise<RatingOutcome> {
    const tx = await this.createWriteTx();
    let committed = false;
    try {
      let starred = 0;
      let notebook = 0;
      let notebookAt: number | null = null;
      let firstStudiedAt: number | null = null;
      let prevReps = 0;
      let prevLapses = 0;
      let prevStability = 0.0;
      let prevDifficulty = 0.0;

      const rs = await tx.querySql(
        'SELECT reps, lapses, stability, difficulty, starred, notebook, notebook_at, first_studied_at ' +
          'FROM progress WHERE entry_id = ?',
        [entryId]
      );
      try {
        if (rs.goToNextRow()) {
          prevReps = rs.getLong(0);
          prevLapses = rs.getLong(1);
          prevStability = rs.getDouble(2);
          prevDifficulty = rs.getDouble(3);
          starred = rs.getLong(4);
          notebook = rs.getLong(5);
          notebookAt = nullableLong(rs, 6);
          firstStudiedAt = nullableLong(rs, 7);
        }
      } finally {
        rs.close();
      }

      const calc = calcSchedule(prevReps, prevLapses, prevStability, prevDifficulty, rating);
      const dueAt = dueAtFor(now, calc.dueDays);
      const newNotebook = rating === AGAIN ? 1 : notebook;
      let newNotebookAt: number | null = notebookAt;
      if (rating === AGAIN) {
        newNotebookAt = notebook === 1 && notebookAt !== null ? notebookAt : now;
      }
      const newFirstStudiedAt = firstStudiedAt !== null ? firstStudiedAt : now;

      await tx.execute(
        'INSERT OR REPLACE INTO progress(entry_id, state, due_at, stability, difficulty, reps, lapses, ' +
          'last_review_at, last_rating, starred, notebook, first_studied_at, notebook_at) ' +
          'VALUES(?, 1, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          entryId,
          dueAt,
          calc.stability,
          calc.difficulty,
          prevReps + 1,
          calc.lapses,
          now,
          rating,
          starred,
          newNotebook,
          newFirstStudiedAt,
          newNotebookAt,
        ]
      );

      const logBucket: relationalStore.ValuesBucket = {
        entry_id: entryId,
        book_id: bookId,
        word: word,
        ts: now,
        day: dayInt(now),
        rating: rating,
        mode: mode,
        phase: phase,
      };
      const logId = await tx.insert('review_log', logBucket);
      if (logId <= 0) {
        throw new Error('写入复习日志失败');
      }

      await tx.commit();
      committed = true;
      return {
        dueAt: dueAt,
        reps: prevReps + 1,
        lapses: calc.lapses,
        stability: calc.stability,
        difficulty: calc.difficulty,
        starred: starred !== 0,
        notebook: newNotebook !== 0,
      };
    } finally {
      if (!committed) {
        try {
          await tx.rollback();
        } catch (e) {
          // ignore
        }
      }
    }
  }

  // ---------- 生词本 ----------

  async toggleStar(entryId: number): Promise<boolean> {
    const tx = await this.createWriteTx();
    let committed = false;
    try {
      let current: number | null = null;
      const rs = await tx.querySql('SELECT starred FROM progress WHERE entry_id = ?', [entryId]);
      try {
        if (rs.goToNextRow()) {
          current = rs.getLong(0);
        }
      } finally {
        rs.close();
      }
      const next = current === null ? 1 : 1 - current;
      if (current === null) {
        const bucket: relationalStore.ValuesBucket = {
          entry_id: entryId,
          starred: 1,
        };
        await tx.insert('progress', bucket);
      } else {
        await tx.execute('UPDATE progress SET starred = ? WHERE entry_id = ?', [next, entryId]);
      }
      await tx.commit();
      committed = true;
      return next === 1;
    } finally {
      if (!committed) {
        try {
          await tx.rollback();
        } catch (e) {
          // ignore
        }
      }
    }
  }

  async removeFromNotebook(entryId: number): Promise<void> {
    const store = this.requireStore();
    await store.executeSql(
      'UPDATE progress SET starred = 0, notebook = 0, notebook_at = NULL WHERE entry_id = ?',
      [entryId]
    );
  }

  async getNotebookEntries(): Promise<NotebookEntry[]> {
    const store = this.requireStore();
    const out: NotebookEntry[] = [];
    const rs = await store.querySql(
      'SELECT e.id, e.word, e.phonetic, e.meaning, e.is_derivative, b.title, l.title, l.unit, ' +
        'COALESCE(p.starred, 0), COALESCE(p.notebook, 0) ' +
        'FROM progress p JOIN entries e ON e.id = p.entry_id JOIN lists l ON l.id = e.list_id ' +
        'JOIN books b ON b.id = e.book_id WHERE p.starred = 1 OR p.notebook = 1 ' +
        'ORDER BY COALESCE(p.notebook_at, p.last_review_at, 0) DESC, b.id DESC, l.ord ASC, e.ord ASC'
    );
    try {
      while (rs.goToNextRow()) {
        out.push({
          id: rs.getLong(0),
          word: rs.getString(1),
          phonetic: nullableString(rs, 2),
          meaning: rs.getString(3),
          derivative: rs.getLong(4) !== 0,
          bookTitle: rs.getString(5),
          listTitle: rs.getString(6),
          unit: nullableString(rs, 7),
          starred: rs.getLong(8) !== 0,
          autoAdded: rs.getLong(9) !== 0,
        });
      }
    } finally {
      rs.close();
    }
    return out;
  }

  // ---------- 统计 ----------

  async getStatsSnapshot(): Promise<StatsSnapshot> {
    const store = this.requireStore();
    let totalEntries = 0;
    let learnedCount = 0;
    let notebookCount = 0;
    let totalReviews = 0;
    let totalNew = 0;
    let totalReviewPhase = 0;
    let totalAgain = 0;
    let totalHard = 0;
    let totalGood = 0;
    const daily: DailyStat[] = [];
    const dueTimestamps: number[] = [];

    const rs1 = await store.querySql('SELECT COUNT(*) FROM entries');
    try {
      if (rs1.goToNextRow()) {
        totalEntries = rs1.getLong(0);
      }
    } finally {
      rs1.close();
    }
    const rs2 = await store.querySql('SELECT COUNT(*) FROM progress WHERE state <> 0');
    try {
      if (rs2.goToNextRow()) {
        learnedCount = rs2.getLong(0);
      }
    } finally {
      rs2.close();
    }
    const rs3 = await store.querySql('SELECT COUNT(*) FROM progress WHERE starred = 1 OR notebook = 1');
    try {
      if (rs3.goToNextRow()) {
        notebookCount = rs3.getLong(0);
      }
    } finally {
      rs3.close();
    }

    const rs4 = await store.querySql(
      "SELECT day, COUNT(*), SUM(CASE WHEN phase = 'new' THEN 1 ELSE 0 END), " +
        "SUM(CASE WHEN phase = 'review' THEN 1 ELSE 0 END), " +
        'SUM(CASE WHEN rating = 1 THEN 1 ELSE 0 END), ' +
        'SUM(CASE WHEN rating = 2 THEN 1 ELSE 0 END), ' +
        'SUM(CASE WHEN rating = 3 THEN 1 ELSE 0 END) ' +
        'FROM review_log GROUP BY day ORDER BY day'
    );
    try {
      while (rs4.goToNextRow()) {
        const stat: DailyStat = {
          day: rs4.getLong(0),
          total: rs4.getLong(1),
          newCount: rs4.getLong(2),
          reviewCount: rs4.getLong(3),
          again: rs4.getLong(4),
          hard: rs4.getLong(5),
          good: rs4.getLong(6),
        };
        daily.push(stat);
        totalReviews += stat.total;
        totalNew += stat.newCount;
        totalReviewPhase += stat.reviewCount;
        totalAgain += stat.again;
        totalHard += stat.hard;
        totalGood += stat.good;
      }
    } finally {
      rs4.close();
    }

    const rs5 = await store.querySql(
      'SELECT due_at FROM progress WHERE state <> 0 AND due_at IS NOT NULL'
    );
    try {
      while (rs5.goToNextRow()) {
        dueTimestamps.push(rs5.getLong(0));
      }
    } finally {
      rs5.close();
    }

    return {
      totalEntries: totalEntries,
      learnedCount: learnedCount,
      totalReviews: totalReviews,
      totalNew: totalNew,
      totalReviewPhase: totalReviewPhase,
      totalAgain: totalAgain,
      totalHard: totalHard,
      totalGood: totalGood,
      notebookCount: notebookCount,
      daily: daily,
      dueTimestamps: dueTimestamps,
    };
  }

  // ---------- 整库备份 ----------

  async exportBackupJson(activeBookId: number, reviewMode: string): Promise<string> {
    const store = this.requireStore();
    const progressByEntry = new Map<number, BackupProgressData>();
    const rsProgress = await store.querySql(
      'SELECT entry_id, state, due_at, stability, difficulty, reps, lapses, ' +
        'last_review_at, last_rating, starred, notebook, first_studied_at, notebook_at FROM progress'
    );
    try {
      while (rsProgress.goToNextRow()) {
        progressByEntry.set(rsProgress.getLong(0), {
          state: rsProgress.getLong(1),
          dueAt: nullableLong(rsProgress, 2),
          stability: rsProgress.getDouble(3),
          difficulty: rsProgress.getDouble(4),
          reps: rsProgress.getLong(5),
          lapses: rsProgress.getLong(6),
          lastReviewAt: nullableLong(rsProgress, 7),
          lastRating: nullableInt(rsProgress, 8),
          starred: rsProgress.getLong(9) !== 0,
          notebook: rsProgress.getLong(10) !== 0,
          firstStudiedAt: nullableLong(rsProgress, 11),
          notebookAt: nullableLong(rsProgress, 12),
        });
      }
    } finally {
      rsProgress.close();
    }

    const planByBook = new Map<number, BackupPlanData>();
    const rsPlan = await store.querySql('SELECT book_id, daily_lists, target_date FROM book_plans');
    try {
      while (rsPlan.goToNextRow()) {
        planByBook.set(rsPlan.getLong(0), {
          dailyLists: rsPlan.getDouble(1),
          targetDate: nullableLong(rsPlan, 2),
        });
      }
    } finally {
      rsPlan.close();
    }

    const entriesByList = new Map<number, BackupEntryData[]>();
    const rsEntries = await store.querySql(
      'SELECT id, list_id, ord, seq_label, word, phonetic, meaning, is_derivative, parent_seq ' +
        'FROM entries ORDER BY list_id, ord, id'
    );
    try {
      while (rsEntries.goToNextRow()) {
        const entryId = rsEntries.getLong(0);
        const entry: BackupEntryData = {
          id: entryId,
          ord: rsEntries.getLong(2),
          seqLabel: rsEntries.getString(3),
          word: rsEntries.getString(4),
          phonetic: nullableString(rsEntries, 5),
          meaning: rsEntries.getString(6),
          isDerivative: rsEntries.getLong(7) !== 0,
          parentSeq: nullableString(rsEntries, 8),
        };
        const prog = progressByEntry.get(entryId);
        if (prog !== undefined) {
          entry.progress = prog;
        }
        const listId = rsEntries.getLong(1);
        let arr = entriesByList.get(listId);
        if (arr === undefined) {
          arr = [];
          entriesByList.set(listId, arr);
        }
        arr.push(entry);
      }
    } finally {
      rsEntries.close();
    }

    const listsByBook = new Map<number, BackupListData[]>();
    const rsLists = await store.querySql(
      'SELECT id, book_id, ord, unit, title FROM lists ORDER BY book_id, ord, id'
    );
    try {
      while (rsLists.goToNextRow()) {
        const listId = rsLists.getLong(0);
        const list: BackupListData = {
          id: listId,
          ord: rsLists.getLong(2),
          unit: nullableString(rsLists, 3),
          title: rsLists.getString(4),
          entries: entriesByList.get(listId) ?? [],
        };
        const bookId = rsLists.getLong(1);
        let arr = listsByBook.get(bookId);
        if (arr === undefined) {
          arr = [];
          listsByBook.set(bookId, arr);
        }
        arr.push(list);
      }
    } finally {
      rsLists.close();
    }

    const books: BackupBookData[] = [];
    const rsBooks = await store.querySql(
      'SELECT id, title, author, source, imported_at FROM books ORDER BY id'
    );
    try {
      while (rsBooks.goToNextRow()) {
        const bookId = rsBooks.getLong(0);
        const book: BackupBookData = {
          id: bookId,
          title: rsBooks.getString(1),
          author: nullableString(rsBooks, 2),
          source: nullableString(rsBooks, 3),
          importedAt: rsBooks.getLong(4),
          lists: listsByBook.get(bookId) ?? [],
        };
        const plan = planByBook.get(bookId);
        if (plan !== undefined) {
          book.plan = plan;
        }
        books.push(book);
      }
    } finally {
      rsBooks.close();
    }

    const logs: BackupLogData[] = [];
    const rsLogs = await store.querySql(
      'SELECT id, entry_id, book_id, word, ts, day, rating, mode, phase FROM review_log ORDER BY id'
    );
    try {
      while (rsLogs.goToNextRow()) {
        logs.push({
          id: rsLogs.getLong(0),
          entryId: rsLogs.getLong(1),
          bookId: rsLogs.getLong(2),
          word: rsLogs.getString(3),
          ts: rsLogs.getLong(4),
          day: rsLogs.getLong(5),
          rating: rsLogs.getLong(6),
          mode: rsLogs.getString(7),
          phase: rsLogs.getString(8),
        });
      }
    } finally {
      rsLogs.close();
    }

    return BackupCodec.exportJson(books, logs, activeBookId, reviewMode);
  }

  previewBackupJson(json: string): BackupPreview {
    return BackupCodec.preview(json);
  }

  async restoreBackupJson(json: string): Promise<BackupPreview> {
    const parsed: ParsedBackup = BackupCodec.parse(json);
    const tx = await this.createWriteTx();
    let committed = false;
    try {
      await tx.execute('DELETE FROM review_log');
      await tx.execute('DELETE FROM book_plans');
      await tx.execute('DELETE FROM progress');
      await tx.execute('DELETE FROM entries');
      await tx.execute('DELETE FROM lists');
      await tx.execute('DELETE FROM books');

      for (const book of parsed.books) {
        let entryCount = 0;
        for (const list of book.lists) {
          entryCount += list.entries.length;
        }
        const bookBucket: relationalStore.ValuesBucket = {
          id: book.id,
          title: book.title,
          author: book.author,
          source: book.source,
          imported_at: book.importedAt,
          list_count: book.lists.length,
          entry_count: entryCount,
        };
        const bookId = await tx.insert('books', bookBucket);
        if (bookId <= 0) {
          throw new Error('恢复词书失败');
        }
        if (book.plan !== undefined) {
          const planBucket: relationalStore.ValuesBucket = {
            book_id: book.id,
            daily_lists: book.plan.dailyLists,
            target_date: book.plan.targetDate,
          };
          const planId = await tx.insert('book_plans', planBucket);
          if (planId <= 0) {
            throw new Error('恢复计划失败');
          }
        }
        for (const list of book.lists) {
          const listBucket: relationalStore.ValuesBucket = {
            id: list.id,
            book_id: book.id,
            ord: list.ord,
            unit: list.unit,
            title: list.title,
            entry_count: list.entries.length,
          };
          const listId = await tx.insert('lists', listBucket);
          if (listId <= 0) {
            throw new Error('恢复 List 失败');
          }
          for (const entry of list.entries) {
            const entryBucket: relationalStore.ValuesBucket = {
              id: entry.id,
              book_id: book.id,
              list_id: list.id,
              ord: entry.ord,
              seq_label: entry.seqLabel,
              word: entry.word,
              phonetic: entry.phonetic,
              meaning: entry.meaning,
              is_derivative: entry.isDerivative ? 1 : 0,
              parent_seq: entry.parentSeq,
            };
            const entryId = await tx.insert('entries', entryBucket);
            if (entryId <= 0) {
              throw new Error('恢复词条失败');
            }
            if (entry.progress !== undefined) {
              const p = entry.progress;
              const progressBucket: relationalStore.ValuesBucket = {
                entry_id: entry.id,
                state: p.state,
                due_at: p.dueAt,
                stability: p.stability,
                difficulty: p.difficulty,
                reps: p.reps,
                lapses: p.lapses,
                last_review_at: p.lastReviewAt,
                last_rating: p.lastRating,
                starred: p.starred ? 1 : 0,
                notebook: p.notebook ? 1 : 0,
                first_studied_at: p.firstStudiedAt,
                notebook_at: p.notebookAt,
              };
              const progId = await tx.insert('progress', progressBucket);
              if (progId <= 0) {
                throw new Error('恢复学习进度失败');
              }
            }
          }
        }
      }

      for (const log of parsed.logs) {
        const logBucket: relationalStore.ValuesBucket = {
          id: log.id,
          entry_id: log.entryId,
          book_id: log.bookId,
          word: log.word,
          ts: log.ts,
          day: log.day,
          rating: log.rating,
          mode: log.mode,
          phase: log.phase,
        };
        const logId = await tx.insert('review_log', logBucket);
        if (logId <= 0) {
          throw new Error('恢复复习日志失败');
        }
      }
      await tx.commit();
      committed = true;
      return parsed.preview;
    } finally {
      if (!committed) {
        try {
          await tx.rollback();
        } catch (e) {
          // ignore
        }
      }
    }
  }
}
