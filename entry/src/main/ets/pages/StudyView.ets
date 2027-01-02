import {
  AGAIN,
  GOOD,
  HARD,
  calcSchedule,
} from '../study/Scheduler';
import {
  KIND_NEW,
  KIND_REVIEW,
  MODE_CHOICE,
  MODE_FLIP,
  MODE_SPELL,
  BookPlan,
  BookSummary,
  CardAnswer,
  NewTask,
  PlanEntry,
  StudyCard,
  StudyItem,
  StudySession,
  modeLabel,
} from '../model/Models';
import {
  buildChunks,
  buildTodayPlan,
  chunkTitle as planChunkTitle,
  PlanChunk,
} from '../study/Planner';
import { AppServices } from '../AppServices';
import {
  GhostButton,
  PrimaryButton,
  ProgressLine,
  showToast,
  widthOf,
} from './Common';
import { colorsFor } from '../theme/Theme';
import { Motion, MotionDuration } from '../theme/Motion';

function normalizeSpelling(raw: string): string {
  return raw.trim().split('\u2019').join('\'').replace(/\s+/g, ' ').toLowerCase();
}

function shuffleStrings(input: string[]): string[] {
  const arr = input.slice();
  for (let i = arr.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    const tmp = arr[i];
    arr[i] = arr[j];
    arr[j] = tmp;
  }
  return arr;
}

function planEntryToStudyItem(e: PlanEntry, bookId: number, bookTitle: string): StudyItem {
  return {
    entryId: e.entryId,
    bookId: bookId,
    bookTitle: bookTitle,
    listId: e.listId,
    listTitle: e.listTitle,
    unit: e.listUnit,
    no: e.no,
    ord: e.ord,
    word: e.word,
    phonetic: e.phonetic,
    meaning: e.meaning,
    derivative: e.derivative,
    parentNo: e.parentNo,
    starred: e.starred,
    state: e.state,
    reps: e.reps,
    lapses: e.lapses,
    stability: e.stability,
    difficulty: e.difficulty,
    dueAt: e.dueAt,
  };
}

function daysText(item: StudyItem, rating: number): string {
  const calc = calcSchedule(item.reps, item.lapses, item.stability, item.difficulty, rating);
  if (rating === AGAIN) {
    return `${calc.dueDays} 天后 · 入生词本`;
  }
  return `${calc.dueDays} 天后`;
}

function ratingLabel(rating: number): string {
  if (rating === AGAIN) {
    return '忘记';
  }
  if (rating === HARD) {
    return '模糊';
  }
  return '认识';
}

function ratingHint(rating: number): string {
  if (rating === AGAIN) {
    return '1 天后复习并收进生词本';
  }
  return '按稳定度安排复习';
}

@Component
struct SpeakButton {
  @StorageProp('wsThemeKey') themeKey: string = '';
  @Prop word: string = '';
  onSpeak: (word: string) => void = () => {};

  build() {
    Row({ space: 5 }) {
      Text('▶')
        .fontSize(10)
        .fontColor(colorsFor(this.themeKey).primary)
      Text('朗读')
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor(colorsFor(this.themeKey).primary)
    }
    .padding({ left: 14, right: 14, top: 7, bottom: 7 })
    .backgroundColor(colorsFor(this.themeKey).speakBg)
    .borderRadius(16)
    .clickEffect(Motion.pressButton())
    .onClick(() => {
      this.onSpeak(this.word);
    })
  }
}

@Component
export struct StudyView {
  @StorageProp('wsThemeKey') themeKey: string = '';
  @Prop kind: string = KIND_NEW;
  @Prop reviewMode: string = MODE_FLIP;
  onExit: () => void = () => {};
  onChanged: () => void = () => {};

  @State session: StudySession | null = null;
  @State loading: boolean = true;
  @State errorText: string = '';
  @State wide: boolean = false;
  @State spellInput: string = '';
  @State autoPlayAudio: boolean = true;
  private autoSpokenKey: string = '';
  private autoSpeakErrorShown: boolean = false;

  aboutToAppear(): void {
    this.buildSession();
  }

  private phaseOf(kind: string): string {
    return kind === KIND_NEW ? 'new' : 'review';
  }

  private copySession(s: StudySession): StudySession {
    return {
      kind: s.kind,
      mode: s.mode,
      title: s.title,
      subtitle: s.subtitle,
      cards: s.cards,
      index: s.index,
      revealed: s.revealed,
      answers: new Map<number, CardAnswer>(s.answers),
      pending: s.pending,
      finished: s.finished,
    };
  }

  private answerOf(s: StudySession, entryId: number): CardAnswer | null {
    const a = s.answers.get(entryId);
    return a === undefined ? null : a;
  }

  private allDoneOf(s: StudySession): boolean {
    return s.answers.size >= s.cards.length;
  }

  private curSession(): StudySession {
    return this.session as StudySession;
  }

  private curCard(): StudyCard {
    const s = this.session as StudySession;
    return s.cards[s.index];
  }

  private curItem(): StudyItem {
    return this.curCard().item;
  }

  private curAnswer(): CardAnswer | null {
    return this.answerOf(this.session as StudySession, this.curCard().item.entryId);
  }

  private curRevealed(): boolean {
    return (this.session as StudySession).revealed || this.curAnswer() !== null;
  }

