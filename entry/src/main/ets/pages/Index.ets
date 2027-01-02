import { common } from '@kit.AbilityKit';
import { fileIo as fs, picker } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import { SymbolGlyphModifier } from '@kit.ArkUI';
import { DividerMode, HdsTabs, HdsTabsController, hdsMaterial } from '@kit.UIDesignKit';
import { AppServices } from '../AppServices';
import {
  BackupPreview,
  BookSummary,
  ImportIssue,
  KIND_NEW,
  MODE_CHOICE,
  MODE_FLIP,
  MODE_SPELL,
  ParseOutcome,
  ParsedBook,
} from '../model/Models';
import { WordBookImporter } from '../data/Importer';
import { ReminderService } from '../reminder/ReminderService';
import { formatTimestamp } from '../study/DateUtil';
import {
  AmbientBackdrop,
  GhostButton,
  PrimaryButton,
  showToast,
  widthOf,
} from './Common';
import {
  applyThemePrefs,
  colorsFor,
  syncSystemColorMode,
} from '../theme/Theme';
import { Motion, MotionDuration } from '../theme/Motion';
import { TodayView } from './TodayView';
import { StudyView } from './StudyView';
import { BooksView } from './BooksView';
import { NotebookView } from './NotebookView';
import { StatsView } from './StatsView';
import { SettingsView } from './SettingsView';

const MAX_BACKUP_BYTES: number = 32 * 1024 * 1024;
const TAB_TODAY: string = 'today';
const TAB_BOOKS: string = 'books';
const TAB_NOTEBOOK: string = 'notebook';
const TAB_STATS: string = 'stats';
const TAB_SETTINGS: string = 'settings';

interface TabDef {
  key: string;
  label: string;
}

const TABS: TabDef[] = [
  { key: TAB_TODAY, label: '今日' },
  { key: TAB_BOOKS, label: '词书' },
  { key: TAB_NOTEBOOK, label: '生词本' },
  { key: TAB_STATS, label: '统计' },
  { key: TAB_SETTINGS, label: '设置' },
];

function tabIndexOf(key: string): number {
  for (let i = 0; i < TABS.length; i++) {
    if (TABS[i].key === key) {
      return i;
    }
  }
  return 0;
}

function errorMessageOf(e: Object): string {
  const err = e as Error;
  if (err.message !== undefined && err.message.length > 0) {
    return err.message;
  }
  return '操作失败，请重试';
}

function isPickerCancel(e: Object): boolean {
  const err = e as BusinessError;
  if (err.code === 13900042) {
    return true;
  }
  const msg = err.message !== undefined ? err.message.toLowerCase() : '';
  return msg.indexOf('cancel') >= 0 || msg.indexOf('取消') >= 0;
}

function fileNameOf(uri: string): string {
  const parts = uri.split('/');
  const last = parts.length > 0 ? parts[parts.length - 1] : uri;
  try {
    return decodeURIComponent(last);
  } catch (e) {
    return last;
  }
}

async function readFileBytes(uri: string, maxBytes: number, tooLargeMessage: string): Promise<Uint8Array> {
  const file = fs.openSync(uri, fs.OpenMode.READ_ONLY);
  try {
    const stat = fs.statSync(file.fd);
    const size = stat.size;
    if (size > maxBytes) {
      throw new Error(tooLargeMessage);
    }
    if (size <= 0) {
      return new Uint8Array(0);
    }
    const buffer = new ArrayBuffer(size);
    const readLen = fs.readSync(file.fd, buffer);
    const out = new Uint8Array(readLen);
    out.set(new Uint8Array(buffer, 0, readLen));
    return out;
  } finally {
    fs.closeSync(file.fd);
  }
}

function backupStamp(): string {
  const d = new Date();
  const p = (v: number): string => v < 10 ? `0${v}` : `${v}`;
  return `${d.getFullYear()}${p(d.getMonth() + 1)}${p(d.getDate())}-${p(d.getHours())}${p(d.getMinutes())}`;
}

