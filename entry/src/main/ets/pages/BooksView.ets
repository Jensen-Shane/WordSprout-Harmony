import { promptAction } from '@kit.ArkUI';
import {
  BookSummary,
  EntryDetail,
  ListSummary,
} from '../model/Models';
import { AppServices } from '../AppServices';
import {
  EmptyStateView,
  GhostButton,
  PageHeader,
  PrimaryButton,
  ProgressLine,
  showToast,
  widthOf,
} from './Common';
import { colorsFor } from '../theme/Theme';
import { Motion } from '../theme/Motion';

@Component
export struct BooksView {
  @StorageProp('wsThemeKey') themeKey: string = '';
  @Prop books: BookSummary[] = [];
  @Prop activeBookId: number = -1;
  @Prop @Watch('onRevisionChanged') revision: number = 0;
  @Prop bottomInset: number = 0;
  onImport: () => void = () => {};
  onChanged: () => void = () => {};
  onSwitchBook: (bookId: number) => void = () => {};

  @State selectedBookId: number = -1;
  @State selectedListId: number = -1;
  @State lists: ListSummary[] = [];
  @State entries: EntryDetail[] = [];
  @State loadingLists: boolean = false;
  @State loadingEntries: boolean = false;
  @State wide: boolean = false;
  @State editingEntry: EntryDetail | null = null;
  @State entryEditing: boolean = false;
  @State editWord: string = '';
  @State editPhonetic: string = '';
  @State editMeaning: string = '';
  @State paneForward: boolean = true;

  onRevisionChanged(): void {
    this.refreshSelection();
  }

  private currentBook(): BookSummary | null {
    const found = this.books.find((b: BookSummary) => b.id === this.selectedBookId);
    return found === undefined ? null : found;
  }

  private currentList(): ListSummary | null {
    const found = this.lists.find((l: ListSummary) => l.id === this.selectedListId);
    return found === undefined ? null : found;
  }

  private async refreshSelection(): Promise<void> {
    if (this.selectedBookId < 0) {
      return;
    }
    try {
      const all = await AppServices.db.getBooks();
      const exists = all.some((b: BookSummary) => b.id === this.selectedBookId);
      if (!exists) {
        this.selectedBookId = -1;
        this.selectedListId = -1;
        this.lists = [];
        this.entries = [];
        return;
      }
      await this.loadLists(this.selectedBookId, true);
    } catch (e) {
      // ignore refresh failure
    }
  }

  private async openBook(book: BookSummary): Promise<void> {
    this.paneForward = true;
    this.selectedBookId = book.id;
    this.selectedListId = -1;
    this.entries = [];
    this.lists = [];
    await this.loadLists(book.id, false);
  }

  private async loadLists(bookId: number, keepList: boolean): Promise<void> {
    this.loadingLists = true;
    try {
      const result = await AppServices.db.getListSummaries(bookId);
      if (this.selectedBookId !== bookId) {
        return;
      }
      this.lists = result;
      const stillThere = this.selectedListId >= 0 &&
        result.some((l: ListSummary) => l.id === this.selectedListId);
      if (!keepList || !stillThere) {
        if (keepList && stillThere) {
          await this.loadEntries(this.selectedListId);
        } else {
          this.selectedListId = -1;
          this.entries = [];
          if (this.wide && result.length > 0) {
            await this.openList(result[0]);
          }
        }
      }
    } catch (e) {
      showToast('加载 List 失败');
    } finally {
      this.loadingLists = false;
    }
  }

  private async openList(list: ListSummary): Promise<void> {
    this.paneForward = true;
    this.selectedListId = list.id;
    this.entries = [];
    await this.loadEntries(list.id);
  }

  private async loadEntries(listId: number): Promise<void> {
    this.loadingEntries = true;
    try {
      const result = await AppServices.db.getEntries(listId);
      if (this.selectedListId === listId) {
        this.entries = result;
      }
    } catch (e) {
      showToast('加载词条失败');
    } finally {
      this.loadingEntries = false;
    }
  }

  private backToBooks(): void {
    this.paneForward = false;
    this.selectedBookId = -1;
    this.selectedListId = -1;
    this.lists = [];
    this.entries = [];
  }

