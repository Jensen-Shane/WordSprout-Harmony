import {
  BookPlan,
  BookSummary,
  MODE_CHOICE,
  MODE_FLIP,
  MODE_SPELL,
  KIND_NEW,
  KIND_REVIEW,
  LockedTask,
  NewTask,
  PlanEntry,
  TodayPlan,
  modeLabel,
} from '../model/Models';
import { AppServices } from '../AppServices';
import {
  buildTodayPlan,
  dailyListsLabel,
} from '../study/Planner';
import {
  dayOfMonthOfEpochDay,
  epochDayOfMs,
  localMidnightMs,
  monthOfEpochDay,
  weekdayLabel,
  yearOfEpochDay,
} from '../study/DateUtil';
import {
  ChipButton,
  EmptyStateView,
  PageHeader,
  PrimaryButton,
  ProgressLine,
  widthOf,
} from './Common';
import { colorsFor } from '../theme/Theme';

function formatMonthDay(epochDay: number): string {
  return `${monthOfEpochDay(epochDay)}月${dayOfMonthOfEpochDay(epochDay)}日`;
}

function formatFullChineseDate(epochDay: number): string {
  return `${yearOfEpochDay(epochDay)}年${monthOfEpochDay(epochDay)}月${dayOfMonthOfEpochDay(epochDay)}日`;
}

function todayHeaderText(): string {
  const now = Date.now();
  const d = new Date(now);
  const epochDay = epochDayOfMs(now);
  return `${d.getMonth() + 1}月${d.getDate()}日 · ${weekdayLabel(epochDay)}`;
}

@Component
export struct TodayView {
  @StorageProp('wsThemeKey') themeKey: string = '';
  @Prop books: BookSummary[] = [];
  @Prop activeBookId: number = -1;
  @Prop reviewMode: string = MODE_FLIP;
  @Prop @Watch('onDepsChanged') revision: number = 0;
  @Prop bottomInset: number = 0;
  onGoBooks: () => void = () => {};
  onSwitchBook: (bookId: number) => void = () => {};
  onChangeReviewMode: (mode: string) => void = () => {};
  onChanged: () => void = () => {};
  onStartStudy: (kind: string, mode: string) => void = () => {};

  @State plan: TodayPlan | null = null;
  @State loading: boolean = false;
  @State wide: boolean = false;
  @State entered: boolean = false;

  aboutToAppear(): void {
    this.loadPlan();
  }

  onDepsChanged(): void {
    this.loadPlan();
  }

  private getPlan(): TodayPlan {
    return this.plan as TodayPlan;
  }

  private activeBookTitle(): string {
    const book = this.books.find((b: BookSummary) => b.id === this.activeBookId);
    return book !== undefined ? book.title : '';
  }

  private async loadPlan(): Promise<void> {
    const bookId = this.activeBookId;
    if (bookId < 0) {
      this.plan = null;
      this.loading = false;
      return;
    }
    this.loading = true;
    try {
      const allBooks = await AppServices.db.getBooks();
      const book = allBooks.find((b: BookSummary) => b.id === bookId);
      if (book === undefined) {
        this.plan = null;
        return;
      }
      const entries: PlanEntry[] = await AppServices.db.getPlanEntries(bookId);
      const bookPlan: BookPlan = await AppServices.db.getBookPlan(bookId);
      const now = Date.now();
      const due = await AppServices.db.countDue(now);
      const computed = buildTodayPlan(bookId, book.title, entries, bookPlan, due, now);
      if (this.activeBookId === bookId) {
        this.plan = computed;
        if (!this.entered) {
          setTimeout(() => {
            animateTo({ duration: 360, curve: Curve.EaseOut }, () => {
              this.entered = true;
            });
          }, 30);
        }
      }
    } catch (e) {
      this.plan = null;
    } finally {
      this.loading = false;
    }
  }

  private async applyDailyLists(value: number): Promise<void> {
    const plan = this.plan;
    if (plan === null || plan.activeBookId === null) {
      return;
    }
    if (Math.abs(plan.dailyLists - value) < 0.01) {
      return;
    }
    try {
      await AppServices.db.setDailyLists(plan.activeBookId, value);
      await this.loadPlan();
      this.onChanged();
    } catch (e) {
      this.onChanged();
    }
  }