@Component
struct SideNav {
  @StorageProp('wsThemeKey') themeKey: string = '';
  @Prop active: string = TAB_TODAY;
  onSwitch: (key: string) => void = () => {};

  private symbolOf(key: string, selected: boolean): Resource {
    if (key === TAB_TODAY) {
      return selected ? $r('sys.symbol.house_fill') : $r('sys.symbol.house');
    }
    if (key === TAB_BOOKS) {
      return selected ? $r('sys.symbol.book_pages_fill') : $r('sys.symbol.book_pages');
    }
    if (key === TAB_NOTEBOOK) {
      return selected ? $r('sys.symbol.star_fill') : $r('sys.symbol.star');
    }
    if (key === TAB_STATS) {
      return $r('sys.symbol.histogram');
    }
    return selected ? $r('sys.symbol.gearshape_fill') : $r('sys.symbol.gearshape');
  }

  @Builder
  Item(tab: TabDef) {
    Row({ space: 10 }) {
      SymbolGlyph(this.symbolOf(tab.key, this.active === tab.key))
        .fontSize(21)
        .fontColor([this.active === tab.key ? colorsFor(this.themeKey).primaryDark : colorsFor(this.themeKey).textSecondary])
        .width(28)
        .height(28)
      Text(tab.label)
        .fontSize(14)
        .fontWeight(this.active === tab.key ? FontWeight.Bold : FontWeight.Regular)
        .fontColor(this.active === tab.key ? colorsFor(this.themeKey).primaryDark : colorsFor(this.themeKey).text)
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 10, bottom: 10 })
    .backgroundColor(this.active === tab.key ? colorsFor(this.themeKey).primarySoft : '#00000000')
    .borderRadius(16)
    .alignItems(VerticalAlign.Center)
    .animation(Motion.color())
    .clickEffect(Motion.pressButton())
    .onClick(() => {
      this.onSwitch(tab.key);
    })
  }

  build() {
    Column({ space: 6 }) {
      ForEach(TABS, (tab: TabDef) => {
        this.Item(tab)
      }, (tab: TabDef) => `${tab.key}-${this.active === tab.key ? '1' : '0'}`)
    }
    .width('100%')
  }
}

@Entry
@Component
struct Index {
  @StorageProp('wsThemeKey') themeKey: string = '';
  @State ready: boolean = false;
  @State initError: string = '';
  @State tab: string = TAB_TODAY;
  @State books: BookSummary[] = [];
  @State activeBookId: number = -1;
  @State reviewMode: string = MODE_FLIP;
  @State revision: number = 0;
  @State rootWidth: number = 0;
  @State studyKind: string = '';
  @State studyMode: string = MODE_FLIP;

  @State dialogKind: string = '';
  @State dialogTitle: string = '';
  @State dialogMessage: string = '';
  @State dialogDetail: string = '';
  @State dialogIssues: string[] = [];
  @State dialogBusy: boolean = false;
  @State dialogDanger: boolean = false;
  @State pendingBook: ParsedBook | null = null;
  @State pendingBookWarnings: string[] = [];
  @State pendingBackupJson: string = '';
  private tabsController: HdsTabsController = new HdsTabsController();