  private curPending(): boolean {
    return (this.session as StudySession).pending;
  }

  private curFinished(): boolean {
    return (this.session as StudySession).finished;
  }

  private curMode(): string {
    return (this.session as StudySession).mode;
  }

  private curAnswerRating(): number {
    const a = this.curAnswer();
    return a === null ? 0 : a.rating;
  }

  private curChosenIndex(): number {
    const a = this.curAnswer();
    return a === null ? -1 : a.chosenIndex;
  }

  private curAnswerInput(): string {
    const a = this.curAnswer();
    return a === null ? '' : a.input;
  }

  private curAnswerKey(): string {
    const a = this.curAnswer();
    return a === null ? 'q' : `${a.chosenIndex}`;
  }

  private curFeedback(): string {
    const a = this.curAnswer();
    if (a === null) {
      return '';
    }
    if (a.rating === GOOD) {
      return '回答正确 · 认识';
    }
    const card = this.curCard();
    return `回答错误 · 正确答案：${card.options[card.answerIndex]}`;
  }

  private curNextLabel(): string {
    return this.allDoneOf(this.session as StudySession) ? '查看总结' : '下一词';
  }

  private curHintText(): string {
    const w = this.curItem().word;
    const first = w.length > 0 ? w.charAt(0).toUpperCase() : '';
    return `提示：首字母 ${first} · 共 ${w.length} 个字符`;
  }

  private curRememberRate(): number {
    return this.rememberRate(this.session as StudySession);
  }

  private async buildSession(): Promise<void> {
    this.loading = true;
    this.errorText = '';
    this.spellInput = '';
    this.autoSpokenKey = '';
    this.autoSpeakErrorShown = false;
    try {
      try {
        const snapshot = await AppServices.prefs.load();
        this.autoPlayAudio = snapshot.autoPlayAudio;
      } catch (e) {
        this.autoPlayAudio = true;
      }
      const now = Date.now();
      if (this.kind === KIND_NEW) {
        await this.buildNewSession(now);
      } else {
        await this.buildReviewSession(now);
      }
    } catch (e) {
      const err = e as Error;
      this.errorText = err.message !== undefined && err.message.length > 0 ? err.message : '加载学习内容失败';
      this.session = null;
    } finally {
      this.loading = false;
    }
    this.maybeAutoSpeak();
  }

  private async buildNewSession(now: number): Promise<void> {
    const prefs = await AppServices.prefs.load();
    const books: BookSummary[] = await AppServices.db.getBooks();
    if (books.length === 0) {
      this.errorText = '还没有词书，请先在「词书」页导入。';
      this.session = null;
      return;
    }
    let book = books.find((b: BookSummary) => b.id === prefs.activeBookId);
    if (book === undefined) {
      book = books[0];
    }
    const bookId = book.id;
    const entries: PlanEntry[] = await AppServices.db.getPlanEntries(bookId);
    const bookPlan: BookPlan = await AppServices.db.getBookPlan(bookId);
    const due = await AppServices.db.countDue(now);
    const today = buildTodayPlan(bookId, book.title, entries, bookPlan, due, now);
    const task = today.newTask;
    if (task === null) {
      this.errorText = '今日没有可开始的新学内容。';
      this.session = null;
      return;
    }
    const chunks: PlanChunk[] = buildChunks(entries, today.dailyLists);
    const chunk = chunks.find((c: PlanChunk) => c.listId === task.listId && c.label === task.chunkLabel);
    if (chunk === undefined) {
      this.errorText = '找不到对应的学习分段，请返回今日页重试。';
      this.session = null;
      return;
    }
    const items: StudyItem[] = [];
    for (const entry of chunk.entries) {
      if (entry.state === 0) {
        items.push(planEntryToStudyItem(entry, task.bookId, book.title));
      }
    }
    if (items.length === 0) {
      this.errorText = '这一段没有剩余的新词。';
      this.session = null;
      return;
    }
    const parts: string[] = [];
    if (chunk.unit !== null && chunk.unit.length > 0) {
      parts.push(chunk.unit);
    }
    parts.push(`剩余 ${items.length} 词`);
    const cards: StudyCard[] = items.map((item: StudyItem) => {
      const card: StudyCard = {
        item: item,
        options: [],
        answerIndex: -1,
      };
      return card;
    });
    this.session = {
      kind: KIND_NEW,
      mode: MODE_FLIP,
      title: `新学 · ${planChunkTitle(chunk)}`,
      subtitle: parts.join(' · '),
      cards: cards,
      index: 0,
      revealed: false,
      answers: new Map<number, CardAnswer>(),
      pending: false,
      finished: false,
    };
  }