  private async applyTargetDate(epochDay: number): Promise<void> {
    const plan = this.plan;
    if (plan === null || plan.activeBookId === null) {
      return;
    }
    try {
      await AppServices.db.setTargetEpochDay(plan.activeBookId, epochDay);
      await this.loadPlan();
      this.onChanged();
    } catch (e) {
      this.onChanged();
    }
  }

  private async clearTargetDate(): Promise<void> {
    const plan = this.plan;
    if (plan === null || plan.activeBookId === null) {
      return;
    }
    try {
      await AppServices.db.setTargetEpochDay(plan.activeBookId, null);
      await this.loadPlan();
      this.onChanged();
    } catch (e) {
      this.onChanged();
    }
  }

  private openTargetPicker(): void {
    const plan = this.plan;
    if (plan === null) {
      return;
    }
    const today = plan.todayEpochDay;
    const selectedDay = plan.targetEpochDay !== null ? plan.targetEpochDay : today;
    DatePickerDialog.show({
      start: new Date(localMidnightMs(today)),
      end: new Date(localMidnightMs(today + 365 * 3)),
      selected: new Date(localMidnightMs(selectedDay)),
      onDateAccept: (value: Date) => {
        const epoch = epochDayOfMs(value.getTime());
        this.applyTargetDate(Math.max(epoch, today));
      }
    });
  }

  private reviewModeHint(): string {
    if (this.reviewMode === MODE_CHOICE) {
      return '从释义选项中选出正确的一项：对 = 认识，错 = 忘记。';
    }
    if (this.reviewMode === MODE_SPELL) {
      return '根据释义拼出单词：对 = 认识，错 = 忘记。';
    }
    return '先回忆，再翻面评分：忘记 / 模糊 / 认识。';
  }