  async aboutToAppear(): Promise<void> {
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      await AppServices.db.init(ctx);
      await AppServices.prefs.init(ctx);
      const pref = await AppServices.prefs.load();
      applyThemePrefs(pref.themePalette, pref.themeMode);
      syncSystemColorMode(ctx);
      await this.reloadState();
      this.ready = true;
      try {
        await ReminderService.rescheduleIfEnabled(AppServices.prefs);
      } catch (e) {
        // 提醒重建失败不影响主流程
      }
    } catch (e) {
      this.initError = errorMessageOf(e);
      this.ready = true;
    }
  }

  private async reloadState(): Promise<void> {
    const snapshot = await AppServices.prefs.load();
    const books = await AppServices.db.getBooks();
    let active = snapshot.activeBookId;
    const stillExists = books.some((b: BookSummary) => b.id === active);
    if (!stillExists) {
      active = books.length > 0 ? books[0].id : -1;
      if (active !== snapshot.activeBookId) {
        await AppServices.prefs.setActiveBook(active);
      }
    }
    this.books = books;
    this.activeBookId = active;
    this.reviewMode = snapshot.reviewMode;
  }

  private async refresh(): Promise<void> {
    try {
      await this.reloadState();
    } catch (e) {
      // keep existing state on transient failure
    }
    this.revision++;
  }

  private async switchBook(bookId: number): Promise<void> {
    try {
      await AppServices.prefs.setActiveBook(bookId);
      this.activeBookId = bookId;
      this.revision++;
    } catch (e) {
      showToast('切换词书失败，请重试');
    }
  }

  private async changeReviewMode(mode: string): Promise<void> {
    try {
      await AppServices.prefs.setReviewMode(mode);
      this.reviewMode = mode;
    } catch (e) {
      showToast('切换复习方式失败，请重试');
    }
  }

  private startStudy(kind: string, mode: string): void {
    this.studyMode = kind === KIND_NEW ? MODE_FLIP : mode;
    this.studyKind = kind;
  }

  private exitStudy(): void {
    this.studyKind = '';
    this.studyMode = MODE_FLIP;
    this.refresh();
  }

  // ---------- 弹层 ----------

  private resetDialog(): void {
    this.dialogKind = '';
    this.dialogTitle = '';
    this.dialogMessage = '';
    this.dialogDetail = '';
    this.dialogIssues = [];
    this.dialogBusy = false;
    this.dialogDanger = false;
    this.pendingBook = null;
    this.pendingBookWarnings = [];
    this.pendingBackupJson = '';
  }

  private closeDialog(): void {
    if (this.dialogBusy) {
      return;
    }
    this.resetDialog();
  }

  private showInfo(title: string, message: string, detail: string, issues: string[]): void {
    this.dialogKind = 'info';
    this.dialogTitle = title;
    this.dialogMessage = message;
    this.dialogDetail = detail;
    this.dialogIssues = issues;
    this.dialogBusy = false;
    this.dialogDanger = false;
    this.pendingBook = null;
    this.pendingBookWarnings = [];
    this.pendingBackupJson = '';
  }

  private showError(title: string, message: string, issues: string[]): void {
    this.dialogKind = 'error';
    this.dialogTitle = title;
    this.dialogMessage = message;
    this.dialogDetail = '';
    this.dialogIssues = issues;
    this.dialogBusy = false;
    this.dialogDanger = false;
    this.pendingBook = null;
    this.pendingBookWarnings = [];
    this.pendingBackupJson = '';
  }

  private showProgress(title: string): void {
    this.dialogKind = 'progress';
    this.dialogTitle = title;
    this.dialogMessage = '';
    this.dialogDetail = '';
    this.dialogIssues = [];
    this.dialogBusy = true;
    this.dialogDanger = false;
  }

  private issueLines(issues: ImportIssue[], limit: number): string[] {
    const lines: string[] = [];
    const count = Math.min(issues.length, limit);
    for (let i = 0; i < count; i++) {
      const issue = issues[i];
      lines.push(`${issue.code} · ${issue.where}：${issue.message}`);
    }
    if (issues.length > limit) {
      lines.push(`… 还有 ${issues.length - limit} 条未显示`);
    }
    return lines;
  }

  private warningLines(issues: ImportIssue[]): string[] {
    const lines: string[] = [];
    const count = Math.min(issues.length, 50);
    for (let i = 0; i < count; i++) {
      const issue = issues[i];
      lines.push(`提示 ${issue.code} · ${issue.where}：${issue.message}`);
    }
    if (issues.length > 50) {
      lines.push(`… 还有 ${issues.length - 50} 条提示未显示`);
    }
    return lines;
  }

  // ---------- 导入词书 ----------

  private async pickWordBook(): Promise<void> {
    let uris: string[] = [];
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      const documentPicker = new picker.DocumentViewPicker(ctx);
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      uris = await documentPicker.select(options);
    } catch (e) {
      if (!isPickerCancel(e)) {
        this.showError('无法打开文件选择器', errorMessageOf(e), []);
      }
      return;
    }
    if (uris.length === 0) {
      return;
    }
    const uri = uris[0];
    const fileName = fileNameOf(uri);
    let bytes: Uint8Array;
    try {
      bytes = await readFileBytes(uri, WordBookImporter.MAX_FILE_BYTES, '词书文件超过 8 MB 上限，无法导入');
    } catch (e) {
      this.showError('读取词书失败', errorMessageOf(e), [`文件：${fileName}`]);
      return;
    }
    let outcome: ParseOutcome;
    try {
      outcome = WordBookImporter.parseBytes(bytes);
    } catch (e) {
      this.showError('词书解析失败', errorMessageOf(e), [`文件：${fileName}`]);
      return;
    }
    if (!outcome.ok || outcome.book === null) {
      this.showError(
        '词书解析失败',
        `文件「${fileName}」不符合《词书导入规范 v1》，已停止导入，当前数据未改动。请修正后重试。`,
        this.issueLines(outcome.errors, 50)
      );
      return;
    }
    const book: ParsedBook = outcome.book;
    const warns = this.warningLines(outcome.warnings);
    const existing = this.books.find((b: BookSummary) => b.title === book.title);
    if (existing !== undefined) {
      this.pendingBook = book;
      this.pendingBookWarnings = warns;
      this.dialogKind = 'overwrite';
      this.dialogTitle = '覆盖同名?';
      this.dialogMessage =
        `词书里已经有一本《${book.title}》。\n继续导入会用新文件替换它，并按小写单词匹配保留已学进度与复习计划。`;
      this.dialogDetail = `新文件：${book.lists.length} 个 List · ${book.entryCount} 条词条`;
      this.dialogIssues = warns;
      this.dialogBusy = false;
      this.dialogDanger = false;
    } else {
      await this.performImport(book, warns);
    }
  }

  private async performImport(book: ParsedBook, warnings: string[]): Promise<void> {
    this.showProgress('正在导入词书…');
    try {
      await AppServices.db.importBook(book);
      await this.refresh();
      const detail = `${book.lists.length} 个 List · ${book.entryCount} 条词条（主词 ${book.mainCount} · 派生词 ${book.derivativeCount}）`;
      this.showInfo('导入成功', `《${book.title}》已导入。`, detail, warnings);
    } catch (e) {
      this.showError('导入失败', errorMessageOf(e), []);
    }
  }

  // ---------- 备份 ----------

  private async exportBackup(): Promise<void> {
    let json = '';
    try {
      json = await AppServices.db.exportBackupJson(this.activeBookId, this.reviewMode);
    } catch (e) {
      this.showError('导出备份失败', errorMessageOf(e), []);
      return;
    }
    const stamp = backupStamp();
    const fileName = `wordsprout-backup-${stamp}.json`;
    let uris: string[] = [];
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      const documentPicker = new picker.DocumentViewPicker(ctx);
      const options = new picker.DocumentSaveOptions();
      options.newFileNames = [fileName];
      uris = await documentPicker.save(options);
    } catch (e) {
      if (!isPickerCancel(e)) {
        this.showError('导出备份失败', errorMessageOf(e), []);
      }
      return;
    }
    if (uris.length === 0) {
      return;
    }
    try {
      const file = fs.openSync(uris[0], fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      try {
        fs.writeSync(file.fd, json);
      } finally {
        fs.closeSync(file.fd);
      }
      this.showInfo(
        '备份已导出',
        '备份文件已保存到你选择的位置，可用于安卓版词芽或本机恢复。',
        `文件名：${fileName}\n内容：${this.books.length} 本词书 · 全部学习进度、生词本与统计`,
        []
      );
    } catch (e) {
      this.showError('写入备份失败', errorMessageOf(e), []);
    }
  }

  private async pickBackup(): Promise<void> {
    let uris: string[] = [];
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      const documentPicker = new picker.DocumentViewPicker(ctx);
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      uris = await documentPicker.select(options);
    } catch (e) {
      if (!isPickerCancel(e)) {
        this.showError('无法打开文件选择器', errorMessageOf(e), []);
      }
      return;
    }
    if (uris.length === 0) {
      return;
    }
    const fileName = fileNameOf(uris[0]);
    let bytes: Uint8Array;
    try {
      bytes = await readFileBytes(uris[0], MAX_BACKUP_BYTES, '备份文件超过 32 MB 上限，无法恢复');
    } catch (e) {
      this.showError('读取备份失败', errorMessageOf(e), [`文件：${fileName}`]);
      return;
    }
    let json = '';
    try {
      const decoder = util.TextDecoder.create('utf-8', { fatal: true, ignoreBOM: false });
      json = decoder.decodeToString(bytes);
      if (json.length > 0 && json.charCodeAt(0) === 0xFEFF) {
        json = json.substring(1);
      }
    } catch (e) {
      this.showError('备份无法恢复', '文件不是有效的 UTF-8 文本。', [`文件：${fileName}`]);
      return;
    }
    let preview: BackupPreview;
    try {
      preview = AppServices.db.previewBackupJson(json);
    } catch (e) {
      this.showError('备份无法恢复', errorMessageOf(e), [`文件：${fileName}`]);
      return;
    }
    this.pendingBackupJson = json;
    this.dialogKind = 'backup_confirm';
    this.dialogTitle = '恢复备份？';
    this.dialogMessage =
      '恢复备份会覆盖当前全部词书、学习进度、生词本、学习计划和统计，无法撤销。确认前请先确认当前数据已无需保留。';
    let detail = `词书 ${preview.bookCount} 本 · List ${preview.listCount} 个 · 词条 ${preview.entryCount} 条\n复习记录 ${preview.logCount} 条`;
    if (preview.exportedAt !== null) {
      detail = `${detail}\n导出时间：${formatTimestamp(preview.exportedAt)}`;
    }
    detail = `${detail}\n来源：${fileName}`;
    this.dialogDetail = detail;
    this.dialogIssues = [];
    this.dialogBusy = false;
    this.dialogDanger = true;
  }

  private async performRestore(json: string): Promise<void> {
    this.showProgress('正在恢复备份…');
    try {
      const preview = await AppServices.db.restoreBackupJson(json);
      const books = await AppServices.db.getBooks();
      let active = preview.activeBookId !== null ? preview.activeBookId : -1;
      if (!books.some((b: BookSummary) => b.id === active)) {
        active = books.length > 0 ? books[0].id : -1;
      }
      await AppServices.prefs.setActiveBook(active);
      if (preview.reviewMode !== null &&
        (preview.reviewMode === MODE_FLIP || preview.reviewMode === MODE_CHOICE || preview.reviewMode === MODE_SPELL)) {
        await AppServices.prefs.setReviewMode(preview.reviewMode);
      }
      this.studyKind = '';
      this.studyMode = MODE_FLIP;
      await this.refresh();
      this.showInfo(
        '备份已恢复',
        `已恢复 ${preview.bookCount} 本词书、${preview.entryCount} 条词条和 ${preview.logCount} 条复习记录。`,
        '当前新学词书和学习进度已恢复到备份时的状态。',
        []
      );
    } catch (e) {
      this.showError('恢复备份失败', errorMessageOf(e), []);
    }
  }

  private async confirmDialog(): Promise<void> {
    if (this.dialogBusy) {
      return;
    }
    if (this.dialogKind === 'overwrite') {
      const book = this.pendingBook;
      const warns = this.pendingBookWarnings;
      if (book !== null) {
        await this.performImport(book, warns);
      }
    } else if (this.dialogKind === 'backup_confirm') {
      const json = this.pendingBackupJson;
      if (json.length > 0) {
        await this.performRestore(json);
      }
    }
  }

  private navWidth(): number {
    return this.rootWidth >= 600 ? 188 : 0;
  }

  private bottomInset(): number {
    return this.rootWidth >= 600 ? 0 : 96;
  }

  private currentTabIndex(): number {
    return tabIndexOf(this.tab);
  }

  private switchTab(key: string): void {
    if (this.tab === key) {
      return;
    }
    this.tab = key;
  }

  private makeTabBar(label: string, normalRes: Resource, selectedRes: Resource): BottomTabBarStyle {
    const normal = new SymbolGlyphModifier(normalRes);
    normal.fontColor([colorsFor(this.themeKey).textSecondary]);
    normal.fontSize(22);
    const selected = new SymbolGlyphModifier(selectedRes);
    selected.fontColor([colorsFor(this.themeKey).primaryDark]);
    selected.fontSize(22);
    return new BottomTabBarStyle({ normal: normal, selected: selected }, label)
      .labelStyle({
        selectedColor: colorsFor(this.themeKey).primaryDark,
        unselectedColor: colorsFor(this.themeKey).textSecondary,
        font: { size: 10, weight: FontWeight.Medium }
      });
  }

  private tabBarOf(key: string): BottomTabBarStyle {
    if (key === TAB_TODAY) {
      return this.makeTabBar('今日', $r('sys.symbol.house'), $r('sys.symbol.house_fill'));
    }
    if (key === TAB_BOOKS) {
      return this.makeTabBar('词书', $r('sys.symbol.book_pages'), $r('sys.symbol.book_pages_fill'));
    }
    if (key === TAB_NOTEBOOK) {
      return this.makeTabBar('生词本', $r('sys.symbol.star'), $r('sys.symbol.star_fill'));
    }
    if (key === TAB_STATS) {
      return this.makeTabBar('统计', $r('sys.symbol.histogram'), $r('sys.symbol.histogram'));
    }
    return this.makeTabBar('设置', $r('sys.symbol.gearshape'), $r('sys.symbol.gearshape_fill'));
  }

  @Builder
  MainContent(tabKey: string) {
    if (tabKey === TAB_TODAY) {
      Column() {
        TodayView({
          books: this.books,
          activeBookId: this.activeBookId,
          reviewMode: this.reviewMode,
          revision: this.revision,
          bottomInset: this.bottomInset(),
          onGoBooks: () => {
            this.switchTab(TAB_BOOKS);
          },
          onSwitchBook: (id: number) => {
            this.switchBook(id);
          },
          onChangeReviewMode: (mode: string) => {
            this.changeReviewMode(mode);
          },
          onChanged: () => {
            this.refresh();
          },
          onStartStudy: (kind: string, mode: string) => {
            this.startStudy(kind, mode);
          }
        })
      }
      .width('100%')
      .height('100%')
      .transition(Motion.tabFade())
    } else if (tabKey === TAB_BOOKS) {
      Column() {
        BooksView({
          books: this.books,
          activeBookId: this.activeBookId,
          revision: this.revision,
          bottomInset: this.bottomInset(),
          onImport: () => {
            this.pickWordBook();
          },
          onChanged: () => {
            this.refresh();
          },
          onSwitchBook: (id: number) => {
            this.switchBook(id);
          }
        })
      }
      .width('100%')
      .height('100%')
      .transition(Motion.tabFade())
    } else if (tabKey === TAB_NOTEBOOK) {
      Column() {
        NotebookView({
          revision: this.revision,
          bottomInset: this.bottomInset(),
          onChanged: () => {
            this.refresh();
          }
        })
      }
      .width('100%')
      .height('100%')
      .transition(Motion.tabFade())
    } else if (tabKey === TAB_STATS) {
      Column() {
        StatsView({
          revision: this.revision,
          books: this.books,
          bottomInset: this.bottomInset()
        })
      }
      .width('100%')
      .height('100%')
      .transition(Motion.tabFade())
    } else {
      Column() {
        SettingsView({
          revision: this.revision,
          bottomInset: this.bottomInset(),
          onExport: () => {
            this.exportBackup();
          },
          onImport: () => {
            this.pickBackup();
          }
        })
      }
      .width('100%')
      .height('100%')
      .transition(Motion.tabFade())
    }
  }

  @Builder
  RootDialog() {
    Column() {
      Column() {
        if (this.dialogBusy) {
          LoadingProgress()
            .width(34)
            .height(34)
            .color(colorsFor(this.themeKey).primary)
          Text(this.dialogTitle)
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(colorsFor(this.themeKey).text)
            .margin({ top: 14 })
        } else {
          Scroll() {
            Column() {
              Text(this.dialogTitle)
                .fontSize(20)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.dialogDanger && this.dialogKind !== 'info' ? colorsFor(this.themeKey).danger : colorsFor(this.themeKey).text)
                .width('100%')
              if (this.dialogMessage.length > 0) {
                Text(this.dialogMessage)
                  .fontSize(14)
                  .lineHeight(22)
                  .fontColor(colorsFor(this.themeKey).text)
                  .margin({ top: 10 })
                  .width('100%')
              }
              if (this.dialogDetail.length > 0) {
                Text(this.dialogDetail)
                  .fontSize(12)
                  .lineHeight(19)
                  .fontColor(colorsFor(this.themeKey).textSecondary)
                  .backgroundColor(colorsFor(this.themeKey).soft)
                  .borderRadius(12)
                  .padding(12)
                  .margin({ top: 12 })
                  .width('100%')
              }
              if (this.dialogIssues.length > 0) {
                Column({ space: 6 }) {
                  ForEach(this.dialogIssues, (line: string, idx: number) => {
                    Text(line)
                      .fontSize(11)
                      .lineHeight(17)
                      .fontColor(colorsFor(this.themeKey).danger)
                      .width('100%')
                  }, (line: string, idx: number) => `${idx}-${line}`)
                }
                .width('100%')
                .backgroundColor(colorsFor(this.themeKey).dangerPanelBg)
                .borderRadius(12)
                .padding(10)
                .margin({ top: 10 })
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
          .constraintSize({ maxHeight: 330 })
          .scrollBar(BarState.Off)

          Row({ space: 10 }) {
            if (this.dialogKind === 'overwrite' || this.dialogKind === 'backup_confirm') {
              GhostButton({
                label: '取消',
                heightVp: 46,
                onTap: () => {
                  this.closeDialog();
                }
              })
                .layoutWeight(1)
              PrimaryButton({
                label: this.dialogKind === 'overwrite' ? '覆盖并导入' : '覆盖并恢复',
                heightVp: 46,
                danger: this.dialogKind === 'backup_confirm',
                onTap: () => {
                  this.confirmDialog();
                }
              })
                .layoutWeight(1)
            } else {
              PrimaryButton({
                label: '知道了',
                heightVp: 46,
                fullWidth: true,
                onTap: () => {
                  this.closeDialog();
                }
              })
            }
          }
          .width('100%')
          .margin({ top: 18 })
        }
      }
      .width('88%')
      .constraintSize({ maxWidth: 560 })
      .padding(22)
      .backgroundColor(colorsFor(this.themeKey).surfaceGlass)
      .borderRadius(24)
      .border({ width: 1, color: colorsFor(this.themeKey).glassBorder })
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

  build() {
    Stack() {
      AmbientBackdrop()

      if (!this.ready) {
        Column() {
          Text('芽')
            .fontSize(30)
            .fontWeight(FontWeight.Bold)
            .fontColor(colorsFor(this.themeKey).primaryDark)
            .width(72)
            .height(72)
            .textAlign(TextAlign.Center)
            .linearGradient({ angle: 140, colors: [[colorsFor(this.themeKey).brandGrad1, 0.0], [colorsFor(this.themeKey).brandGrad2, 1.0]] })
            .borderRadius(24)
            .shadow({ radius: 30, color: colorsFor(this.themeKey).brandShadow, offsetX: 0, offsetY: 10 })
          LoadingProgress()
            .width(30)
            .height(30)
            .color(colorsFor(this.themeKey).primary)
            .margin({ top: 18 })
          Text('正在准备词芽…')
            .fontSize(13)
            .fontColor(colorsFor(this.themeKey).textSecondary)
            .margin({ top: 10 })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
      } else if (this.initError.length > 0) {
        Column() {
          Text('初始化失败')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor(colorsFor(this.themeKey).text)
          Text(this.initError)
            .fontSize(13)
            .lineHeight(21)
            .fontColor(colorsFor(this.themeKey).textSecondary)
            .textAlign(TextAlign.Center)
            .margin({ top: 10 })
        }
        .width('100%')
        .height('100%')
        .padding(24)
        .justifyContent(FlexAlign.Center)
      } else if (this.studyKind.length > 0) {
        Column() {
          StudyView({
            kind: this.studyKind,
            reviewMode: this.studyMode,
            onExit: () => {
              this.exitStudy();
            },
            onChanged: () => {
              this.refresh();
            }
          })
        }
        .width('100%')
        .height('100%')
        .transition(Motion.page(this.rootWidth >= 600))
      } else if (this.rootWidth >= 600) {
        Row() {
          Column() {
            Row({ space: 10 }) {
              Text('芽')
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor(colorsFor(this.themeKey).primaryDark)
                .width(36)
                .height(36)
                .textAlign(TextAlign.Center)
                .backgroundColor(colorsFor(this.themeKey).primarySoft)
                .borderRadius(12)
                .shadow({ radius: 12, color: colorsFor(this.themeKey).brandShadowSoft, offsetX: 0, offsetY: 4 })
              Text('词芽')
                .fontSize(20)
                .fontWeight(FontWeight.Bold)
                .fontColor(colorsFor(this.themeKey).text)
            }
            .width('100%')
            .padding({ left: 16, right: 16, top: 22, bottom: 22 })
            .alignItems(VerticalAlign.Center)

            Column() {
              SideNav({
                active: this.tab,
                onSwitch: (key: string) => {
                  this.switchTab(key);
                }
              })
            }
            .width('100%')
            .padding({ left: 12, right: 12 })
          }
          .width(this.navWidth())
          .height('100%')
          .backgroundColor(colorsFor(this.themeKey).railBg)
          .border({ width: { right: 1 }, color: colorsFor(this.themeKey).border })

          Column() {
            this.MainContent(this.tab)
          }
          .layoutWeight(1)
          .height('100%')
        }
        .width('100%')
        .height('100%')
      } else {
        HdsTabs({ controller: this.tabsController, index: this.currentTabIndex() }) {
          TabContent() {
            this.MainContent(TAB_TODAY)
          }
          .tabBar(this.tabBarOf(TAB_TODAY))

          TabContent() {
            this.MainContent(TAB_BOOKS)
          }
          .tabBar(this.tabBarOf(TAB_BOOKS))

          TabContent() {
            this.MainContent(TAB_NOTEBOOK)
          }
          .tabBar(this.tabBarOf(TAB_NOTEBOOK))

          TabContent() {
            this.MainContent(TAB_STATS)
          }
          .tabBar(this.tabBarOf(TAB_STATS))

          TabContent() {
            this.MainContent(TAB_SETTINGS)
          }
          .tabBar(this.tabBarOf(TAB_SETTINGS))
        }
        .width('100%')
        .height('100%')
        .vertical(false)
        .barPosition(BarPosition.End)
        .barOverlap(true)
        .scrollable(true)
        .animationDuration(MotionDuration.LARGE)
        .divider({ mode: DividerMode.NONE })
        .barMode(BarMode.Fixed)
        .barFloatingStyle({
          barBottomMargin: 16,
          adaptToHandedness: true,
          lightColor: colorsFor(this.themeKey).tabLight,
          gradientMask: { maskColor: colorsFor(this.themeKey).tabMask, maskHeight: 112 },
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        })
        .onChange((index: number) => {
          if (index >= 0 && index < TABS.length && this.tab !== TABS[index].key) {
            this.tab = TABS[index].key;
          }
        })
      }

      if (this.dialogKind.length > 0) {
        this.RootDialog()
      }
    }
    .width('100%')
    .height('100%')
    .onAreaChange((_oldValue: Area, newValue: Area) => {
      const w = widthOf(newValue.width);
      if (w > 0) {
        this.rootWidth = w;
      }
    })
  }
}