  private async buildReviewSession(now: number): Promise<void> {
    const dueItems: StudyItem[] = await AppServices.db.getDueItems(now);
    if (dueItems.length === 0) {
      this.errorText = '目前没有到期需要复习的词。';
      this.session = null;
      return;
    }
    const mode = this.reviewMode;
    let cards: StudyCard[] = [];
    if (mode === MODE_CHOICE) {
      const pool: string[] = await AppServices.db.getAllMeanings();
      for (const item of dueItems) {
        const otherRaw: string[] = [];
        const seen = new Set<string>();
        for (const meaning of pool) {
          if (meaning.trim().length === 0) {
            continue;
          }
          if (meaning.toLowerCase() === item.meaning.toLowerCase()) {
            continue;
          }
          if (seen.has(meaning)) {
            continue;
          }
          seen.add(meaning);
          otherRaw.push(meaning);
        }
        const shuffledOther = shuffleStrings(otherRaw);
        const distractors = shuffledOther.length <= 3 ? shuffledOther : shuffledOther.slice(0, 3);
        const options = shuffleStrings(distractors.concat([item.meaning]));
        const card: StudyCard = {
          item: item,
          options: options,
          answerIndex: options.indexOf(item.meaning),
        };
        cards.push(card);
      }
    } else {
      for (const item of dueItems) {
        const card: StudyCard = {
          item: item,
          options: [],
          answerIndex: -1,
        };
        cards.push(card);
      }
    }
    this.session = {
      kind: KIND_REVIEW,
      mode: mode,
      title: `复习 · ${modeLabel(mode)}`,
      subtitle: `${cards.length} 个到期词`,
      cards: cards,
      index: 0,
      revealed: false,
      answers: new Map<number, CardAnswer>(),
      pending: false,
      finished: false,
    };
  }

  private applySessionAnimated(next: StudySession): void {
    this.getUIContext().animateTo(Motion.standard(MotionDuration.LOCAL), () => {
      this.session = next;
    });
    this.maybeAutoSpeak();
  }

  /**
   * 每张新词卡自动朗读一次：翻卡/选择进入即读，拼写提交答案后再读，避免提前报出答案。
   */
  private autoSpeakKeyOf(s: StudySession): string {
    if (s.finished || s.cards.length === 0 || s.index < 0 || s.index >= s.cards.length) {
      return '';
    }
    const card = s.cards[s.index];
    if (s.mode === MODE_SPELL) {
      return s.answers.has(card.item.entryId) ? `spell:${card.item.entryId}` : '';
    }
    return `${s.mode}:${card.item.entryId}`;
  }

  private maybeAutoSpeak(): void {
    if (!this.autoPlayAudio || this.loading) {
      return;
    }
    const s = this.session;
    if (s === null) {
      return;
    }
    const key = this.autoSpeakKeyOf(s);
    if (key.length === 0 || key === this.autoSpokenKey) {
      return;
    }
    this.autoSpokenKey = key;
    const word = s.cards[s.index].item.word;
    AppServices.tts.speak(word, (message: string) => {
      if (!this.autoSpeakErrorShown) {
        this.autoSpeakErrorShown = true;
        showToast(message);
      }
    });
  }

  private revealCard(): void {
    const s = this.session;
    if (s === null || s.pending || s.mode !== MODE_FLIP) {
      return;
    }
    const card = s.cards[s.index];
    if (this.answerOf(s, card.item.entryId) !== null) {
      return;
    }
    const next = this.copySession(s);
    next.revealed = true;
    this.applySessionAnimated(next);
  }

  private moveToNextUnansweredInPlace(s: StudySession): void {
    const total = s.cards.length;
    for (let step = 1; step <= total; step++) {
      const candidate = (s.index + step) % total;
      const entryId = s.cards[candidate].item.entryId;
      if (!s.answers.has(entryId)) {
        s.index = candidate;
        s.revealed = false;
        s.pending = false;
        return;
      }
    }
    s.pending = false;
  }

  private async rateCurrent(rating: number): Promise<void> {
    const s = this.session;
    if (s === null || s.pending || s.mode !== MODE_FLIP) {
      return;
    }
    const card = s.cards[s.index];
    const item = card.item;
    if (s.answers.has(item.entryId) || !s.revealed) {
      return;
    }
    const waiting = this.copySession(s);
    waiting.pending = true;
    this.session = waiting;
    try {
      await AppServices.db.applyRating(
        item.entryId, item.bookId, item.word, rating, 'flip', this.phaseOf(s.kind), Date.now()
      );
      const cur = this.session;
      if (cur === null) {
        return;
      }
      const next = this.copySession(cur);
      const ans: CardAnswer = {
        rating: rating,
        chosenIndex: -1,
        hasChosenIndex: false,
        input: '',
      };
      next.answers.set(item.entryId, ans);
      if (this.allDoneOf(next)) {
        next.finished = true;
        next.pending = false;
      } else {
        this.moveToNextUnansweredInPlace(next);
      }
      this.applySessionAnimated(next);
      this.onChanged();
    } catch (e) {
      const cur = this.session;
      if (cur !== null) {
        const back = this.copySession(cur);
        back.pending = false;
        this.session = back;
      }
      showToast('保存评分失败，请重试');
    }
  }

  private async chooseOption(optionIndex: number): Promise<void> {
    const s = this.session;
    if (s === null || s.pending || s.mode !== MODE_CHOICE) {
      return;
    }
    const card = s.cards[s.index];
    if (s.answers.has(card.item.entryId)) {
      return;
    }
    if (optionIndex < 0 || optionIndex >= card.options.length) {
      return;
    }
    const item = card.item;
    const correct = optionIndex === card.answerIndex;
    const rating = correct ? GOOD : AGAIN;
    const waiting = this.copySession(s);
    waiting.pending = true;
    this.session = waiting;
    try {
      await AppServices.db.applyRating(
        item.entryId, item.bookId, item.word, rating, 'choice', this.phaseOf(s.kind), Date.now()
      );
      const cur = this.session;
      if (cur === null) {
        return;
      }
      const next = this.copySession(cur);
      const ans: CardAnswer = {
        rating: rating,
        chosenIndex: optionIndex,
        hasChosenIndex: true,
        input: '',
      };
      next.answers.set(item.entryId, ans);
      next.pending = false;
      this.applySessionAnimated(next);
      this.onChanged();
    } catch (e) {
      const cur = this.session;
      if (cur !== null) {
        const back = this.copySession(cur);
        back.pending = false;
        this.session = back;
      }
      showToast('保存评分失败，请重试');
    }
  }

