import { common } from '@kit.AbilityKit';
import { notificationManager } from '@kit.NotificationKit';
import { AppServices } from '../AppServices';
import { PrefsSnapshot } from '../data/AppPrefs';
import { ReminderService } from '../reminder/ReminderService';
import {
  COLOR_BORDER,
  COLOR_PRIMARY,
  COLOR_PRIMARY_DARK,
  COLOR_PRIMARY_SOFT,
  COLOR_SOFT,
  COLOR_TEXT,
  COLOR_TEXT_SECONDARY,
  GhostButton,
  PageHeader,
  PrimaryButton,
  showToast,
} from './Common';

function pad2(value: number): string {
  return value < 10 ? `0${value}` : `${value}`;
}

function clockText(hour: number, minute: number): string {
  return `${pad2(hour)}:${pad2(minute)}`;
}

@Component
export struct SettingsView {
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
      this.loaded = true;
    } catch (e) {
      this.loaded = true;
    }
    await this.refreshVoiceStatus();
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
      .fontColor(COLOR_TEXT)
      .width('100%')
    Text(desc)
      .fontSize(11)
      .lineHeight(17)
      .fontColor(COLOR_TEXT_SECONDARY)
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
              this.SectionTitle('学习提醒',
                '每天提醒你完成当天的 List 和到期复习。提醒由系统本地延迟任务触发，不需要联网，但不保证准点：系统空闲时才执行，可能延后较久。')
              Row() {
                Column() {
                  Text('每日提醒')
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(COLOR_TEXT)
                  Text('默认 20:00，可自行调整')
                    .fontSize(11)
                    .fontColor(COLOR_TEXT_SECONDARY)
                    .margin({ top: 2 })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Toggle({ type: ToggleType.Switch, isOn: this.reminderOn })
                  .selectedColor(COLOR_PRIMARY)
                  .enabled(!this.busy)
                  .onChange((isOn: boolean) => {
                    this.onToggleReminder(isOn);
                  })
              }
              .width('100%')
              .margin({ top: 14 })
              .alignItems(VerticalAlign.Center)

              Divider()
                .color(COLOR_BORDER)
                .margin({ top: 12, bottom: 10 })

              Row() {
                Column() {
                  Text('提醒时间')
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(COLOR_TEXT)
                  Text('到点后由系统通知提醒，点击可继续今日学习')
                    .fontSize(11)
                    .fontColor(COLOR_TEXT_SECONDARY)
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
                .fontColor(COLOR_TEXT_SECONDARY)
                .margin({ top: 10 })
                .width('100%')
            }
            .width('100%')
            .padding(18)
            .backgroundColor(COLOR_SOFT)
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
                .fontColor(COLOR_TEXT_SECONDARY)
                .margin({ top: 10 })
                .width('100%')
            }
            .width('100%')
            .padding(18)
            .backgroundColor(COLOR_SOFT)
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
                    .fontColor(COLOR_TEXT)
                  Text(this.voiceStatusText())
                    .fontSize(11)
                    .lineHeight(17)
                    .fontColor(COLOR_TEXT_SECONDARY)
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
                    .fontColor(COLOR_PRIMARY_DARK)
                    .backgroundColor('#D5E8DC')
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
                  .fontColor(COLOR_PRIMARY_DARK)
                  .margin({ top: 8 })
                  .width('100%')
              }
            }
            .width('100%')
            .padding(18)
            .backgroundColor(COLOR_SOFT)
            .borderRadius(22)
            .alignItems(HorizontalAlign.Start)

            Column() {
              Row() {
                Text('芽')
                  .fontSize(22)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(COLOR_PRIMARY_DARK)
                  .width(48)
                  .height(48)
                  .textAlign(TextAlign.Center)
                  .backgroundColor(COLOR_PRIMARY_SOFT)
                  .borderRadius(16)
                Column() {
                  Text('词芽')
                    .fontSize(18)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(COLOR_TEXT)
                  Text('1.0.0 · 鸿蒙版')
                    .fontSize(12)
                    .fontColor(COLOR_TEXT_SECONDARY)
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
                .fontColor(COLOR_TEXT_SECONDARY)
                .margin({ top: 12 })
                .width('100%')
            }
            .width('100%')
            .padding(18)
            .backgroundColor(COLOR_SOFT)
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