  private backToLists(): void {
    this.paneForward = false;
    this.selectedListId = -1;
    this.entries = [];
  }

  private confirmDelete(book: BookSummary): void {
    promptAction.showDialog({
      title: '删除词书',
      message: `确定删除《${book.title}》吗？\n将同时删除它的 List、词条和学习进度，无法恢复。`,
      buttons: [
        { text: '取消', color: colorsFor(this.themeKey).textSecondary },
        { text: '删除', color: colorsFor(this.themeKey).danger }
      ]
    }).then((result: promptAction.ShowDialogSuccessResponse) => {
      if (result.index === 1) {
        this.deleteBook(book.id);
      }
    }).catch(() => {
      // cancelled
    });
  }

  private async deleteBook(bookId: number): Promise<void> {
    try {
      await AppServices.db.deleteBook(bookId);
      if (this.selectedBookId === bookId) {
        this.backToBooks();
      }
      showToast('已删除词书');
      this.onChanged();
    } catch (e) {
      showToast('删除失败，请重试');
    }
  }

  private openEntry(entry: EntryDetail): void {
    this.editingEntry = entry;
    this.entryEditing = false;
    this.editWord = entry.word;
    this.editPhonetic = entry.phonetic !== null ? entry.phonetic : '';
    this.editMeaning = entry.meaning;
  }

  private closeEntry(): void {
    this.editingEntry = null;
    this.entryEditing = false;
  }

  private async toggleEntryStar(): Promise<void> {
    const entry = this.editingEntry;
    if (entry === null) {
      return;
    }
    try {
      const starred = await AppServices.db.toggleStar(entry.id);
      if (this.editingEntry !== null && this.editingEntry.id === entry.id) {
        const updated: EntryDetail = {
          id: entry.id,
          ord: entry.ord,
          no: entry.no,
          word: entry.word,
          phonetic: entry.phonetic,
          meaning: entry.meaning,
          derivative: entry.derivative,
          parentNo: entry.parentNo,
          starred: starred,
        };
        this.editingEntry = updated;
      }
      const nextEntries: EntryDetail[] = [];
      for (const e of this.entries) {
        if (e.id === entry.id) {
          const updated: EntryDetail = {
            id: e.id,
            ord: e.ord,
            no: e.no,
            word: e.word,
            phonetic: e.phonetic,
            meaning: e.meaning,
            derivative: e.derivative,
            parentNo: e.parentNo,
            starred: starred,
          };
          nextEntries.push(updated);
        } else {
          nextEntries.push(e);
        }
      }
      this.entries = nextEntries;
      this.onChanged();
    } catch (e) {
      showToast('操作失败，请重试');
    }
  }

  private startEdit(): void {
    const entry = this.editingEntry;
    if (entry === null) {
      return;
    }
    this.editWord = entry.word;
    this.editPhonetic = entry.phonetic !== null ? entry.phonetic : '';
    this.editMeaning = entry.meaning;
    this.entryEditing = true;
  }

  private async saveEntry(): Promise<void> {
    const entry = this.editingEntry;
    if (entry === null) {
      return;
    }
    const word = this.editWord.trim();
    const meaning = this.editMeaning.trim();
    const phoneticRaw = this.editPhonetic.trim();
    if (word.length === 0) {
      showToast('单词不能为空');
      return;
    }
    if (meaning.length === 0) {
      showToast('释义不能为空');
      return;
    }
    try {
      await AppServices.db.updateEntry(entry.id, word, phoneticRaw.length > 0 ? phoneticRaw : null, meaning);
      this.closeEntry();
      showToast('词条已更新');
      if (this.selectedListId >= 0) {
        await this.loadEntries(this.selectedListId);
      }
      this.onChanged();
    } catch (e) {
      const err = e as Error;
      showToast(err.message !== undefined && err.message.length > 0 ? err.message : '保存失败，请重试');
    }
  }

  private speak(word: string): void {
    AppServices.tts.speak(word, (message: string) => {
      showToast(message);
    });
  }

