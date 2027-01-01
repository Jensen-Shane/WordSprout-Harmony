import {
  BookSummary,
  DailyStat,
  StatsSnapshot,
} from '../model/Models';
import { AppServices } from '../AppServices';
import {
  dayOfMonthOfEpochDay,
  epochDayOfMs,
  monthOfEpochDay,
  weekdayLabel,
  weekdayOfEpochDay,
  yearOfEpochDay,
} from '../study/DateUtil';
import {
  EmptyStateView,
  PageHeader,
  ProgressLine,
  widthOf,
} from './Common';
import { colorsFor } from '../theme/Theme';

function dayIntOfEpochDay(epochDay: number): number {
  return yearOfEpochDay(epochDay) * 10000 + monthOfEpochDay(epochDay) * 100 + dayOfMonthOfEpochDay(epochDay);
}

function monthDayText(epochDay: number): string {
  return `${monthOfEpochDay(epochDay)}月${dayOfMonthOfEpochDay(epochDay)}日`;
}

function shortMonthDay(epochDay: number): string {
  return `${monthOfEpochDay(epochDay)}/${dayOfMonthOfEpochDay(epochDay)}`;
}

@Component
export struct StatsView {
  @StorageProp('wsThemeKey') themeKey: string = '';
  @Prop @Watch('onRevisionChanged') revision: number = 0;
  @Prop books: BookSummary[] = [];
  @Prop bottomInset: number = 0;
  onRevisionChanged(): void {
    this.reload();
  }

  @State snapshot: StatsSnapshot | null = null;
  @State loaded: boolean = false;
  @State wide: boolean = false;
  @State cellSize: number = 14;
  @State cellGap: number = 3;
  @State todayEpoch: number = epochDayOfMs(Date.now());

  aboutToAppear(): void {
    this.todayEpoch = epochDayOfMs(Date.now());
    this.reload();
  }

  private async reload(): Promise<void> {
    try {
      const result = await AppServices.db.getStatsSnapshot();
      this.todayEpoch = epochDayOfMs(Date.now());
      this.snapshot = result;
      this.loaded = true;
    } catch (e) {
      this.loaded = true;
    }
  }

  private dailyMap(): Map<number, DailyStat> {
    const map = new Map<number, DailyStat>();
    const s = this.snapshot;
    if (s !== null) {
      for (const stat of s.daily) {
        map.set(stat.day, stat);
      }
    }
    return map;
  }

  private countOn(map: Map<number, DailyStat>, epochDay: number): number {
    const stat = map.get(dayIntOfEpochDay(epochDay));
    return stat === undefined ? 0 : stat.total;
  }

  private streakDays(map: Map<number, DailyStat>): number {
    if (map.size === 0) {
      return 0;
    }
    let cursor = this.todayEpoch;
    if (this.countOn(map, cursor) <= 0) {
      cursor = cursor - 1;
    }
    let streak = 0;
    while (this.countOn(map, cursor) > 0) {
      streak++;
      cursor = cursor - 1;
    }
    return streak;
  }

  private activeDays(): number {
    const s = this.snapshot;
    if (s === null) {
      return 0;
    }
    let count = 0;
    for (const stat of s.daily) {
      if (stat.total > 0) {
        count++;
      }
    }
    return count;
  }

  private rememberRate(): number {
    const s = this.snapshot;
    if (s === null || s.totalReviews <= 0) {
      return 0;
    }
    return Math.floor((s.totalReviews - s.totalAgain) * 100 / s.totalReviews);
  }

  /** 16 列，每列 7 天（周一到周日），返回 epochDay 二维数组。 */
  private buildWeeks(today: number): number[][] {
    const wd = weekdayOfEpochDay(today);
    const mondayIndex = (wd + 6) % 7;
    const currentWeekStart = today - mondayIndex;
    const start = currentWeekStart - 15 * 7;
    const weeks: number[][] = [];
    for (let w = 0; w < 16; w++) {
      const col: number[] = [];
      for (let d = 0; d < 7; d++) {
        col.push(start + w * 7 + d);
      }
      weeks.push(col);
    }
    return weeks;
  }

  private monthLabels(weeks: number[][]): string[] {
    const labels: string[] = [];
    for (let i = 0; i < weeks.length; i++) {
      let label = '';
      if (i === 0) {
        label = `${monthOfEpochDay(weeks[i][0])}`;
      } else {
        for (const day of weeks[i]) {
          if (dayOfMonthOfEpochDay(day) === 1) {
            label = `${monthOfEpochDay(day)}`;
            break;
          }
        }
      }
      labels.push(label);
    }
    return labels;
  }