  private async submitSpelling(): Promise<void> {
    const s = this.session;
    if (s === null || s.pending || s.mode !== MODE_SPELL) {
      return;
    }
    const raw = this.spellInput;
    if (raw.trim().length === 0) {
      return;
    }
    const card = s.cards[s.index];
    if (s.answers.has(card.item.entryId)) {
      return;
    }
    const item = card.item;
    const correct = normalizeSpelling(raw) === normalizeSpelling(item.word);
    const rating = correct ? GOOD : AGAIN;
    const waiting = this.copySession(s);
    waiting.pending = true;
    this.session = waiting;
    try {
      await AppServices.db.applyRating(
        item.entryId, item.bookId, item.word, rating, 'spell', this.phaseOf(s.kind), Date.now()
      );
      const cur = this.session;
      if (cur === null) {
        return;
      }
      const next = this.copySession(cur);
      const ans: CardAnswer = {
        rating: rating,
        chosenIndex: -1,
        hasChosenIndex: false,
        input: raw.trim(),
      };
      next.answers.set(item.entryId, ans);
      next.pending = false;
      this.applySessionAnimated(next);
      this.onChanged();
    } catch (e) {
      const cur = this.session;
      if (cur !== null) {
        const back = this.copySession(cur);
        back.pending = false;
        this.session = back;
      }
      showToast('保存评分失败，请重试');
    }
  }

  private advanceAfterFeedback(): void {
    const s = this.session;
    if (s === null || s.pending) {
      return;
    }
    const card = s.cards[s.index];
    if (!s.answers.has(card.item.entryId)) {
      return;
    }
    const next = this.copySession(s);
    if (this.allDoneOf(next)) {
      next.finished = true;
      next.pending = false;
    } else {
      this.moveToNextUnansweredInPlace(next);
    }
    this.spellInput = '';
    this.applySessionAnimated(next);
  }

  private async toggleStar(): Promise<void> {
    const s = this.session;
    if (s === null) {
      return;
    }
    const entryId = s.cards[s.index].item.entryId;
    try {
      const starred = await AppServices.db.toggleStar(entryId);
      const cur = this.session;
      if (cur === null) {
        return;
      }
      const updatedCards: StudyCard[] = [];
      for (const card of cur.cards) {
        if (card.item.entryId === entryId) {
          const newItem: StudyItem = {
            entryId: card.item.entryId,
            bookId: card.item.bookId,
            bookTitle: card.item.bookTitle,
            listId: card.item.listId,
            listTitle: card.item.listTitle,
            unit: card.item.unit,
            no: card.item.no,
            ord: card.item.ord,
            word: card.item.word,
            phonetic: card.item.phonetic,
            meaning: card.item.meaning,
            derivative: card.item.derivative,
            parentNo: card.item.parentNo,
            starred: starred,
            state: card.item.state,
            reps: card.item.reps,
            lapses: card.item.lapses,
            stability: card.item.stability,
            difficulty: card.item.difficulty,
            dueAt: card.item.dueAt,
          };
          const newCard: StudyCard = {
            item: newItem,
            options: card.options,
            answerIndex: card.answerIndex,
          };
          updatedCards.push(newCard);
        } else {
          updatedCards.push(card);
        }
      }
      const next = this.copySession(cur);
      next.cards = updatedCards;
      this.session = next;
      this.onChanged();
    } catch (e) {
      showToast('操作失败，请重试');
    }
  }

  private speak(word: string): void {
    AppServices.tts.speak(word, (message: string) => {
      showToast(message);
    });
  }

  private goBack(): void {
    this.onExit();
  }

  private optionBg(idx: number, answerIndex: number, answer: CardAnswer | null): string {
    if (answer === null) {
      return colorsFor(this.themeKey).surface;
    }
    if (idx === answerIndex) {
      return colorsFor(this.themeKey).primarySoft;
    }
    if (idx === answer.chosenIndex) {
      return colorsFor(this.themeKey).dangerSoft;
    }
    return colorsFor(this.themeKey).surface;
  }

  private optionBorder(idx: number, answerIndex: number, answer: CardAnswer | null): string {
    if (answer === null) {
      return colorsFor(this.themeKey).border;
    }
    if (idx === answerIndex) {
      return colorsFor(this.themeKey).primary;
    }
    if (idx === answer.chosenIndex) {
      return colorsFor(this.themeKey).danger;
    }
    return colorsFor(this.themeKey).border;
  }

  private optionColor(idx: number, answerIndex: number, answer: CardAnswer | null): string {
    if (answer === null) {
      return colorsFor(this.themeKey).text;
    }
    if (idx === answerIndex) {
      return colorsFor(this.themeKey).primaryDark;
    }
    if (idx === answer.chosenIndex) {
      return colorsFor(this.themeKey).danger;
    }
    return colorsFor(this.themeKey).textSecondary;
  }

