import { common } from '@kit.AbilityKit';
import { notificationManager } from '@kit.NotificationKit';
import { AppServices } from '../AppServices';
import { PrefsSnapshot } from '../data/AppPrefs';
import { ReminderService } from '../reminder/ReminderService';
import {
  ChipButton,
  GhostButton,
  PageHeader,
  PrimaryButton,
  showToast,
} from './Common';
import {
  DEFAULT_THEME_MODE,
  DEFAULT_THEME_PALETTE,
  THEME_PALETTES,
  ThemeOption,
  applyThemeMode,
  applyThemePalette,
  colorsFor,
  paletteSwatchPrimary,
  paletteSwatchSecondary,
  syncSystemColorMode,
} from '../theme/Theme';
import { Motion } from '../theme/Motion';

function pad2(value: number): string {
  return value < 10 ? `0${value}` : `${value}`;
}

function clockText(hour: number, minute: number): string {
  return `${pad2(hour)}:${pad2(minute)}`;
}

@Component
export struct SettingsView {
  @StorageProp('wsThemeKey') themeKey: string = '';
  @Prop @Watch('onRevisionChanged') revision: number = 0;
  @Prop bottomInset: number = 0;
  onExport: () => void = () => {};
  onImport: () => void = () => {};

  @State reminderOn: boolean = false;
  @State hour: number = 20;
  @State minute: number = 0;
  @State busy: boolean = false;
  @State loaded: boolean = false;
  @State voiceStatus: string = 'UNKNOWN';
  @State voiceBusy: boolean = false;
  @State voiceProgress: string = '';
  @State themePalette: string = DEFAULT_THEME_PALETTE;
  @State themeMode: string = DEFAULT_THEME_MODE;
  @State autoPlayAudio: boolean = true;

  aboutToAppear(): void {
    this.load();
  }

  onRevisionChanged(): void {
    this.load();
  }

  private async refreshVoiceStatus(): Promise<void> {
    const status = await AppServices.tts.getEnglishVoiceStatus();
    this.voiceStatus = status;
  }

  private async onDownloadVoice(): Promise<void> {
    if (this.voiceBusy) {
      return;
    }
    this.voiceBusy = true;
    this.voiceProgress = '正在请求下载英文语音包…';
    const ok = await AppServices.tts.downloadEnglishVoice((text: string) => {
      this.voiceProgress = text;
    });
    this.voiceBusy = false;
    if (ok) {
      this.voiceProgress = '';
      this.voiceStatus = 'INSTALLED';
      showToast('英文语音包已下载，现在可以朗读单词了');
    } else {
      if (this.voiceProgress.length === 0) {
        this.voiceProgress = '未能下载英文语音包，请稍后重试';
      }
      await this.refreshVoiceStatus();
    }
  }

  private voiceStatusText(): string {
    if (this.voiceStatus === 'INSTALLED') {
      return '英文语音包已就绪（Laura），点击单词旁的朗读即可发音。';
    }
    if (this.voiceStatus === 'GA') {
      return '英文语音包尚未下载。下载一次后即可离线朗读，下载过程由系统语音服务完成。';
    }
    if (this.voiceStatus === 'EOM') {
      return '当前设备暂不支持英文语音包。';
    }
    return '暂未检测到英文语音包，可尝试点击下载或稍后重试。';
  }

  private async load(): Promise<void> {
    try {
      const snapshot: PrefsSnapshot = await AppServices.prefs.load();
      this.reminderOn = snapshot.reminderEnabled;
      this.hour = snapshot.reminderHour;
      this.minute = snapshot.reminderMinute;
      this.themePalette = snapshot.themePalette;
      this.themeMode = snapshot.themeMode;
      this.autoPlayAudio = snapshot.autoPlayAudio;
      this.loaded = true;
    } catch (e) {
      this.loaded = true;
    }
    await this.refreshVoiceStatus();
  }