  private forecastCounts(): number[] {
    const counts: number[] = [0, 0, 0, 0, 0, 0, 0];
    const s = this.snapshot;
    if (s === null) {
      return counts;
    }
    const today = this.todayEpoch;
    for (const ts of s.dueTimestamps) {
      const dueDay = epochDayOfMs(ts);
      const bucket = Math.max(0, dueDay - today);
      if (bucket < 7) {
        counts[bucket] = counts[bucket] + 1;
      }
    }
    return counts;
  }

  private maxOf(values: number[]): number {
    let max = 0;
    for (const v of values) {
      if (v > max) {
        max = v;
      }
    }
    return max;
  }

  private cellColor(epochDay: number, count: number): string {
    if (epochDay > this.todayEpoch) {
      return '#00000000';
    }
    if (count <= 0) {
      return colorsFor(this.themeKey).heatEmpty;
    }
    if (count < 25) {
      return colorsFor(this.themeKey).heat1;
    }
    if (count < 50) {
      return colorsFor(this.themeKey).heat2;
    }
    if (count < 100) {
      return colorsFor(this.themeKey).heat3;
    }
    return colorsFor(this.themeKey).heat4;
  }

  private barHeight(count: number, max: number): number {
    if (count <= 0 || max <= 0) {
      return 4;
    }
    return Math.max(8, 88 * count / max);
  }

  private barColor(index: number, count: number): string {
    if (count <= 0) {
      return colorsFor(this.themeKey).barEmpty;
    }
    return index === 0 ? colorsFor(this.themeKey).primary : colorsFor(this.themeKey).barOther;
  }

  private recentDayLabel(epochDay: number): string {
    if (epochDay === this.todayEpoch) {
      return '今天';
    }
    if (epochDay === this.todayEpoch - 1) {
      return '昨天';
    }
    return `${shortMonthDay(epochDay)} ${weekdayLabel(epochDay)}`;
  }