  @Builder
  TopBar() {
    Row() {
      Text('‹ 退出')
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(colorsFor(this.themeKey).primary)
        .padding({ left: 4, right: 10, top: 8, bottom: 8 })
        .clickEffect(Motion.pressButton())
        .onClick(() => {
          this.goBack();
        })
      Column() {
        Text(this.curSession().title)
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(colorsFor(this.themeKey).text)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.curSession().subtitle)
          .fontSize(11)
          .fontColor(colorsFor(this.themeKey).textSecondary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: 4 })

      if (!this.curFinished()) {
        Text(`${this.curSession().answers.size} / ${this.curSession().cards.length}`)
          .fontSize(13)
          .fontColor(colorsFor(this.themeKey).textSecondary)
          .margin({ left: 8 })
        Text(this.curItem().starred ? '★' : '☆')
          .fontSize(24)
          .fontColor(this.curItem().starred ? colorsFor(this.themeKey).star : colorsFor(this.themeKey).textSecondary)
          .padding({ left: 8, right: 4, top: 4, bottom: 4 })
          .animation(Motion.color())
          .clickEffect(Motion.pressButton())
          .onClick(() => {
            this.toggleStar();
          })
      }
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 8, bottom: 8 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  WordPanel() {
    Column() {
      Column() {
        if (this.curItem().derivative) {
          Text('派生词')
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor(colorsFor(this.themeKey).primaryDark)
            .backgroundColor(colorsFor(this.themeKey).badgeBg)
            .borderRadius(8)
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .margin({ bottom: 10 })
        }
        Text(this.curItem().word)
          .fontSize(this.wide ? 52 : 40)
          .fontWeight(FontWeight.Bold)
          .fontColor(colorsFor(this.themeKey).text)
          .textAlign(TextAlign.Center)
          .maxLines(3)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.curItem().phonetic !== null && (this.curItem().phonetic as string).length > 0) {
          Text(this.curItem().phonetic as string)
            .fontSize(15)
            .fontColor(colorsFor(this.themeKey).textSecondary)
            .margin({ top: 8 })
            .textAlign(TextAlign.Center)
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
      .padding({ top: 8, bottom: 8 })
      .clickEffect(Motion.pressCard())
      .onClick(() => {
        this.revealCard();
      })

      SpeakButton({
        word: this.curItem().word,
        onSpeak: (word: string) => {
          this.speak(word);
        }
      })
        .margin({ top: 4 })
      if (this.curAnswer() !== null) {
        Text(`已评：${ratingLabel(this.curAnswerRating())}`)
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor(colorsFor(this.themeKey).primaryDark)
          .backgroundColor(colorsFor(this.themeKey).primarySoft)
          .borderRadius(8)
          .padding({ left: 12, right: 12, top: 5, bottom: 5 })
          .margin({ top: 12 })
      } else if (!this.curRevealed()) {
        Text('点击卡片翻面')
          .fontSize(12)
          .fontColor(colorsFor(this.themeKey).textSecondary)
          .margin({ top: 12 })
      }
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .padding(18)
    .backgroundColor(colorsFor(this.themeKey).soft)
    .borderRadius(24)
  }

  @Builder
  MeaningPanel() {
    Column() {
      if (this.curRevealed()) {
        Column() {
          Text('词性及释义')
            .fontSize(11)
            .fontColor(colorsFor(this.themeKey).textSecondary)
          Text(this.curItem().meaning)
            .fontSize(this.wide ? 22 : 19)
            .lineHeight(this.wide ? 34 : 30)
            .fontColor(colorsFor(this.themeKey).text)
            .textAlign(TextAlign.Center)
            .margin({ top: 10 })
            .maxLines(16)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .transition(Motion.reveal())
      } else {
        Column() {
          Text('释义隐藏')
            .fontSize(18)
            .fontWeight(FontWeight.Medium)
            .fontColor(colorsFor(this.themeKey).textSecondary)
          Text('先努力回忆，再翻面核对')
            .fontSize(13)
            .fontColor(colorsFor(this.themeKey).textSecondary)
            .margin({ top: 8 })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .transition(Motion.reveal())
      }
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .padding(20)
    .backgroundColor(this.curRevealed() ? colorsFor(this.themeKey).meaningRevealedBg : colorsFor(this.themeKey).meaningHiddenBg)
    .borderRadius(24)
    .border({ width: 1, color: colorsFor(this.themeKey).cardBorder })
    .shadow({ radius: 20, color: colorsFor(this.themeKey).cardShadow, offsetX: 0, offsetY: 8 })
    .animation(Motion.color())
  }

  @Builder
  FlipBottom() {
    Column() {
      if (this.curAnswer() !== null) {
        Row() {
          Text(`已评：${ratingLabel(this.curAnswerRating())} · ${ratingHint(this.curAnswerRating())}`)
            .fontSize(12)
            .fontColor(colorsFor(this.themeKey).textSecondary)
            .layoutWeight(1)
          GhostButton({
            label: '下一词 →',
            heightVp: 42,
            onTap: () => {
              this.advanceAfterFeedback();
            }
          })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .transition(Motion.reveal())
      } else if (!this.curRevealed()) {
        Row() {
          PrimaryButton({
            label: '显示释义',
            heightVp: 50,
            onTap: () => {
              this.revealCard();
            }
          })
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .transition(Motion.reveal())
      } else {
        Row({ space: 10 }) {
          Column() {
            Text('忘记')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(colorsFor(this.themeKey).danger)
            Text(daysText(this.curItem(), AGAIN))
              .fontSize(10)
              .fontColor(colorsFor(this.themeKey).danger)
              .textAlign(TextAlign.Center)
              .maxLines(2)
              .margin({ top: 3 })
          }
          .layoutWeight(1)
          .padding({ left: 4, right: 4, top: 12, bottom: 12 })
          .backgroundColor(colorsFor(this.themeKey).dangerSoft)
          .borderRadius(16)
          .opacity(this.curPending() ? 0.55 : 1)
          .animation(Motion.standard(MotionDuration.SMALL))
          .clickEffect(Motion.pressCard())
          .onClick(() => {
            this.rateCurrent(AGAIN);
          })

          Column() {
            Text('模糊')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(colorsFor(this.themeKey).amber)
            Text(daysText(this.curItem(), HARD))
              .fontSize(10)
              .fontColor(colorsFor(this.themeKey).amber)
              .textAlign(TextAlign.Center)
              .maxLines(2)
              .margin({ top: 3 })
          }
          .layoutWeight(1)
          .padding({ left: 4, right: 4, top: 12, bottom: 12 })
          .backgroundColor(colorsFor(this.themeKey).amberSoft)
          .borderRadius(16)
          .opacity(this.curPending() ? 0.55 : 1)
          .animation(Motion.standard(MotionDuration.SMALL))
          .clickEffect(Motion.pressCard())
          .onClick(() => {
            this.rateCurrent(HARD);
          })

          Column() {
            Text('认识')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(colorsFor(this.themeKey).primaryDark)
            Text(daysText(this.curItem(), GOOD))
              .fontSize(10)
              .fontColor(colorsFor(this.themeKey).primaryDark)
              .textAlign(TextAlign.Center)
              .maxLines(2)
              .margin({ top: 3 })
          }
          .layoutWeight(1)
          .padding({ left: 4, right: 4, top: 12, bottom: 12 })
          .backgroundColor(colorsFor(this.themeKey).primarySoft)
          .borderRadius(16)
          .opacity(this.curPending() ? 0.55 : 1)
          .animation(Motion.standard(MotionDuration.SMALL))
          .clickEffect(Motion.pressCard())
          .onClick(() => {
            this.rateCurrent(GOOD);
          })
        }
        .width('100%')
        .transition(Motion.reveal())
      }
    }
    .width('100%')
    .padding({ left: 18, right: 18, top: 6, bottom: 16 })
  }

  @Builder
  FlipBody() {
    Column() {
      if (this.wide) {
        Row({ space: 16 }) {
          Column() {
            this.WordPanel()
          }
          .layoutWeight(1)
          .height('100%')

          Column() {
            this.MeaningPanel()
          }
          .layoutWeight(1)
          .height('100%')
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 20, right: 20, top: 8, bottom: 8 })
        .alignItems(VerticalAlign.Top)
      } else {
        Column({ space: 12 }) {
          Column() {
            this.WordPanel()
          }
          .width('100%')
          .layoutWeight(1)

          Column() {
            this.MeaningPanel()
          }
          .width('100%')
          .layoutWeight(1)
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 16, right: 16, top: 8, bottom: 4 })
      }
      this.FlipBottom()
    }
    .width('100%')
    .layoutWeight(1)
  }

  @Builder
  ChoiceBody() {
    Scroll() {
      Column() {
        Text('选出正确释义')
          .fontSize(12)
          .fontColor(colorsFor(this.themeKey).textSecondary)
        Text(this.curItem().word)
          .fontSize(36)
          .fontWeight(FontWeight.Bold)
          .fontColor(colorsFor(this.themeKey).text)
          .textAlign(TextAlign.Center)
          .margin({ top: 8 })
        if (this.curItem().phonetic !== null && (this.curItem().phonetic as string).length > 0) {
          Text(this.curItem().phonetic as string)
            .fontSize(14)
            .fontColor(colorsFor(this.themeKey).textSecondary)
            .margin({ top: 4 })
        }
        SpeakButton({
          word: this.curItem().word,
          onSpeak: (word: string) => {
            this.speak(word);
          }
        })
          .margin({ top: 10 })

        Column({ space: 10 }) {
          ForEach(this.curCard().options, (option: string, idx: number) => {
            Row() {
              Text('ABCD'.charAt(idx))
                .fontSize(13)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.optionColor(idx, this.curCard().answerIndex, this.curAnswer()))
                .width(26)
                .height(26)
                .textAlign(TextAlign.Center)
                .backgroundColor(colorsFor(this.themeKey).letterBg)
                .borderRadius(13)
              Text(option)
                .fontSize(15)
                .lineHeight(22)
                .fontColor(this.optionColor(idx, this.curCard().answerIndex, this.curAnswer()))
                .layoutWeight(1)
                .margin({ left: 12 })
            }
            .width('100%')
            .padding({ left: 14, right: 14, top: 14, bottom: 14 })
            .backgroundColor(this.optionBg(idx, this.curCard().answerIndex, this.curAnswer()))
            .borderRadius(16)
            .border({
              width: 1.5,
              color: this.optionBorder(idx, this.curCard().answerIndex, this.curAnswer())
            })
            .alignItems(VerticalAlign.Center)
            .animation(Motion.color())
            .clickEffect(Motion.pressCard())
            .onClick(() => {
              this.chooseOption(idx);
            })
          }, (option: string, idx: number) => `${this.curItem().entryId}-${idx}-${this.curAnswerKey()}`)
        }
        .width('100%')
        .margin({ top: 20 })

        if (this.curAnswer() !== null) {
          Column() {
            Text(this.curFeedback())
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .lineHeight(22)
              .fontColor(this.curAnswerRating() === GOOD ? colorsFor(this.themeKey).primary : colorsFor(this.themeKey).danger)
              .textAlign(TextAlign.Center)
              .margin({ top: 18 })
            if (this.curAnswerRating() === AGAIN) {
              Text('已收进生词本')
                .fontSize(12)
                .fontColor(colorsFor(this.themeKey).textSecondary)
                .margin({ top: 4 })
            }
            PrimaryButton({
              label: this.curNextLabel(),
              heightVp: 50,
              onTap: () => {
                this.advanceAfterFeedback();
              }
            })
              .margin({ top: 16 })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center)
          .transition(Motion.reveal())
        }
      }
      .width('100%')
      .constraintSize({ maxWidth: 680 })
      .alignItems(HorizontalAlign.Center)
      .padding({ left: 20, right: 20, top: 20, bottom: 24 })
    }
    .layoutWeight(1)
    .width('100%')
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
  }

  @Builder
  SpellBody() {
    Scroll() {
      Column() {
        Text('根据释义拼出单词')
          .fontSize(12)
          .fontColor(colorsFor(this.themeKey).textSecondary)
        Text(this.curItem().meaning)
          .fontSize(21)
          .lineHeight(32)
          .fontColor(colorsFor(this.themeKey).text)
          .textAlign(TextAlign.Center)
          .margin({ top: 14 })
        Text(this.curHintText())
          .fontSize(12)
          .fontColor(colorsFor(this.themeKey).textSecondary)
          .margin({ top: 10 })

        if (this.curAnswer() === null) {
          TextInput({ placeholder: '拼写单词', text: this.spellInput })
            .type(InputType.Normal)
            .enterKeyType(EnterKeyType.Done)
            .fontSize(20)
            .fontColor(colorsFor(this.themeKey).text)
            .placeholderColor(colorsFor(this.themeKey).textSecondary)
            .height(54)
            .backgroundColor(colorsFor(this.themeKey).surface)
            .borderRadius(16)
            .border({ width: 1.5, color: colorsFor(this.themeKey).border })
            .padding({ left: 16, right: 16 })
            .enabled(!this.curPending())
            .onChange((value: string) => {
              this.spellInput = value;
            })
            .onSubmit(() => {
              this.submitSpelling();
            })
            .margin({ top: 24 })
            .constraintSize({ maxWidth: 520 })
            .width('100%')

          Column() {
            PrimaryButton({
              label: '提交',
              usable: this.spellInput.trim().length > 0 && !this.curPending(),
              heightVp: 50,
              fullWidth: true,
              onTap: () => {
                this.submitSpelling();
              }
            })
          }
          .width('100%')
          .constraintSize({ maxWidth: 520 })
          .margin({ top: 14 })
        } else {
          Column() {
            Text(this.curAnswerRating() === GOOD ? '拼写正确 · 认识' : '拼写错误 · 忘记（已收进生词本）')
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.curAnswerRating() === GOOD ? colorsFor(this.themeKey).primary : colorsFor(this.themeKey).danger)
              .margin({ top: 22 })
            Text(this.curItem().word)
              .fontSize(34)
              .fontWeight(FontWeight.Bold)
              .fontColor(colorsFor(this.themeKey).text)
              .margin({ top: 10 })
            SpeakButton({
              word: this.curItem().word,
              onSpeak: (word: string) => {
                this.speak(word);
              }
            })
              .margin({ top: 8 })
            if (this.curAnswerRating() !== GOOD) {
              Text(`你的拼写：${this.curAnswerInput()}`)
                .fontSize(13)
                .fontColor(colorsFor(this.themeKey).textSecondary)
                .margin({ top: 6 })
            }
            PrimaryButton({
              label: this.curNextLabel(),
              heightVp: 48,
              onTap: () => {
                this.advanceAfterFeedback();
              }
            })
              .margin({ top: 14 })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center)
          .transition(Motion.reveal())
        }
      }
      .width('100%')
      .constraintSize({ maxWidth: 680 })
      .alignItems(HorizontalAlign.Center)
      .padding({ left: 20, right: 20, top: 24, bottom: 28 })
    }
    .layoutWeight(1)
    .width('100%')
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
  }

  @Builder
  Summary() {
    Column() {
      Column() {
        Text('本轮完成')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor(colorsFor(this.themeKey).text)
        Text(this.curSession().title)
          .fontSize(13)
          .fontColor(colorsFor(this.themeKey).textSecondary)
          .margin({ top: 6 })
          .textAlign(TextAlign.Center)

        Row({ space: 10 }) {
          Column() {
            Text(this.countOf(this.curSession(), GOOD).toString())
              .fontSize(26)
              .fontWeight(FontWeight.Bold)
              .fontColor(colorsFor(this.themeKey).primaryDark)
            Text('认识')
              .fontSize(13)
              .fontColor(colorsFor(this.themeKey).primaryDark)
              .margin({ top: 2 })
          }
          .layoutWeight(1)
          .padding({ top: 14, bottom: 14 })
          .backgroundColor(colorsFor(this.themeKey).primarySoft)
          .borderRadius(16)

          Column() {
            Text(this.countOf(this.curSession(), HARD).toString())
              .fontSize(26)
              .fontWeight(FontWeight.Bold)
              .fontColor(colorsFor(this.themeKey).amber)
            Text('模糊')
              .fontSize(13)
              .fontColor(colorsFor(this.themeKey).amber)
              .margin({ top: 2 })
          }
          .layoutWeight(1)
          .padding({ top: 14, bottom: 14 })
          .backgroundColor(colorsFor(this.themeKey).amberSoft)
          .borderRadius(16)

          Column() {
            Text(this.countOf(this.curSession(), AGAIN).toString())
              .fontSize(26)
              .fontWeight(FontWeight.Bold)
              .fontColor(colorsFor(this.themeKey).danger)
            Text('忘记')
              .fontSize(13)
              .fontColor(colorsFor(this.themeKey).danger)
              .margin({ top: 2 })
          }
          .layoutWeight(1)
          .padding({ top: 14, bottom: 14 })
          .backgroundColor(colorsFor(this.themeKey).dangerSoft)
          .borderRadius(16)
        }
        .width('100%')
        .margin({ top: 20 })

        Divider()
          .color(colorsFor(this.themeKey).border)
          .margin({ top: 16, bottom: 14 })

        Text(`共 ${this.curSession().cards.length} 词 · 记住比例 ${this.curRememberRate()}%`)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(colorsFor(this.themeKey).text)
        if (this.countOf(this.curSession(), AGAIN) > 0) {
          Text(`评过「忘记」的 ${this.countOf(this.curSession(), AGAIN)} 个词已自动收进生词本`)
            .fontSize(12)
            .fontColor(colorsFor(this.themeKey).textSecondary)
            .textAlign(TextAlign.Center)
            .margin({ top: 6 })
        }
        PrimaryButton({
          label: '完成 · 返回今日',
          heightVp: 50,
          fullWidth: true,
          onTap: () => {
            this.goBack();
          }
        })
          .margin({ top: 22 })
      }
      .width('100%')
      .constraintSize({ maxWidth: 620 })
      .padding({ left: 24, right: 24, top: 26, bottom: 24 })
      .backgroundColor(colorsFor(this.themeKey).soft)
      .borderRadius(28)
      .border({ width: 1, color: colorsFor(this.themeKey).cardBorder })
      .shadow({ radius: 28, color: colorsFor(this.themeKey).summaryShadow, offsetX: 0, offsetY: 10 })
      .alignItems(HorizontalAlign.Center)
      .transition(Motion.cardEntry())
    }
    .layoutWeight(1)
    .width('100%')
    .padding({ left: 20, right: 20, top: 12, bottom: 20 })
    .justifyContent(FlexAlign.Center)
  }

  private countOf(s: StudySession, rating: number): number {
    let count = 0;
    s.answers.forEach((value: CardAnswer) => {
      if (value.rating === rating) {
        count++;
      }
    });
    return count;
  }

  private rememberRate(s: StudySession): number {
    const total = s.cards.length;
    if (total === 0) {
      return 0;
    }
    return Math.floor((total - this.countOf(s, AGAIN)) * 100 / total);
  }

  build() {
    Column() {
      if (this.loading) {
        Column() {
          LoadingProgress()
            .width(36)
            .height(36)
            .color(colorsFor(this.themeKey).primary)
          Text('正在准备学习内容…')
            .fontSize(13)
            .fontColor(colorsFor(this.themeKey).textSecondary)
            .margin({ top: 10 })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
      } else if (this.session === null) {
        Column() {
          Text('暂时无法开始')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor(colorsFor(this.themeKey).text)
          Text(this.errorText.length > 0 ? this.errorText : '没有可学习的内容。')
            .fontSize(14)
            .lineHeight(22)
            .fontColor(colorsFor(this.themeKey).textSecondary)
            .textAlign(TextAlign.Center)
            .margin({ top: 10 })
          PrimaryButton({
            label: '返回今日',
            heightVp: 48,
            onTap: () => {
              this.goBack();
            }
          })
            .margin({ top: 20 })
        }
        .width('100%')
        .height('100%')
        .padding({ left: 24, right: 24 })
        .justifyContent(FlexAlign.Center)
      } else {
        this.TopBar()
        if (!(this.session as StudySession).finished) {
          ProgressLine({
            ratio: (this.session as StudySession).answers.size /
              Math.max(1, (this.session as StudySession).cards.length),
            barHeight: 5
          })
        }
        if ((this.session as StudySession).finished) {
          this.Summary()
        } else if ((this.session as StudySession).mode === MODE_FLIP) {
          this.FlipBody()
        } else if ((this.session as StudySession).mode === MODE_CHOICE) {
          this.ChoiceBody()
        } else {
          this.SpellBody()
        }
      }
    }
    .width('100%')
    .height('100%')
    .onAreaChange((_oldValue: Area, newValue: Area) => {
      const w = widthOf(newValue.width);
      if (w > 0) {
        this.wide = w >= 720;
      }
    })
  }
}