  private onPickMode(mode: string): void {
    if (this.themeMode === mode) {
      return;
    }
    this.themeMode = mode;
    applyThemeMode(mode);
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      syncSystemColorMode(ctx);
    } catch (e) {
      // 系统颜色模式同步失败时仍保持应用内配色
    }
    AppServices.prefs.setThemeMode(mode).catch(() => {
      showToast('外观模式已切换，但保存失败');
    });
  }

  private onPickPalette(id: string): void {
    if (this.themePalette === id) {
      return;
    }
    this.themePalette = id;
    applyThemePalette(id);
    AppServices.prefs.setThemePalette(id).catch(() => {
      showToast('主题已切换，但保存失败');
    });
  }

  private async onToggleAutoPlay(isOn: boolean): Promise<void> {
    if (!this.loaded || isOn === this.autoPlayAudio) {
      return;
    }
    this.autoPlayAudio = isOn;
    try {
      await AppServices.prefs.setAutoPlayAudio(isOn);
    } catch (e) {
      this.autoPlayAudio = !isOn;
      showToast('自动朗读设置保存失败，请重试');
    }
  }

  @Builder
  PaletteTile(item: ThemeOption) {
    Column({ space: 7 }) {
      Stack() {
        Row()
          .width(40)
          .height(40)
          .borderRadius(13)
          .linearGradient({
            angle: 135,
            colors: [[paletteSwatchPrimary(item.id), 0.0], [paletteSwatchSecondary(item.id), 1.0]]
          })
        if (this.themePalette === item.id) {
          Text('✓')
            .fontSize(12)
            .fontWeight(FontWeight.Bold)
            .fontColor(colorsFor(this.themeKey).onPrimary)
            .width(18)
            .height(18)
            .textAlign(TextAlign.Center)
            .backgroundColor(colorsFor(this.themeKey).primaryFill)
            .borderRadius(9)
            .border({ width: 1.5, color: colorsFor(this.themeKey).surface })
        }
      }
      .width(44)
      .height(44)

      Text(item.name)
        .fontSize(12)
        .fontWeight(this.themePalette === item.id ? FontWeight.Bold : FontWeight.Medium)
        .fontColor(this.themePalette === item.id ? colorsFor(this.themeKey).primaryDark : colorsFor(this.themeKey).textSecondary)
    }
    .layoutWeight(1)
    .padding({ top: 10, bottom: 9, left: 6, right: 6 })
    .backgroundColor(this.themePalette === item.id ? colorsFor(this.themeKey).selectedBg : colorsFor(this.themeKey).surface)
    .borderRadius(16)
    .border({
      width: this.themePalette === item.id ? 1.5 : 1,
      color: this.themePalette === item.id ? colorsFor(this.themeKey).primary : colorsFor(this.themeKey).border
    })
    .alignItems(HorizontalAlign.Center)
    .animation(Motion.color())
    .clickEffect(Motion.pressButton())
    .onClick(() => {
      this.onPickPalette(item.id);
    })
  }

  private async onToggleReminder(isOn: boolean): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    if (isOn) {
      try {
        const ctx = getContext(this) as common.UIAbilityContext;
        await ReminderService.enable(ctx, AppServices.prefs, this.hour, this.minute);
        this.reminderOn = true;
        showToast(`已开启每日 ${clockText(this.hour, this.minute)} 学习提醒`);
      } catch (e) {
        this.reminderOn = false;
        const err = e as Error;
        const msg = err.message !== undefined && err.message.length > 0 ? err.message : '开启提醒失败，请检查通知权限';
        showToast(msg);
        try {
          notificationManager.openNotificationSettings(getContext(this) as common.UIAbilityContext);
        } catch (e2) {
          // 打开通知设置失败时仅提示
        }
      }
    } else {
      try {
        await ReminderService.disable(AppServices.prefs);
        this.reminderOn = false;
        showToast('已关闭学习提醒');
      } catch (e) {
        showToast('关闭提醒失败，请重试');
        await this.load();
      }
    }
    this.busy = false;
  }

  private openTimePicker(): void {
    if (this.busy) {
      return;
    }
    const now = new Date();
    const selected = new Date(now.getFullYear(), now.getMonth(), now.getDate(), this.hour, this.minute, 0);
    TimePickerDialog.show({
      selected: selected,
      format: TimePickerFormat.HOUR_MINUTE,
      useMilitaryTime: true,
      onAccept: (value: TimePickerResult) => {
        const h = value.hour;
        const m = value.minute;
        this.applyTime(h, m);
      }
    });
  }

  private async applyTime(hour: number, minute: number): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    try {
      if (this.reminderOn) {
        await ReminderService.schedule(AppServices.prefs, hour, minute);
      } else {
        await AppServices.prefs.setReminderTime(hour, minute);
      }
      this.hour = hour;
      this.minute = minute;
      showToast(this.reminderOn ? '提醒时间已更新' : '提醒时间已保存');
    } catch (e) {
      showToast('保存提醒时间失败，请重试');
      await this.load();
    }
    this.busy = false;
  }

  @Builder
  SectionTitle(title: string, desc: string) {
    Text(title)
      .fontSize(16)
      .fontWeight(FontWeight.Bold)
      .fontColor(colorsFor(this.themeKey).text)
      .width('100%')
    Text(desc)
      .fontSize(11)
      .lineHeight(17)
      .fontColor(colorsFor(this.themeKey).textSecondary)
      .margin({ top: 4 })
      .width('100%')
  }

  build() {
    Column() {
      Column() {
        PageHeader({ title: '设置' })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 18, bottom: 10 })

      Scroll() {
        Column() {
          Column({ space: 14 }) {
            Column() {
              this.SectionTitle('外观',
                '可跟随系统深浅色，也可手动指定；六套色调都能与浅色、深色自由搭配，切换后立即生效并保存在本机。')
              Row({ space: 8 }) {
                ChipButton({
                  label: '跟随系统',
                  selected: this.themeMode === 'system',
                  onTap: () => {
                    this.onPickMode('system');
                  }
                })
                ChipButton({
                  label: '浅色',
                  selected: this.themeMode === 'light',
                  onTap: () => {
                    this.onPickMode('light');
                  }
                })
                ChipButton({
                  label: '深色',
                  selected: this.themeMode === 'dark',
                  onTap: () => {
                    this.onPickMode('dark');
                  }
                })
              }
              .width('100%')
              .margin({ top: 12 })

              Text('主题色调')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(colorsFor(this.themeKey).text)
                .width('100%')
                .margin({ top: 16 })

              Row({ space: 8 }) {
                ForEach(THEME_PALETTES.slice(0, 3), (item: ThemeOption) => {
                  this.PaletteTile(item)
                }, (item: ThemeOption) => item.id)
              }
              .width('100%')
              .margin({ top: 10 })

              Row({ space: 8 }) {
                ForEach(THEME_PALETTES.slice(3, 6), (item: ThemeOption) => {
                  this.PaletteTile(item)
                }, (item: ThemeOption) => item.id)
              }
              .width('100%')
              .margin({ top: 8 })
            }
            .width('100%')
            .padding(18)
            .backgroundColor(colorsFor(this.themeKey).soft)
            .borderRadius(22)
            .alignItems(HorizontalAlign.Start)

            Column() {
              this.SectionTitle('学习',
                '控制进入背单词后的默认行为，设置只保存在本机。')
              Row() {
                Column() {
                  Text('自动朗读单词')
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(colorsFor(this.themeKey).text)
                  Text('每张新词卡出现时自动播放单词发音：翻卡与选择题进入即读，拼写题提交答案后再读，避免提前提示答案。关闭后可随时点单词旁的朗读按钮手动播放。')
                    .fontSize(11)
                    .lineHeight(17)
                    .fontColor(colorsFor(this.themeKey).textSecondary)
                    .margin({ top: 3 })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Toggle({ type: ToggleType.Switch, isOn: this.autoPlayAudio })
                  .selectedColor(colorsFor(this.themeKey).primary)
                  .enabled(this.loaded)
                  .margin({ left: 12 })
                  .onChange((isOn: boolean) => {
                    this.onToggleAutoPlay(isOn);
                  })
              }
              .width('100%')
              .margin({ top: 14 })
              .alignItems(VerticalAlign.Center)
            }
            .width('100%')
            .padding(18)
            .backgroundColor(colorsFor(this.themeKey).soft)
            .borderRadius(22)
            .alignItems(HorizontalAlign.Start)

            Column() {
              this.SectionTitle('学习提醒',
                '每天提醒你完成当天的 List 和到期复习。提醒由系统本地延迟任务触发，不需要联网，但不保证准点：系统空闲时才执行，可能延后较久。')
              Row() {
                Column() {
                  Text('每日提醒')
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(colorsFor(this.themeKey).text)
                  Text('默认 20:00，可自行调整')
                    .fontSize(11)
                    .fontColor(colorsFor(this.themeKey).textSecondary)
                    .margin({ top: 2 })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Toggle({ type: ToggleType.Switch, isOn: this.reminderOn })
                  .selectedColor(colorsFor(this.themeKey).primary)
                  .enabled(!this.busy)
                  .onChange((isOn: boolean) => {
                    this.onToggleReminder(isOn);
                  })
              }
              .width('100%')
              .margin({ top: 14 })
              .alignItems(VerticalAlign.Center)

              Divider()
                .color(colorsFor(this.themeKey).border)
                .margin({ top: 12, bottom: 10 })

              Row() {
                Column() {
                  Text('提醒时间')
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(colorsFor(this.themeKey).text)
                  Text('到点后由系统通知提醒，点击可继续今日学习')
                    .fontSize(11)
                    .fontColor(colorsFor(this.themeKey).textSecondary)
                    .margin({ top: 2 })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                GhostButton({
                  label: clockText(this.hour, this.minute),
                  compact: true,
                  heightVp: 38,
                  onTap: () => {
                    this.openTimePicker();
                  }
                })
                  .margin({ left: 10 })
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)

              Text('首次开启需要允许系统通知权限；系统延迟任务不保证准点，受省电、免打扰或系统调度影响可能延后较久或静默展示。需要准点时建议同时设一个系统闹钟。')
                .fontSize(11)
                .lineHeight(17)
                .fontColor(colorsFor(this.themeKey).textSecondary)
                .margin({ top: 10 })
                .width('100%')
            }
            .width('100%')
            .padding(18)
            .backgroundColor(colorsFor(this.themeKey).soft)
            .borderRadius(22)
            .alignItems(HorizontalAlign.Start)

            Column() {
              this.SectionTitle('数据备份',
                '词芽只在本机保存数据，不联网、不自动同步。换手机或重装前建议先导出备份。备份包含全部词书、学习进度、生词本、计划与统计，可与安卓版词芽互相迁移。')
              Row({ space: 10 }) {
                PrimaryButton({
                  label: '导出备份',
                  heightVp: 44,
                  compact: true,
                  onTap: () => {
                    this.onExport();
                  }
                })
                GhostButton({
                  label: '导入备份',
                  heightVp: 44,
                  compact: true,
                  onTap: () => {
                    this.onImport();
                  }
                })
              }
              .margin({ top: 14 })
              Text('备份文件为 wordsprout-backup JSON（上限 32 MB）。导入前会先展示备份内容，确认后整体覆盖当前数据。')
                .fontSize(11)
                .lineHeight(17)
                .fontColor(colorsFor(this.themeKey).textSecondary)
                .margin({ top: 10 })
                .width('100%')
            }
            .width('100%')
            .padding(18)
            .backgroundColor(colorsFor(this.themeKey).soft)
            .borderRadius(22)
            .alignItems(HorizontalAlign.Start)

            Column() {
              this.SectionTitle('英文朗读',
                '单词朗读使用鸿蒙系统 Core Speech Kit 的英文语音（Laura）。首次使用需要下载一次英文语音包，之后即可离线发音。')
              Row() {
                Column() {
                  Text('英文语音包')
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(colorsFor(this.themeKey).text)
                  Text(this.voiceStatusText())
                    .fontSize(11)
                    .lineHeight(17)
                    .fontColor(colorsFor(this.themeKey).textSecondary)
                    .margin({ top: 3 })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                if (this.voiceStatus !== 'INSTALLED') {
                  GhostButton({
                    label: this.voiceBusy ? '下载中…' : '下载英文语音包',
                    compact: true,
                    heightVp: 38,
                    usable: !this.voiceBusy,
                    onTap: () => {
                      this.onDownloadVoice();
                    }
                  })
                    .margin({ left: 10 })
                } else {
                  Text('已就绪')
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(colorsFor(this.themeKey).primaryDark)
                    .backgroundColor(colorsFor(this.themeKey).badgeBg)
                    .borderRadius(8)
                    .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                    .margin({ left: 10 })
                }
              }
              .width('100%')
              .margin({ top: 14 })
              .alignItems(VerticalAlign.Center)

              if (this.voiceProgress.length > 0) {
                Text(this.voiceProgress)
                  .fontSize(11)
                  .lineHeight(17)
                  .fontColor(colorsFor(this.themeKey).primaryDark)
                  .margin({ top: 8 })
                  .width('100%')
              }
            }
            .width('100%')
            .padding(18)
            .backgroundColor(colorsFor(this.themeKey).soft)
            .borderRadius(22)
            .alignItems(HorizontalAlign.Start)

            Column() {
              Row() {
                Text('芽')
                  .fontSize(22)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(colorsFor(this.themeKey).primaryDark)
                  .width(48)
                  .height(48)
                  .textAlign(TextAlign.Center)
                  .backgroundColor(colorsFor(this.themeKey).primarySoft)
                  .borderRadius(16)
                Column() {
                  Text('词芽')
                    .fontSize(18)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(colorsFor(this.themeKey).text)
                  Text('1.0.0 · 鸿蒙版')
                    .fontSize(12)
                    .fontColor(colorsFor(this.themeKey).textSecondary)
                    .margin({ top: 2 })
                }
                .alignItems(HorizontalAlign.Start)
                .margin({ left: 12 })
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)

              Text('轻量、离线、自用的背单词工具。默认不内置任何词书，只识别《词书导入规范 v1》的 .wsbook.json；学习计划跟随词书里的 List 灵活安排。')
                .fontSize(12)
                .lineHeight(19)
                .fontColor(colorsFor(this.themeKey).textSecondary)
                .margin({ top: 12 })
                .width('100%')
            }
            .width('100%')
            .padding(18)
            .backgroundColor(colorsFor(this.themeKey).soft)
            .borderRadius(22)
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
          .constraintSize({ maxWidth: 760 })
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .padding({ left: 20, right: 20, bottom: 24 + this.bottomInset })
        .alignItems(HorizontalAlign.Center)
      }
      .layoutWeight(1)
      .width('100%')
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
  }
}
