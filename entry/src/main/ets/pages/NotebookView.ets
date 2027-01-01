import { NotebookEntry } from '../model/Models';
import { AppServices } from '../AppServices';
import {
  COLOR_AMBER,
  COLOR_PRIMARY_DARK,
  COLOR_PRIMARY_SOFT,
  COLOR_SOFT,
  COLOR_SOFT_2,
  COLOR_TEXT,
  COLOR_TEXT_SECONDARY,
  EmptyStateView,
  GhostButton,
  PageHeader,
  showToast,
  widthOf,
} from './Common';

@Component
export struct NotebookView {
  @Prop @Watch('onRevisionChanged') revision: number = 0;
  @Prop bottomInset: number = 0;
  onChanged: () => void = () => {};

  @State entries: NotebookEntry[] = [];
  @State selectedId: number = -1;
  @State wide: boolean = false;
  @State loaded: boolean = false;

  aboutToAppear(): void {
    this.reload();
  }

  onRevisionChanged(): void {
    this.reload();
  }

  private async reload(): Promise<void> {
    try {
      const result = await AppServices.db.getNotebookEntries();
      this.entries = result;
      if (this.selectedId >= 0 && !result.some((e: NotebookEntry) => e.id === this.selectedId)) {
        this.selectedId = -1;
      }
      this.loaded = true;
    } catch (e) {
      showToast('加载生词本失败');
    }
  }

  private selectedEntry(): NotebookEntry | null {
    if (this.entries.length === 0) {
      return null;
    }
    const found = this.entries.find((e: NotebookEntry) => e.id === this.selectedId);
    return found !== undefined ? found : this.entries[0];
  }

  private async toggleStar(entry: NotebookEntry): Promise<void> {
    try {
      await AppServices.db.toggleStar(entry.id);
      await this.reload();
      this.onChanged();
    } catch (e) {
      showToast('操作失败，请重试');
    }
  }