  @Builder
  StatTile(title: string, value: string, sub: string) {
    Column() {
      Text(title)
        .fontSize(12)
        .fontColor(colorsFor(this.themeKey).textSecondary)
        .width('100%')
      Text(value)
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor(colorsFor(this.themeKey).text)
        .margin({ top: 4 })
        .width('100%')
      Text(sub)
        .fontSize(11)
        .fontColor(colorsFor(this.themeKey).textSecondary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ top: 2 })
        .width('100%')
    }
    .layoutWeight(1)
    .padding({ left: 14, right: 14, top: 14, bottom: 14 })
    .backgroundColor(colorsFor(this.themeKey).soft)
    .borderRadius(20)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  CalendarCard() {
    Column() {
      Row() {
        Text('打卡日历')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(colorsFor(this.themeKey).text)
        Blank()
        Text('最近 16 周')
          .fontSize(11)
          .fontColor(colorsFor(this.themeKey).textSecondary)
      }
      .width('100%')
      Text('按每天新学 + 复习的总词次着色，颜色越深代表当天完成越多；描边格子是今天。')
        .fontSize(11)
        .lineHeight(17)
        .fontColor(colorsFor(this.themeKey).textSecondary)
        .margin({ top: 4 })
        .width('100%')

      Row() {
        Column({ space: this.cellGap }) {
          ForEach(['一', '二', '三', '四', '五', '六', '日'], (label: string) => {
            Text(label)
              .fontSize(9)
              .fontColor(colorsFor(this.themeKey).textSecondary)
              .height(this.cellSize)
              .width(14)
              .textAlign(TextAlign.Center)
          }, (label: string) => label)
        }
        .margin({ top: 16 })

        Column() {
          Row({ space: this.cellGap }) {
            ForEach(this.buildWeeks(this.todayEpoch), (week: number[], wi: number) => {
              Text(this.monthLabels(this.buildWeeks(this.todayEpoch))[wi])
                .fontSize(9)
                .fontColor(colorsFor(this.themeKey).textSecondary)
                .height(14)
                .width(this.cellSize)
                .textAlign(TextAlign.Start)
                .maxLines(1)
            }, (week: number[], wi: number) => `m-${wi}`)
          }
          .margin({ left: 4 })

          Row({ space: this.cellGap }) {
            ForEach(this.buildWeeks(this.todayEpoch), (week: number[], wi: number) => {
              Column({ space: this.cellGap }) {
                ForEach(week, (epochDay: number) => {
                  Row()
                    .width(this.cellSize)
                    .height(this.cellSize)
                    .backgroundColor(this.cellColor(epochDay, this.countOn(this.dailyMap(), epochDay)))
                    .borderRadius(Math.min(5, this.cellSize / 3))
                    .border({
                      width: epochDay === this.todayEpoch ? 1.5 : 0,
                      color: colorsFor(this.themeKey).primary
                    })
                }, (epochDay: number) => `${epochDay}`)
              }
            }, (week: number[], wi: number) => `w-${wi}`)
          }
          .margin({ left: 4, top: 4 })
        }
      }
      .margin({ top: 12 })
      .width('100%')
      .alignItems(VerticalAlign.Top)

      if (this.wide) {
        Row() {
          Text('少')
            .fontSize(10)
            .fontColor(colorsFor(this.themeKey).textSecondary)
          Row({ space: 4 }) {
            Row().width(12).height(12).backgroundColor(colorsFor(this.themeKey).heat1).borderRadius(3)
            Row().width(12).height(12).backgroundColor(colorsFor(this.themeKey).heat2).borderRadius(3)
            Row().width(12).height(12).backgroundColor(colorsFor(this.themeKey).heat3).borderRadius(3)
            Row().width(12).height(12).backgroundColor(colorsFor(this.themeKey).heat4).borderRadius(3)
          }
          .margin({ left: 6, right: 6 })
          Text('多')
            .fontSize(10)
            .fontColor(colorsFor(this.themeKey).textSecondary)
          Blank()
          Text(`累计打卡 ${this.activeDays()} 天 · 连续 ${this.streakDays(this.dailyMap())} 天`)
            .fontSize(11)
            .fontColor(colorsFor(this.themeKey).textSecondary)
        }
        .width('100%')
        .margin({ top: 14 })
        .alignItems(VerticalAlign.Center)
      } else {
        Column() {
          Row() {
            Text('少')
              .fontSize(10)
              .fontColor(colorsFor(this.themeKey).textSecondary)
            Row({ space: 4 }) {
              Row().width(12).height(12).backgroundColor(colorsFor(this.themeKey).heat1).borderRadius(3)
              Row().width(12).height(12).backgroundColor(colorsFor(this.themeKey).heat2).borderRadius(3)
              Row().width(12).height(12).backgroundColor(colorsFor(this.themeKey).heat3).borderRadius(3)
              Row().width(12).height(12).backgroundColor(colorsFor(this.themeKey).heat4).borderRadius(3)
            }
            .margin({ left: 6, right: 6 })
            Text('多')
              .fontSize(10)
              .fontColor(colorsFor(this.themeKey).textSecondary)
          }
          .alignItems(VerticalAlign.Center)
          Text(`累计打卡 ${this.activeDays()} 天 · 连续 ${this.streakDays(this.dailyMap())} 天`)
            .fontSize(11)
            .fontColor(colorsFor(this.themeKey).textSecondary)
            .margin({ top: 6 })
        }
        .width('100%')
        .margin({ top: 12 })
        .alignItems(HorizontalAlign.Start)
      }
    }
    .width('100%')
    .padding(18)
    .backgroundColor(colorsFor(this.themeKey).soft)
    .borderRadius(22)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  BookProgressCard() {
    if (this.books.length > 0) {
      Column() {
        Text('词书进度')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(colorsFor(this.themeKey).text)
          .width('100%')
        Text('已学词条 / 总词条；新学过的词计入已学，复习不会重复计数。')
          .fontSize(11)
          .lineHeight(17)
          .fontColor(colorsFor(this.themeKey).textSecondary)
          .margin({ top: 4 })
          .width('100%')
        Column({ space: 14 }) {
          ForEach(this.books, (book: BookSummary) => {
            Column() {
              Row() {
                Text(book.title)
                  .fontSize(13)
                  .fontColor(colorsFor(this.themeKey).text)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)
                Text(`${book.learnedCount} / ${book.entryCount}`)
                  .fontSize(12)
                  .fontColor(colorsFor(this.themeKey).textSecondary)
                  .margin({ left: 10 })
              }
              .width('100%')
              ProgressLine({
                ratio: book.entryCount > 0 ? book.learnedCount / book.entryCount : 0,
                barHeight: 6
              })
                .margin({ top: 6 })
            }
            .width('100%')
          }, (book: BookSummary) => `${book.id}-${book.learnedCount}-${book.entryCount}`)
        }
        .width('100%')
        .margin({ top: 14 })
      }
      .width('100%')
      .padding(18)
      .backgroundColor(colorsFor(this.themeKey).soft)
      .borderRadius(22)
      .alignItems(HorizontalAlign.Start)
    }
  }

