import { workScheduler } from '@kit.BackgroundTasksKit';
import { notificationManager } from '@kit.NotificationKit';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppPrefs, PrefsSnapshot } from '../data/AppPrefs';

const TAG: string = 'WordSproutReminder';
const DOMAIN: number = 0x0000;

const WORK_ID: number = 4102;
const DAY_MS: number = 24 * 60 * 60 * 1000;

/**
 * 学习提醒调度。
 * HarmonyOS 7 上代理提醒（publishReminder）需要云端 reminder_capability 白名单，
 * 自用应用拿不到该能力，因此改用无需白名单的系统延迟任务 WorkScheduler：
 * 到点拉起 ReminderWorkAbility 发布一条本地通知，并每 24 小时重复。
 * 延迟任务由系统调度，实际提醒时间可能比设定时间略有延后。
 */
export class ReminderService {
  static async enable(context: common.UIAbilityContext, prefs: AppPrefs, hour: number, minute: number): Promise<void> {
    try {
      await notificationManager.addSlot(notificationManager.SlotType.SERVICE_INFORMATION);
    } catch (e) {
      // 通知槽位可能已存在
    }
    try {
      let enabled = await notificationManager.isNotificationEnabled();
      if (!enabled) {
        await notificationManager.requestEnableNotification(context);
        enabled = await notificationManager.isNotificationEnabled();
      }
      if (!enabled) {
        throw new Error('denied');
      }
    } catch (e) {
      throw new Error('需要允许通知权限才能开启学习提醒');
    }
    await ReminderService.schedule(prefs, hour, minute);
  }

  static async rescheduleIfEnabled(prefs: AppPrefs): Promise<void> {
    const snapshot = await prefs.load();
    if (snapshot.reminderEnabled) {
      await ReminderService.schedule(prefs, snapshot.reminderHour, snapshot.reminderMinute);
    }
  }

  private static delayToNext(hour: number, minute: number): number {
    const now = new Date();
    const target = new Date(now.getFullYear(), now.getMonth(), now.getDate(), hour, minute, 0, 0);
    if (target.getTime() <= now.getTime()) {
      return target.getTime() + DAY_MS - now.getTime();
    }
    return target.getTime() - now.getTime();
  }

  private static workInfo(delayMs: number): workScheduler.WorkInfo {
    return {
      workId: WORK_ID,
      bundleName: 'com.example.wordsprout',
      abilityName: 'ReminderWorkAbility',
      isPersisted: true,
      isRepeat: true,
      repeatCycleTime: DAY_MS,
      earliestStartTime: delayMs,
    };
  }

  static async schedule(prefs: AppPrefs, hour: number, minute: number): Promise<void> {
    const delay = ReminderService.delayToNext(hour, minute);
    hilog.info(DOMAIN, TAG, 'schedule %{public}s', 'time=' + hour + ':' + minute + ' delayMs=' + delay);
    const info = ReminderService.workInfo(delay);
    try {
      workScheduler.stopWork(info, true);
    } catch (e) {
      // 旧任务可能不存在
    }
    try {
      workScheduler.startWork(info);
      hilog.info(DOMAIN, TAG, 'startWork ok %{public}s', 'workId=' + WORK_ID);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'startWork failed: %{public}s', JSON.stringify(e));
      throw new Error('系统暂未允许后台提醒，请稍后重试');
    }
    await prefs.setReminderEnabled(true);
    await prefs.setReminderTime(hour, minute);
    await prefs.setReminderId(WORK_ID);
  }

  static async disable(prefs: AppPrefs): Promise<void> {
    try {
      workScheduler.stopWork(ReminderService.workInfo(0), true);
    } catch (e) {
      // 任务可能已失效
    }
    await prefs.setReminderId(0);
    await prefs.setReminderEnabled(false);
  }

  static async loadConfig(prefs: AppPrefs): Promise<PrefsSnapshot> {
    return prefs.load();
  }
}