  private async removeEntry(entry: NotebookEntry): Promise<void> {
    try {
      await AppServices.db.removeFromNotebook(entry.id);
      this.selectedId = -1;
      await this.reload();
      showToast('已移出生词本');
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

  private sourceText(entry: NotebookEntry): string {
    let text = `来自《${entry.bookTitle}》 · ${entry.listTitle}`;
    if (entry.unit !== null && entry.unit.length > 0) {
      text = `${text} · ${entry.unit}`;
    }
    return text;
  }

  @Builder
  ListPane(selected: NotebookEntry | null, fillHeight: boolean) {
    Scroll() {
      Column({ space: 4 }) {
        ForEach(this.entries, (entry: NotebookEntry) => {
          Row() {
            if (entry.starred) {
              Text('★')
                .fontSize(16)
                .fontColor(selected !== null && selected.id === entry.id ? COLOR_PRIMARY_DARK : COLOR_AMBER)
                .margin({ right: 8 })
            }
            Column() {
              Text(entry.word)
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .fontColor(selected !== null && selected.id === entry.id ? COLOR_PRIMARY_DARK : COLOR_TEXT)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .width('100%')
              Text(entry.meaning)
                .fontSize(12)
                .fontColor(selected !== null && selected.id === entry.id ? COLOR_PRIMARY_DARK : COLOR_TEXT_SECONDARY)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .margin({ top: 2 })
                .width('100%')
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)

            if (entry.autoAdded) {
              Text('忘记')
                .fontSize(11)
                .fontColor(selected !== null && selected.id === entry.id ? COLOR_PRIMARY_DARK : COLOR_TEXT_SECONDARY)
                .margin({ left: 8 })
            }
          }
          .width('100%')
          .padding({ left: 14, right: 12, top: 11, bottom: 11 })
          .backgroundColor(selected !== null && selected.id === entry.id ? COLOR_PRIMARY_SOFT : COLOR_SOFT)
          .borderRadius(14)
          .alignItems(VerticalAlign.Center)
          .onClick(() => {
            this.selectedId = entry.id;
          })
        }, (entry: NotebookEntry) => `${entry.id}-${entry.starred ? 's' : 'n'}-${entry.autoAdded ? 'a' : 'm'}-${selected !== null && selected.id === entry.id ? '1' : '0'}`)
      }
      .width('100%')
      .padding(8)
    }
    .width('100%')
    .height(fillHeight ? '100%' : 'auto')
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
  }

  @Builder
  DetailPane(entry: NotebookEntry) {
    Column() {
      Row({ space: 8 }) {
        if (entry.starred) {
          Text('星标')
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor(COLOR_PRIMARY_DARK)
            .backgroundColor('#D5E8DC')
            .borderRadius(8)
            .padding({ left: 8, right: 8, top: 4, bottom: 4 })
        }
        if (entry.autoAdded) {
          Text('忘记收录')
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor('#755100')
            .backgroundColor('#F6E7C8')
            .borderRadius(8)
            .padding({ left: 8, right: 8, top: 4, bottom: 4 })
        }
      }
      .width('100%')

      Text(entry.word)
        .fontSize(32)
        .fontWeight(FontWeight.Bold)
        .fontColor(COLOR_TEXT)
        .width('100%')
        .margin({ top: 12 })
      if (entry.phonetic !== null && entry.phonetic.length > 0) {
        Text(entry.phonetic)
          .fontSize(15)
          .fontColor(COLOR_TEXT_SECONDARY)
          .width('100%')
          .margin({ top: 4 })
      }
      Row() {
        GhostButton({
          label: '▶ 朗读',
          compact: true,
          heightVp: 38,
          onTap: () => {
            this.speak(entry.word);
          }
        })
      }
      .margin({ top: 10 })

      Text('词性及释义')
        .fontSize(11)
        .fontColor(COLOR_TEXT_SECONDARY)
        .width('100%')
        .margin({ top: 18 })
      Text(entry.meaning)
        .fontSize(17)
        .lineHeight(27)
        .fontColor(COLOR_TEXT)
        .width('100%')
        .margin({ top: 6 })

      Divider()
        .color('#DCE6DF')
        .margin({ top: 18, bottom: 12 })
      Text(this.sourceText(entry))
        .fontSize(12)
        .lineHeight(19)
        .fontColor(COLOR_TEXT_SECONDARY)
        .width('100%')
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })

      Row({ space: 10 }) {
        GhostButton({
          label: entry.starred ? '取消星标' : '星标',
          heightVp: 42,
          onTap: () => {
            this.toggleStar(entry);
          }
        })
        GhostButton({
          label: '移出生词本',
          danger: true,
          heightVp: 42,
          onTap: () => {
            this.removeEntry(entry);
          }
        })
      }
      .width('100%')
      .margin({ top: 18 })
    }
    .width('100%')
    .padding(22)
    .backgroundColor(COLOR_SOFT)
    .borderRadius(22)
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    Column() {
      Column() {
        PageHeader({
          title: '生词本',
          subtitle: '评过「忘记」的词自动收录，也可用星标手动加入；不会自动移出。',
          rightText: this.entries.length > 0 ? `${this.entries.length} 个生词` : ''
        })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 18, bottom: 12 })

      if (this.loaded && this.entries.length === 0) {
        EmptyStateView({
          iconText: '★',
          title: '还没有生词',
          body: '开始学习后，评过「忘记」的词会自动收进这里；在学习页点右上角星标也可以手动加入。'
        })
          .layoutWeight(1)
          .padding({ bottom: this.bottomInset })
      } else if (this.entries.length === 0) {
        Column() {
          LoadingProgress()
            .width(30)
            .height(30)
            .color(COLOR_PRIMARY_DARK)
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .padding({ bottom: this.bottomInset })
      } else if (this.wide) {
        Row({ space: 18 }) {
          Column() {
            this.ListPane(this.selectedEntry(), true)
          }
          .layoutWeight(0.42)
          .height('100%')
          .backgroundColor(COLOR_SOFT_2)
          .borderRadius(20)

          Scroll() {
            this.DetailPane(this.selectedEntry() as NotebookEntry)
          }
          .layoutWeight(0.58)
          .height('100%')
          .backgroundColor(COLOR_SOFT_2)
          .borderRadius(20)
          .scrollBar(BarState.Off)
          .align(Alignment.Top)
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 20, right: 20, bottom: 16 + this.bottomInset })
        .alignItems(VerticalAlign.Top)
      } else if (this.selectedEntry() === null) {
        Column() {
          this.ListPane(this.selectedEntry(), false)
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 12 + this.bottomInset })
        .backgroundColor(COLOR_SOFT_2)
        .borderRadius(20)
      } else {
        Scroll() {
          Column() {
            Text('‹ 返回生词列表')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(COLOR_PRIMARY_DARK)
              .padding({ top: 4, bottom: 10, right: 8 })
              .onClick(() => {
                this.selectedId = -1;
              })
            this.DetailPane(this.selectedEntry() as NotebookEntry)
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 20, right: 20, bottom: 16 + this.bottomInset })
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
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