  @Builder
  BookListPane(showMiniHeader: boolean) {
    Column() {
      if (showMiniHeader) {
        Text(`我的词书 · ${this.books.length}`)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(colorsFor(this.themeKey).textSecondary)
          .width('100%')
          .padding({ left: 4, bottom: 8 })
      }
      Scroll() {
        Column({ space: 12 }) {
          ForEach(this.books, (book: BookSummary) => {
            Column() {
              Row() {
                Text(book.title)
                  .fontSize(17)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(colorsFor(this.themeKey).text)
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)
                if (book.id === this.activeBookId) {
                  Text('当前新学')
                    .fontSize(11)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(colorsFor(this.themeKey).primaryDark)
                    .backgroundColor(colorsFor(this.themeKey).badgeBg)
                    .borderRadius(8)
                    .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                    .margin({ left: 8 })
                }
              }
              .width('100%')
              .alignItems(VerticalAlign.Top)

              if (book.author !== null && book.author.length > 0) {
                Text(book.author)
                  .fontSize(12)
                  .fontColor(colorsFor(this.themeKey).textSecondary)
                  .margin({ top: 4 })
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              Text(`${book.listCount} 个 List · ${book.entryCount} 条词条`)
                .fontSize(12)
                .fontColor(colorsFor(this.themeKey).textSecondary)
                .margin({ top: 6 })

              ProgressLine({
                ratio: book.entryCount > 0 ? book.learnedCount / book.entryCount : 0,
                barHeight: 6
              })
                .margin({ top: 10 })
              Text(`已学 ${book.learnedCount} / ${book.entryCount}`)
                .fontSize(11)
                .fontColor(colorsFor(this.themeKey).textSecondary)
                .margin({ top: 5 })
                .width('100%')

              Row({ space: 8 }) {
                if (book.id !== this.activeBookId) {
                  GhostButton({
                    label: '设为新学',
                    compact: true,
                    heightVp: 36,
                    onTap: () => {
                      this.onSwitchBook(book.id);
                    }
                  })
                }
                Blank()
                GhostButton({
                  label: '删除',
                  compact: true,
                  danger: true,
                  heightVp: 36,
                  onTap: () => {
                    this.confirmDelete(book);
                  }
                })
                PrimaryButton({
                  label: '打开',
                  compact: true,
                  heightVp: 36,
                  onTap: () => {
                    this.openBook(book);
                  }
                })
              }
              .width('100%')
              .margin({ top: 12 })
              .alignItems(VerticalAlign.Center)
            }
            .width('100%')
            .padding(16)
            .backgroundColor(this.selectedBookId === book.id ? colorsFor(this.themeKey).selectedBg : colorsFor(this.themeKey).soft)
            .borderRadius(20)
            .border({
              width: 1.5,
              color: this.selectedBookId === book.id ? colorsFor(this.themeKey).primary : colorsFor(this.themeKey).soft
            })
            .animation(Motion.color())
            .alignItems(HorizontalAlign.Start)
          }, (book: BookSummary) => `${book.id}-${book.learnedCount}-${book.id === this.activeBookId ? 'a' : 'n'}`)
        }
        .width('100%')
        .padding({ bottom: 16 })
      }
      .layoutWeight(1)
      .width('100%')
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .height('100%')
    .width('100%')
  }

  private hasCurrentBook(): boolean {
    return this.currentBook() !== null;
  }

  private bookTitle(): string {
    const b = this.currentBook();
    return b === null ? '' : b.title;
  }

  private bookMeta(): string {
    const b = this.currentBook();
    if (b === null) {
      return '';
    }
    return `${b.listCount} 个 List · ${b.entryCount} 条词条 · 已学 ${b.learnedCount}`;
  }

  private bookIsActive(): boolean {
    const b = this.currentBook();
    return b !== null && b.id === this.activeBookId;
  }

  private bookIdValue(): number {
    const b = this.currentBook();
    return b === null ? 0 : b.id;
  }

  private hasCurrentList(): boolean {
    return this.currentList() !== null;
  }

  private listTitle(): string {
    const l = this.currentList();
    return l === null ? '' : l.title;
  }

  private listUnit(): string {
    const l = this.currentList();
    return l === null || l.unit === null ? '' : l.unit;
  }

  private listMeta(): string {
    const l = this.currentList();
    if (l === null) {
      return '';
    }
    return `${l.entryCount} 条词条 · 已学 ${l.learnedCount}`;
  }

  @Builder
  ListsPane(showBack: boolean) {
    Column() {
      if (showBack) {
        Text('‹ 全部词书')
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(colorsFor(this.themeKey).primary)
          .padding({ top: 4, bottom: 8, right: 8 })
          .clickEffect(Motion.pressButton())
          .onClick(() => {
            this.backToBooks();
          })
      }
      if (this.hasCurrentBook()) {
        Text(this.bookTitle())
          .fontSize(19)
          .fontWeight(FontWeight.Bold)
          .fontColor(colorsFor(this.themeKey).text)
          .width('100%')
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.bookMeta())
          .fontSize(12)
          .fontColor(colorsFor(this.themeKey).textSecondary)
          .width('100%')
          .margin({ top: 4 })
        Row() {
          if (this.bookIsActive()) {
            Text('当前新学词书')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(colorsFor(this.themeKey).primaryDark)
              .backgroundColor(colorsFor(this.themeKey).badgeBg)
              .borderRadius(8)
              .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          } else {
            GhostButton({
              label: '设为当前新学词书',
              compact: true,
              heightVp: 34,
              onTap: () => {
                this.onSwitchBook(this.bookIdValue());
              }
            })
          }
        }
        .margin({ top: 10, bottom: 10 })
      }

      if (this.loadingLists) {
        Column() {
          LoadingProgress()
            .width(28)
            .height(28)
            .color(colorsFor(this.themeKey).primary)
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
      } else {
        Scroll() {
          Column({ space: 10 }) {
            ForEach(this.lists, (list: ListSummary) => {
              Column() {
                Row() {
                  Text(list.title)
                    .fontSize(15)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(colorsFor(this.themeKey).text)
                    .maxLines(2)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .layoutWeight(1)
                  Text(`${list.learnedCount} / ${list.entryCount}`)
                    .fontSize(12)
                    .fontColor(colorsFor(this.themeKey).textSecondary)
                    .margin({ left: 8 })
                }
                .width('100%')
                if (list.unit !== null && list.unit.length > 0) {
                  Text(list.unit)
                    .fontSize(11)
                    .fontColor(colorsFor(this.themeKey).primary)
                    .margin({ top: 2 })
                    .width('100%')
                }
                ProgressLine({
                  ratio: list.entryCount > 0 ? list.learnedCount / list.entryCount : 0,
                  barHeight: 5
                })
                  .margin({ top: 8 })
              }
              .width('100%')
              .padding({ left: 14, right: 14, top: 12, bottom: 12 })
              .backgroundColor(this.selectedListId === list.id ? colorsFor(this.themeKey).primarySoft : colorsFor(this.themeKey).soft)
              .borderRadius(16)
              .border({
                width: 1.5,
                color: this.selectedListId === list.id ? colorsFor(this.themeKey).primary : colorsFor(this.themeKey).soft
              })
              .animation(Motion.color())
              .clickEffect(Motion.pressCard())
              .alignItems(HorizontalAlign.Start)
              .onClick(() => {
                this.openList(list);
              })
            }, (list: ListSummary) => `${list.id}-${list.learnedCount}-${list.id === this.selectedListId ? 's' : 'n'}`)
          }
          .width('100%')
          .padding({ bottom: 16 })
        }
        .layoutWeight(1)
        .width('100%')
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
    }
    .height('100%')
    .width('100%')
  }

  @Builder
  EntriesPane(showBack: boolean) {
    Column() {
      if (showBack) {
        Text(this.hasCurrentBook() ? `‹ ${this.bookTitle()}` : '‹ 返回 List')
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(colorsFor(this.themeKey).primary)
          .padding({ top: 4, bottom: 8, right: 8 })
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .clickEffect(Motion.pressButton())
          .onClick(() => {
            this.backToLists();
          })
      }
      if (this.hasCurrentList()) {
        Text(this.listTitle())
          .fontSize(19)
          .fontWeight(FontWeight.Bold)
          .fontColor(colorsFor(this.themeKey).text)
          .width('100%')
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.listUnit().length > 0) {
          Text(this.listUnit())
            .fontSize(12)
            .fontColor(colorsFor(this.themeKey).primary)
            .width('100%')
            .margin({ top: 2 })
        }
        Text(this.listMeta())
          .fontSize(12)
          .fontColor(colorsFor(this.themeKey).textSecondary)
          .width('100%')
          .margin({ top: 4, bottom: 10 })
      } else {
        Text('从列表中选择一个 List 查看词条')
          .fontSize(14)
          .fontColor(colorsFor(this.themeKey).textSecondary)
          .margin({ top: 20 })
      }

      if (this.loadingEntries) {
        Column() {
          LoadingProgress()
            .width(28)
            .height(28)
            .color(colorsFor(this.themeKey).primary)
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
      } else if (this.hasCurrentList()) {
        Scroll() {
          Column({ space: 8 }) {
            ForEach(this.entries, (entry: EntryDetail) => {
              Row() {
                Text(entry.no)
                  .fontSize(11)
                  .fontColor(colorsFor(this.themeKey).textSecondary)
                  .width(44)
                  .padding({ top: 2 })
                Column() {
                  Row() {
                    if (entry.derivative) {
                      Text('派生')
                        .fontSize(10)
                        .fontColor(colorsFor(this.themeKey).primaryDark)
                        .backgroundColor(colorsFor(this.themeKey).badgeBg)
                        .borderRadius(6)
                        .padding({ left: 5, right: 5, top: 2, bottom: 2 })
                        .margin({ right: 6 })
                    }
                    Text(entry.word)
                      .fontSize(16)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(colorsFor(this.themeKey).text)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .layoutWeight(1)
                  }
                  .width('100%')
                  .alignItems(VerticalAlign.Center)
                  if (entry.phonetic !== null && entry.phonetic.length > 0) {
                    Text(entry.phonetic)
                      .fontSize(12)
                      .fontColor(colorsFor(this.themeKey).textSecondary)
                      .margin({ top: 2 })
                      .width('100%')
                  }
                  Text(entry.meaning)
                    .fontSize(13)
                    .lineHeight(19)
                    .fontColor(colorsFor(this.themeKey).textSecondary)
                    .maxLines(2)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .margin({ top: 3 })
                    .width('100%')
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
                .margin({ left: 4, right: 6 })
                .clickEffect(Motion.pressCard())
                .onClick(() => {
                  this.openEntry(entry);
                })

                Text(entry.starred ? '★' : '☆')
                  .fontSize(20)
                  .fontColor(entry.starred ? colorsFor(this.themeKey).star : colorsFor(this.themeKey).textSecondary)
                  .padding({ left: 2, right: 2, top: 6, bottom: 6 })
                Text('▶')
                  .fontSize(12)
                  .fontColor(colorsFor(this.themeKey).primary)
                  .padding({ left: 8, right: 4, top: 8, bottom: 8 })
                  .clickEffect(Motion.pressButton())
                  .onClick(() => {
                    this.speak(entry.word);
                  })
              }
              .width('100%')
              .padding({ left: 10, right: 8, top: 10, bottom: 10 })
              .backgroundColor(colorsFor(this.themeKey).soft)
              .borderRadius(14)
              .alignItems(VerticalAlign.Top)
            }, (entry: EntryDetail) => `${entry.id}-${entry.starred ? 's' : 'n'}-${entry.word}-${entry.meaning}`)
          }
          .width('100%')
          .padding({ bottom: 20 })
        }
        .layoutWeight(1)
        .width('100%')
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
    }
    .height('100%')
    .width('100%')
  }

  @Builder
  EntryOverlay() {
    if (this.editingEntry !== null) {
      Column() {
        Column() {
          if (!this.entryEditing) {
            Scroll() {
              Column() {
                Row() {
                  Text(this.entryNoText())
                    .fontSize(12)
                    .fontColor(colorsFor(this.themeKey).textSecondary)
                  Blank()
                  if (this.entryDerivative()) {
                    Text('派生词')
                      .fontSize(11)
                      .fontColor(colorsFor(this.themeKey).primaryDark)
                      .backgroundColor(colorsFor(this.themeKey).badgeBg)
                      .borderRadius(8)
                      .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                  }
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)

                Text(this.entryWordText())
                  .fontSize(32)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(colorsFor(this.themeKey).text)
                  .width('100%')
                  .margin({ top: 10 })
                  .textAlign(TextAlign.Center)
                if (this.entryPhoneticText().length > 0) {
                  Text(this.entryPhoneticText())
                    .fontSize(14)
                    .fontColor(colorsFor(this.themeKey).textSecondary)
                    .margin({ top: 4 })
                    .textAlign(TextAlign.Center)
                    .width('100%')
                }
                Row() {
                  GhostButton({
                    label: '▶ 朗读',
                    compact: true,
                    heightVp: 38,
                    onTap: () => {
                      this.speak(this.entryWordText());
                    }
                  })
                  GhostButton({
                    label: this.entryStarred() ? '★ 取消星标' : '☆ 星标',
                    compact: true,
                    heightVp: 38,
                    onTap: () => {
                      this.toggleEntryStar();
                    }
                  })
                    .margin({ left: 8 })
                }
                .margin({ top: 12 })

                Text('词性及释义')
                  .fontSize(11)
                  .fontColor(colorsFor(this.themeKey).textSecondary)
                  .width('100%')
                  .margin({ top: 18 })
                Text(this.entryMeaningText())
                  .fontSize(17)
                  .lineHeight(27)
                  .fontColor(colorsFor(this.themeKey).text)
                  .width('100%')
                  .margin({ top: 6 })
              }
              .width('100%')
              .padding(20)
              .alignItems(HorizontalAlign.Start)
            }
            .constraintSize({ maxHeight: 360 })
            .scrollBar(BarState.Off)

            Row({ space: 10 }) {
              GhostButton({
                label: '关闭',
                heightVp: 44,
                onTap: () => {
                  this.closeEntry();
                }
              })
                .layoutWeight(1)
              PrimaryButton({
                label: '编辑',
                heightVp: 44,
                onTap: () => {
                  this.startEdit();
                }
              })
                .layoutWeight(1)
            }
            .width('100%')
            .padding({ left: 20, right: 20, bottom: 18 })
          } else {
            Scroll() {
              Column() {
                Text('编辑词条')
                  .fontSize(19)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(colorsFor(this.themeKey).text)
                  .width('100%')
                Text('单词')
                  .fontSize(12)
                  .fontColor(colorsFor(this.themeKey).textSecondary)
                  .width('100%')
                  .margin({ top: 14 })
                TextInput({ text: this.editWord })
                  .height(46)
                  .fontSize(16)
                  .backgroundColor(colorsFor(this.themeKey).soft)
                  .borderRadius(12)
                  .margin({ top: 6 })
                  .onChange((value: string) => {
                    this.editWord = value;
                  })
                Text('音标（可留空）')
                  .fontSize(12)
                  .fontColor(colorsFor(this.themeKey).textSecondary)
                  .width('100%')
                  .margin({ top: 12 })
                TextInput({ text: this.editPhonetic })
                  .height(46)
                  .fontSize(15)
                  .backgroundColor(colorsFor(this.themeKey).soft)
                  .borderRadius(12)
                  .margin({ top: 6 })
                  .onChange((value: string) => {
                    this.editPhonetic = value;
                  })
                Text('词性及释义')
                  .fontSize(12)
                  .fontColor(colorsFor(this.themeKey).textSecondary)
                  .width('100%')
                  .margin({ top: 12 })
                TextArea({ text: this.editMeaning })
                  .height(118)
                  .fontSize(15)
                  .backgroundColor(colorsFor(this.themeKey).soft)
                  .borderRadius(12)
                  .margin({ top: 6 })
                  .onChange((value: string) => {
                    this.editMeaning = value;
                  })
              }
              .width('100%')
              .padding({ left: 20, right: 20, top: 20, bottom: 8 })
              .alignItems(HorizontalAlign.Start)
            }
            .constraintSize({ maxHeight: 430 })
            .scrollBar(BarState.Off)

            Row({ space: 10 }) {
              GhostButton({
                label: '取消',
                heightVp: 44,
                onTap: () => {
                  this.entryEditing = false;
                }
              })
                .layoutWeight(1)
              PrimaryButton({
                label: '保存',
                heightVp: 44,
                onTap: () => {
                  this.saveEntry();
                }
              })
                .layoutWeight(1)
            }
            .width('100%')
            .padding({ left: 20, right: 20, bottom: 18 })
          }
        }
        .width('90%')
        .constraintSize({ maxWidth: 540 })
        .backgroundColor(colorsFor(this.themeKey).surface)
        .borderRadius(24)
        .shadow({ radius: 44, color: colorsFor(this.themeKey).dialogShadow, offsetX: 0, offsetY: 18 })
        .transition(Motion.modalPanel())
      }
      .width('100%')
      .height('100%')
      .backgroundColor(colorsFor(this.themeKey).scrim)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .transition(Motion.scrim())
    }
  }

  private entryDetail(): EntryDetail {
    return this.editingEntry as EntryDetail;
  }

  private entryNoText(): string {
    const e = this.editingEntry;
    return e === null ? '' : e.no;
  }

  private entryWordText(): string {
    const e = this.editingEntry;
    return e === null ? '' : e.word;
  }

  private entryPhoneticText(): string {
    const e = this.editingEntry;
    if (e === null || e.phonetic === null) {
      return '';
    }
    return e.phonetic;
  }

  private entryMeaningText(): string {
    const e = this.editingEntry;
    return e === null ? '' : e.meaning;
  }

  private entryStarred(): boolean {
    const e = this.editingEntry;
    return e !== null && e.starred;
  }

  private entryDerivative(): boolean {
    const e = this.editingEntry;
    return e !== null && e.derivative;
  }

  build() {
    Stack() {
      Column() {
        Row() {
          PageHeader({
            title: '词书',
            subtitle: '导入和管理你的 .wsbook.json 词书'
          })
            .layoutWeight(1)
          PrimaryButton({
            label: '导入词书',
            compact: true,
            heightVp: 40,
            onTap: () => {
              this.onImport();
            }
          })
            .margin({ left: 12 })
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 18, bottom: 12 })
        .alignItems(VerticalAlign.Center)

        if (this.books.length === 0) {
          EmptyStateView({
            iconText: '书',
            title: '还没有词书',
            body: '词芽不内置任何词书。请先在电脑上按《词书导入规范 v1》把文档处理成 .wsbook.json，再点「导入词书」。',
            actionLabel: '导入词书',
            onAction: () => {
              this.onImport();
            }
          })
            .layoutWeight(1)
            .padding({ bottom: this.bottomInset })
        } else if (this.wide) {
          Row({ space: 16 }) {
            Column() {
              this.BookListPane(true)
            }
            .width(280)
            .height('100%')

            Column() {
              this.ListsPane(false)
            }
            .width(236)
            .height('100%')

            Column() {
              this.EntriesPane(false)
            }
            .layoutWeight(1)
            .height('100%')
          }
          .width('100%')
          .layoutWeight(1)
          .padding({ left: 20, right: 20, bottom: 16 + this.bottomInset })
          .alignItems(VerticalAlign.Top)
        } else if (this.selectedBookId < 0) {
          Column() {
            this.BookListPane(false)
          }
          .layoutWeight(1)
          .width('100%')
          .padding({ left: 20, right: 20, bottom: 12 + this.bottomInset })
          .transition(Motion.pane(this.paneForward))
        } else if (this.selectedListId < 0) {
          Column() {
            this.ListsPane(true)
          }
          .layoutWeight(1)
          .width('100%')
          .padding({ left: 20, right: 20, bottom: 12 + this.bottomInset })
          .transition(Motion.pane(this.paneForward))
        } else {
          Column() {
            this.EntriesPane(true)
          }
          .layoutWeight(1)
          .width('100%')
          .padding({ left: 20, right: 20, bottom: 12 + this.bottomInset })
          .transition(Motion.pane(this.paneForward))
        }
      }
      .width('100%')
      .height('100%')

      if (this.editingEntry !== null) {
        this.EntryOverlay()
      }
    }
    .width('100%')
    .height('100%')
    .onAreaChange((_oldValue: Area, newValue: Area) => {
      const w = widthOf(newValue.width);
      if (w > 0) {
        const wasWide = this.wide;
        this.wide = w >= 860;
        if (!wasWide && this.wide && this.books.length > 0) {
          if (this.selectedBookId < 0) {
            this.openBook(this.books[0]);
          } else if (this.selectedListId < 0 && this.lists.length > 0) {
            this.openList(this.lists[0]);
          }
        }
      }
    })
  }
}