  @Builder
  NewPane() {
    Column() {
      Row() {
        Text('今日新学')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(colorsFor(this.themeKey).text)
        Blank()
        if (this.activeBookTitle().length > 0) {
          Text(this.activeBookTitle())
            .fontSize(12)
            .fontColor(colorsFor(this.themeKey).textSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ left: 12 })
            .constraintSize({ maxWidth: 210 })
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .margin({ bottom: 14 })

      if (this.getPlan().bookFinished) {
        Text('这本词书的新词已全部学完')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(colorsFor(this.themeKey).text)
        Text('到期复习照常进行；也可以在「词书」导入新的词书继续学习。')
          .fontSize(13)
          .lineHeight(20)
          .fontColor(colorsFor(this.themeKey).textSecondary)
          .margin({ top: 8 })
      } else if (this.getPlan().newTask !== null) {
        this.NewTaskBlock(this.getPlan().newTask as NewTask)
      } else if (this.getPlan().lockedNext !== null) {
        this.LockedBlock(this.getPlan().lockedNext as LockedTask)
      } else {
        Text('暂无新学内容')
          .fontSize(16)
          .fontColor(colorsFor(this.themeKey).textSecondary)
      }

      Divider()
        .color(colorsFor(this.themeKey).border)
        .margin({ top: 18, bottom: 14 })

      Text('每日新学')
        .fontSize(12)
        .fontColor(colorsFor(this.themeKey).textSecondary)
      Row({ space: 8 }) {
        ChipButton({
          label: dailyListsLabel(0.5),
          selected: Math.abs(this.getPlan().dailyLists - 0.5) < 0.01,
          onTap: () => {
            this.applyDailyLists(0.5);
          }
        })
        ChipButton({
          label: dailyListsLabel(1.0),
          selected: Math.abs(this.getPlan().dailyLists - 1.0) < 0.01,
          onTap: () => {
            this.applyDailyLists(1.0);
          }
        })
        ChipButton({
          label: dailyListsLabel(2.0),
          selected: Math.abs(this.getPlan().dailyLists - 2.0) < 0.01,
          onTap: () => {
            this.applyDailyLists(2.0);
          }
        })
      }
      .margin({ top: 8 })

      Row() {
        Text('目标日期')
          .fontSize(12)
          .fontColor(colorsFor(this.themeKey).textSecondary)
        Text(this.getPlan().targetEpochDay !== null ?
          formatFullChineseDate(this.getPlan().targetEpochDay as number) : '未设置')
          .fontSize(14)
          .fontColor(colorsFor(this.themeKey).text)
          .margin({ left: 10 })
        Blank()
        if (this.getPlan().activeBookId !== null) {
          if (this.getPlan().targetEpochDay !== null) {
            Text('清除')
              .fontSize(13)
              .fontColor(colorsFor(this.themeKey).textSecondary)
              .padding({ left: 10, right: 10, top: 8, bottom: 8 })
              .onClick(() => {
                this.clearTargetDate();
              })
          }
          Text(this.getPlan().targetEpochDay === null ? '设置' : '修改')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(colorsFor(this.themeKey).primary)
            .padding({ left: 10, right: 4, top: 8, bottom: 8 })
            .onClick(() => {
              this.openTargetPicker();
            })
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .margin({ top: 10 })

      if (!this.getPlan().bookFinished && this.getPlan().estimatedFinishEpochDay !== null) {
        Text(this.estimateText())
          .fontSize(12)
          .lineHeight(18)
          .fontColor(this.estimateLate() ? colorsFor(this.themeKey).danger : colorsFor(this.themeKey).textSecondary)
          .margin({ top: 2 })
      } else if (this.getPlan().bookFinished) {
        Text('这本词书的新词已全部学完，无需再安排新学计划。')
          .fontSize(12)
          .lineHeight(18)
          .fontColor(colorsFor(this.themeKey).textSecondary)
          .margin({ top: 2 })
      }
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding(22)
    .backgroundColor(colorsFor(this.themeKey).soft)
    .borderRadius(24)
  }

  private estimateLate(): boolean {
    const plan = this.plan;
    if (plan === null || plan.targetEpochDay === null || plan.estimatedFinishEpochDay === null) {
      return false;
    }
    return plan.estimatedFinishEpochDay > plan.targetEpochDay;
  }

  private estimateText(): string {
    const plan = this.plan;
    if (plan === null || plan.estimatedFinishEpochDay === null) {
      return '';
    }
    const estimate = plan.estimatedFinishEpochDay;
    if (plan.targetEpochDay === null) {
      return `按当前进度预计 ${formatMonthDay(estimate)} 学完新词`;
    }
    const lateDays = estimate - plan.targetEpochDay;
    if (lateDays > 0) {
      return `按当前进度预计 ${formatMonthDay(estimate)} 学完新词（比目标晚 ${lateDays} 天）`;
    }
    if (lateDays === 0) {
      return `按当前进度预计 ${formatMonthDay(estimate)} 学完新词（正好赶上目标）`;
    }
    return `按当前进度预计 ${formatMonthDay(estimate)} 学完新词（比目标早 ${-lateDays} 天）`;
  }

  @Builder
  NewTaskBlock(task: NewTask) {
    Row() {
      Text(task.listTitle)
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(colorsFor(this.themeKey).text)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
      if (task.chunkLabel !== null) {
        Text(task.chunkLabel)
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor(colorsFor(this.themeKey).primaryDark)
          .backgroundColor(colorsFor(this.themeKey).badgeBg)
          .borderRadius(8)
          .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .margin({ left: 8 })
      }
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    if (task.unit !== null && task.unit.length > 0) {
      Text(task.unit)
        .fontSize(12)
        .fontColor(colorsFor(this.themeKey).primary)
        .margin({ top: 2 })
    }
    Text(`剩余 ${task.remainingCount} 词 · 本段共 ${task.totalCount} 词`)
      .fontSize(15)
      .fontColor(colorsFor(this.themeKey).text)
      .margin({ top: 10 })
    ProgressLine({
      ratio: task.totalCount > 0 ? task.learnedCount / task.totalCount : 0,
      barHeight: 8
    })
      .margin({ top: 10 })
    Text(`已学 ${task.learnedCount} / ${task.totalCount}`)
      .fontSize(12)
      .fontColor(colorsFor(this.themeKey).textSecondary)
      .margin({ top: 6 })
    if (task.extraUnlockAfterCurrent > 0 && task.nextChunkTitle !== null) {
      Text(`完成本段后，今天还可继续：${task.nextChunkTitle}`)
        .fontSize(12)
        .lineHeight(18)
        .fontColor(colorsFor(this.themeKey).primary)
        .margin({ top: 6 })
    }
    PrimaryButton({
      label: task.learnedCount > 0 ? '继续新学' : '开始新学',
      heightVp: 50,
      fullWidth: true,
      onTap: () => {
        this.onStartStudy(KIND_NEW, MODE_FLIP);
      }
    })
      .margin({ top: 16 })
  }

  @Builder
  LockedBlock(locked: LockedTask) {
    Text('今日新学已完成')
      .fontSize(20)
      .fontWeight(FontWeight.Bold)
      .fontColor(colorsFor(this.themeKey).text)
    Text(this.lockedNextTitle(locked))
      .fontSize(15)
      .lineHeight(23)
      .fontColor(colorsFor(this.themeKey).text)
      .margin({ top: 8 })
    if (locked.unit !== null && locked.unit.length > 0) {
      Text(locked.unit)
        .fontSize(12)
        .fontColor(colorsFor(this.themeKey).primary)
        .margin({ top: 4 })
    }
    Text('今日额度已用完，保持节奏即可；到期复习照常进行。')
      .fontSize(13)
      .lineHeight(20)
      .fontColor(colorsFor(this.themeKey).textSecondary)
      .margin({ top: 8 })
  }

  private lockedNextTitle(locked: LockedTask): string {
    let label = locked.listTitle;
    if (locked.chunkLabel !== null) {
      label = `${label} · ${locked.chunkLabel}`;
    }
    return `明天继续：${label}（还剩 ${locked.remainingCount} 词）`;
  }

  @Builder
  ReviewPane() {
    Column() {
      Text('今日复习')
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor(colorsFor(this.themeKey).text)
        .width('100%')
      Row() {
        Text(this.getPlan().dueCount.toString())
          .fontSize(40)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.getPlan().dueCount > 0 ? colorsFor(this.themeKey).primary : colorsFor(this.themeKey).textSecondary)
        Text(this.getPlan().dueCount > 0 ? '个词到期' : '暂无到期')
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(colorsFor(this.themeKey).textSecondary)
          .margin({ left: 8, bottom: 9 })
      }
      .alignItems(VerticalAlign.Bottom)
      .margin({ top: 10 })
      Text('到期复习不设上限，今天没做完会一直顺延。')
        .fontSize(12)
        .lineHeight(18)
        .fontColor(colorsFor(this.themeKey).textSecondary)
        .margin({ top: 6 })
        .width('100%')

      Text('复习方式')
        .fontSize(12)
        .fontColor(colorsFor(this.themeKey).textSecondary)
        .width('100%')
        .margin({ top: 18 })
      Row({ space: 8 }) {
        ChipButton({
          label: modeLabel(MODE_FLIP),
          selected: this.reviewMode === MODE_FLIP,
          onTap: () => {
            this.onChangeReviewMode(MODE_FLIP);
          }
        })
        ChipButton({
          label: modeLabel(MODE_CHOICE),
          selected: this.reviewMode === MODE_CHOICE,
          onTap: () => {
            this.onChangeReviewMode(MODE_CHOICE);
          }
        })
        ChipButton({
          label: modeLabel(MODE_SPELL),
          selected: this.reviewMode === MODE_SPELL,
          onTap: () => {
            this.onChangeReviewMode(MODE_SPELL);
          }
        })
      }
      .margin({ top: 8 })

      Text(this.reviewModeHint())
        .fontSize(12)
        .lineHeight(18)
        .fontColor(colorsFor(this.themeKey).textSecondary)
        .width('100%')
        .margin({ top: 8 })

      PrimaryButton({
        label: this.getPlan().dueCount > 0 ? '开始复习' : '暂无到期复习',
        usable: this.getPlan().dueCount > 0,
        heightVp: 50,
        fullWidth: true,
        onTap: () => {
          this.onStartStudy(KIND_REVIEW, this.reviewMode);
        }
      })
        .margin({ top: 18 })

      Text(`今日已新学 ${this.getPlan().newDoneToday} 词 · 复习覆盖所有词书`)
        .fontSize(12)
        .lineHeight(18)
        .fontColor(colorsFor(this.themeKey).textSecondary)
        .width('100%')
        .margin({ top: 12 })
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding(22)
    .backgroundColor(colorsFor(this.themeKey).soft)
    .borderRadius(24)
  }

  build() {
    Column() {
      Column() {
        PageHeader({ title: '今日', rightText: todayHeaderText() })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 18, bottom: 10 })

      if (this.books.length === 0) {
        EmptyStateView({
          iconText: '词',
          title: '先导入一本词书',
          body: '词库目前是空的。导入按规范整理好的词书文件后，今天的学习计划会出现在这里。',
          actionLabel: '去导入词书',
          onAction: () => {
            this.onGoBooks();
          }
        })
          .layoutWeight(1)
          .padding({ bottom: this.bottomInset })
      } else if (this.plan === null) {
        Column() {
          LoadingProgress()
            .width(36)
            .height(36)
            .color(colorsFor(this.themeKey).primary)
          Text('正在准备今日计划…')
            .fontSize(13)
            .fontColor(colorsFor(this.themeKey).textSecondary)
            .margin({ top: 10 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding({ bottom: this.bottomInset })
      } else {
        if (this.books.length > 1) {
          Scroll() {
            Row({ space: 8 }) {
              Text('新学词书')
                .fontSize(12)
                .fontColor(colorsFor(this.themeKey).textSecondary)
                .margin({ right: 4 })
              ForEach(this.books, (book: BookSummary) => {
                ChipButton({
                  label: book.title,
                  selected: book.id === this.getPlan().activeBookId,
                  onTap: () => {
                    this.onSwitchBook(book.id);
                  }
                })
              }, (book: BookSummary) => book.id.toString())
            }
            .padding({ left: 20, right: 20 })
            .alignItems(VerticalAlign.Center)
          }
          .scrollable(ScrollDirection.Horizontal)
          .scrollBar(BarState.Off)
          .width('100%')
          .margin({ bottom: 8 })
        }

        if (this.wide) {
          Row({ space: 18 }) {
            Scroll() {
              this.NewPane()
            }
            .layoutWeight(1.05)
            .align(Alignment.Top)
            .scrollBar(BarState.Off)

            Scroll() {
              this.ReviewPane()
            }
            .layoutWeight(0.95)
            .align(Alignment.Top)
            .scrollBar(BarState.Off)
          }
          .width('100%')
          .layoutWeight(1)
          .padding({ left: 24, right: 24, bottom: 16 + this.bottomInset })
          .alignItems(VerticalAlign.Top)
          .opacity(this.entered ? 1 : 0)
          .translate({ y: this.entered ? 0 : 12 })
          .animation({ duration: 340, curve: Curve.EaseOut })
        } else {
          Scroll() {
            Column({ space: 16 }) {
              this.NewPane()
              this.ReviewPane()
            }
            .width('100%')
          }
          .layoutWeight(1)
          .width('100%')
          .padding({ left: 20, right: 20, bottom: 20 + this.bottomInset })
          .scrollBar(BarState.Off)
          .align(Alignment.Top)
          .opacity(this.entered ? 1 : 0)
          .translate({ y: this.entered ? 0 : 12 })
          .animation({ duration: 340, curve: Curve.EaseOut })
        }
      }
    }
    .width('100%')
    .height('100%')
    .onAreaChange((_oldValue: Area, newValue: Area) => {
      const w = widthOf(newValue.width);
      if (w > 0) {
        this.wide = w >= 800;
      }
    })
  }
}