  @Builder
  ForecastCard() {
    Column() {
      Text('未来 7 天到期')
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor(colorsFor(this.themeKey).text)
        .width('100%')
      Text('含今天已逾期未复习的词，到期日按本地日期 0 点计算。')
        .fontSize(11)
        .lineHeight(17)
        .fontColor(colorsFor(this.themeKey).textSecondary)
        .margin({ top: 4 })
        .width('100%')

      Row({ space: 4 }) {
        ForEach([0, 1, 2, 3, 4, 5, 6], (offset: number) => {
          Column() {
            Text(this.forecastCounts()[offset].toString())
              .fontSize(12)
              .fontColor(this.forecastCounts()[offset] > 0 ? colorsFor(this.themeKey).text : colorsFor(this.themeKey).textSecondary)
            Row()
              .width(this.wide ? 26 : 22)
              .height(this.barHeight(this.forecastCounts()[offset], this.maxOf(this.forecastCounts())))
              .backgroundColor(this.barColor(offset, this.forecastCounts()[offset]))
              .borderRadius({ topLeft: 8, topRight: 8, bottomLeft: 3, bottomRight: 3 })
              .margin({ top: 5 })
            Text(offset === 0 ? '今天' : weekdayLabel(this.todayEpoch + offset))
              .fontSize(11)
              .fontWeight(offset === 0 ? FontWeight.Bold : FontWeight.Regular)
              .fontColor(offset === 0 ? colorsFor(this.themeKey).primary : colorsFor(this.themeKey).text)
              .margin({ top: 8 })
            Text(shortMonthDay(this.todayEpoch + offset))
              .fontSize(10)
              .fontColor(colorsFor(this.themeKey).textSecondary)
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Center)
        }, (offset: number) => `f-${offset}`)
      }
      .width('100%')
      .height(162)
      .margin({ top: 14 })
      .alignItems(VerticalAlign.Bottom)

      if (this.maxOf(this.forecastCounts()) === 0) {
        Text('未来 7 天暂无到期安排')
          .fontSize(11)
          .fontColor(colorsFor(this.themeKey).textSecondary)
          .margin({ top: 8 })
          .width('100%')
      }
    }
    .width('100%')
    .padding(18)
    .backgroundColor(colorsFor(this.themeKey).soft)
    .borderRadius(22)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  RecentDaysCard() {
    Column() {
      Text('最近 7 天')
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor(colorsFor(this.themeKey).text)
        .width('100%')
      Column() {
        ForEach([6, 5, 4, 3, 2, 1, 0], (back: number) => {
          Row() {
            Text(this.recentDayLabel(this.todayEpoch - back))
              .fontSize(12)
              .fontColor(back === 0 ? colorsFor(this.themeKey).primary : colorsFor(this.themeKey).textSecondary)
              .width(86)
              .maxLines(1)
            Text(`${this.countOn(this.dailyMap(), this.todayEpoch - back)} 次`)
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(colorsFor(this.themeKey).text)
              .width(52)
            if (this.countOn(this.dailyMap(), this.todayEpoch - back) <= 0) {
              Text('未学习')
                .fontSize(11)
                .fontColor(colorsFor(this.themeKey).textSecondary)
                .layoutWeight(1)
            } else {
              Text(this.recentDetail(this.dailyMap(), this.todayEpoch - back))
                .fontSize(11)
                .fontColor(colorsFor(this.themeKey).textSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)
            }
          }
          .width('100%')
          .padding({ top: 7, bottom: 7 })
          .alignItems(VerticalAlign.Center)
        }, (back: number) => `${this.todayEpoch}-${back}`)
      }
      .width('100%')
      .margin({ top: 8 })
    }
    .width('100%')
    .padding(18)
    .backgroundColor(colorsFor(this.themeKey).soft)
    .borderRadius(22)
    .alignItems(HorizontalAlign.Start)
  }

  private recentDetail(map: Map<number, DailyStat>, epochDay: number): string {
    const stat = map.get(dayIntOfEpochDay(epochDay));
    if (stat === undefined || stat.total === 0) {
      return '';
    }
    const rate = Math.floor((stat.total - stat.again) * 100 / stat.total);
    return `新学 ${stat.newCount} · 复习 ${stat.reviewCount} · 记住 ${rate}%`;
  }

  build() {
    Column() {
      Column() {
        PageHeader({
          title: '统计',
          rightText: '所有词书合集 · 截至今天'
        })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 18, bottom: 12 })

      if (this.snapshot === null) {
        Column() {
          LoadingProgress()
            .width(30)
            .height(30)
            .color(colorsFor(this.themeKey).primary)
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .padding({ bottom: this.bottomInset })
      } else if ((this.snapshot as StatsSnapshot).totalReviews === 0 &&
        (this.snapshot as StatsSnapshot).learnedCount === 0) {
        EmptyStateView({
          iconText: '统',
          title: '暂无学习记录',
          body: '开始学习后，这里会显示打卡日历、连续天数、每日学习量、记住率和未来 7 天到期预估。'
        })
          .layoutWeight(1)
          .padding({ bottom: this.bottomInset })
      } else {
        Scroll() {
          Column() {
            if (this.wide) {
              Row({ space: 12 }) {
                this.StatTile('已学单词', `${(this.snapshot as StatsSnapshot).learnedCount}`,
                  `共 ${(this.snapshot as StatsSnapshot).totalEntries} 条词条 · 生词本 ${(this.snapshot as StatsSnapshot).notebookCount}`)
                this.StatTile('累计复习', `${(this.snapshot as StatsSnapshot).totalReviews}`,
                  `新学 ${(this.snapshot as StatsSnapshot).totalNew} · 复习 ${(this.snapshot as StatsSnapshot).totalReviewPhase}`)
                this.StatTile('记住率', `${this.rememberRate()}%`,
                  `认识 ${(this.snapshot as StatsSnapshot).totalGood} · 模糊 ${(this.snapshot as StatsSnapshot).totalHard} · 忘记 ${(this.snapshot as StatsSnapshot).totalAgain}`)
                this.StatTile('连续打卡', `${this.streakDays(this.dailyMap())} 天`,
                  `累计打卡 ${this.activeDays()} 天`)
              }
              .width('100%')
            } else {
              Column({ space: 10 }) {
                Row({ space: 10 }) {
                  this.StatTile('已学单词', `${(this.snapshot as StatsSnapshot).learnedCount}`,
                    `共 ${(this.snapshot as StatsSnapshot).totalEntries} 条词条 · 生词本 ${(this.snapshot as StatsSnapshot).notebookCount}`)
                  this.StatTile('累计复习', `${(this.snapshot as StatsSnapshot).totalReviews}`,
                    `新学 ${(this.snapshot as StatsSnapshot).totalNew} · 复习 ${(this.snapshot as StatsSnapshot).totalReviewPhase}`)
                }
                .width('100%')
                Row({ space: 10 }) {
                  this.StatTile('记住率', `${this.rememberRate()}%`,
                    `认识 ${(this.snapshot as StatsSnapshot).totalGood} · 模糊 ${(this.snapshot as StatsSnapshot).totalHard} · 忘记 ${(this.snapshot as StatsSnapshot).totalAgain}`)
                  this.StatTile('连续打卡', `${this.streakDays(this.dailyMap())} 天`,
                    `累计打卡 ${this.activeDays()} 天`)
                }
                .width('100%')
              }
              .width('100%')
            }

            if (this.wide) {
              Row({ space: 18 }) {
                Column({ space: 16 }) {
                  this.CalendarCard()
                  this.BookProgressCard()
                }
                .layoutWeight(1.08)

                Column({ space: 16 }) {
                  this.ForecastCard()
                  this.RecentDaysCard()
                }
                .layoutWeight(0.92)
              }
              .width('100%')
              .margin({ top: 14 })
              .alignItems(VerticalAlign.Top)
            } else {
              Column({ space: 14 }) {
                this.CalendarCard()
                this.BookProgressCard()
                this.ForecastCard()
                this.RecentDaysCard()
              }
              .width('100%')
              .margin({ top: 14 })
            }
          }
          .width('100%')
          .padding({ left: 20, right: 20, bottom: 24 + this.bottomInset })
          .alignItems(HorizontalAlign.Start)
        }
        .layoutWeight(1)
        .width('100%')
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
    }
    .width('100%')
    .height('100%')
    .onAreaChange((_oldValue: Area, newValue: Area) => {
      const w = widthOf(newValue.width);
      if (w > 0) {
        this.wide = w >= 900;
        const gap = w < 440 ? 3 : 5;
        const available = Math.max(220, w - 96);
        const size = Math.floor((available - 20 - 15 * gap) / 16);
        this.cellGap = gap;
        this.cellSize = Math.max(10, Math.min(20, size));
      }
    })
  }
}
