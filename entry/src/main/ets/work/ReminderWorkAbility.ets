import { WorkSchedulerExtensionAbility, workScheduler } from '@kit.BackgroundTasksKit';
import { notificationManager } from '@kit.NotificationKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { wantAgent, WantAgent } from '@kit.AbilityKit';

const TAG: string = 'WordSproutReminder';
const DOMAIN: number = 0x0000;

/**
 * 每日学习提醒的延迟任务入口。
 * 因 HarmonyOS 7 的代理提醒（reminderAgentManager）需要云端 reminder_capability 白名单，
 * 自用签名应用无法使用，这里改用系统 WorkScheduler 触发后发布一条本地通知。
 */
export default class ReminderWorkAbility extends WorkSchedulerExtensionAbility {
  onWorkStart(work: workScheduler.WorkInfo): void {
    hilog.info(DOMAIN, TAG, 'onWorkStart %{public}s', 'workId=' + work.workId);
    this.postReminder();
  }

  onWorkStop(work: workScheduler.WorkInfo): void {
    hilog.info(DOMAIN, TAG, 'onWorkStop %{public}s', 'workId=' + work.workId);
  }

  private async postReminder(): Promise<void> {
    try {
      await notificationManager.addSlot(notificationManager.SlotType.SERVICE_INFORMATION);
    } catch (e) {
      hilog.warn(DOMAIN, TAG, 'addSlot failed: %{public}s', JSON.stringify(e));
    }
    let agent: WantAgent | undefined = undefined;
    try {
      const info: wantAgent.WantAgentInfo = {
        wants: [
          {
            bundleName: 'com.example.wordsprout',
            abilityName: 'EntryAbility',
          },
        ],
        operationType: wantAgent.OperationType.START_ABILITY,
        requestCode: 0,
        wantAgentFlags: [wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG],
      };
      agent = await wantAgent.getWantAgent(info);
    } catch (e) {
      hilog.warn(DOMAIN, TAG, 'getWantAgent failed: %{public}s', JSON.stringify(e));
    }
    const request: notificationManager.NotificationRequest = {
      id: 4102,
      notificationSlotType: notificationManager.SlotType.SERVICE_INFORMATION,
      content: {
        notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
        normal: {
          title: '词芽 · 该背单词啦',
          text: '今天的 List 和到期复习在等你，点开继续。',
          additionalText: '词芽',
        },
      },
      wantAgent: agent,
    };
    try {
      await notificationManager.publish(request);
      hilog.info(DOMAIN, TAG, 'notification published');
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'publish failed: %{public}s', JSON.stringify(e));
    }
  }
}
