import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import {
  DEFAULT_THEME_MODE,
  DEFAULT_THEME_PALETTE,
  isValidThemeMode,
  isValidThemePalette,
} from '../theme/Theme';

export interface PrefsSnapshot {
  activeBookId: number;
  reviewMode: string;
  reminderEnabled: boolean;
  reminderHour: number;
  reminderMinute: number;
  reminderId: number;
  themePalette: string;
  themeMode: string;
  autoPlayAudio: boolean;
}

const STORE_NAME: string = 'wordsprout_prefs';
const KEY_ACTIVE_BOOK: string = 'active_book_id';
const KEY_REVIEW_MODE: string = 'review_mode';
const KEY_REMINDER_ENABLED: string = 'reminder_enabled';
const KEY_REMINDER_HOUR: string = 'reminder_hour';
const KEY_REMINDER_MINUTE: string = 'reminder_minute';
const KEY_REMINDER_ID: string = 'reminder_id';
const KEY_THEME_PALETTE: string = 'theme_palette';
const KEY_THEME_MODE: string = 'theme_mode';
const KEY_AUTO_PLAY_AUDIO: string = 'auto_play_audio';

export class AppPrefs {
  private prefs: preferences.Preferences | null = null;

  async init(context: common.UIAbilityContext): Promise<void> {
    if (this.prefs !== null) {
      return;
    }
    this.prefs = await preferences.getPreferences(context, STORE_NAME);
  }

  private requirePrefs(): preferences.Preferences {
    if (this.prefs === null) {
      throw new Error('偏好设置尚未初始化');
    }
    return this.prefs;
  }

  async load(): Promise<PrefsSnapshot> {
    const p = this.requirePrefs();
    const activeRaw = await p.get(KEY_ACTIVE_BOOK, -1);
    const modeRaw = await p.get(KEY_REVIEW_MODE, 'FLIP');
    const enabledRaw = await p.get(KEY_REMINDER_ENABLED, false);
    const hourRaw = await p.get(KEY_REMINDER_HOUR, 20);
    const minuteRaw = await p.get(KEY_REMINDER_MINUTE, 0);
    const reminderIdRaw = await p.get(KEY_REMINDER_ID, 0);
    const paletteRaw = await p.get(KEY_THEME_PALETTE, DEFAULT_THEME_PALETTE);
    const themeModeRaw = await p.get(KEY_THEME_MODE, DEFAULT_THEME_MODE);
    const autoPlayRaw = await p.get(KEY_AUTO_PLAY_AUDIO, true);
    const mode = typeof modeRaw === 'string' && (modeRaw === 'FLIP' || modeRaw === 'CHOICE' || modeRaw === 'SPELL')
      ? modeRaw : 'FLIP';
    const hour = typeof hourRaw === 'number' ? Math.min(23, Math.max(0, Math.round(hourRaw))) : 20;
    const minute = typeof minuteRaw === 'number' ? Math.min(59, Math.max(0, Math.round(minuteRaw))) : 0;
    const themePalette = typeof paletteRaw === 'string' && isValidThemePalette(paletteRaw)
      ? paletteRaw : DEFAULT_THEME_PALETTE;
    const themeMode = typeof themeModeRaw === 'string' && isValidThemeMode(themeModeRaw)
      ? themeModeRaw : DEFAULT_THEME_MODE;
    return {
      activeBookId: typeof activeRaw === 'number' ? activeRaw : -1,
      reviewMode: mode,
      reminderEnabled: enabledRaw === true,
      reminderHour: hour,
      reminderMinute: minute,
      reminderId: typeof reminderIdRaw === 'number' ? reminderIdRaw : 0,
      themePalette: themePalette,
      themeMode: themeMode,
      autoPlayAudio: autoPlayRaw === false ? false : true,
    };
  }

  async setActiveBook(bookId: number): Promise<void> {
    const p = this.requirePrefs();
    await p.put(KEY_ACTIVE_BOOK, bookId);
    await p.flush();
  }

  async setReviewMode(mode: string): Promise<void> {
    const p = this.requirePrefs();
    await p.put(KEY_REVIEW_MODE, mode);
    await p.flush();
  }

  async setReminderEnabled(enabled: boolean): Promise<void> {
    const p = this.requirePrefs();
    await p.put(KEY_REMINDER_ENABLED, enabled);
    await p.flush();
  }

  async setReminderTime(hour: number, minute: number): Promise<void> {
    const p = this.requirePrefs();
    await p.put(KEY_REMINDER_HOUR, hour);
    await p.put(KEY_REMINDER_MINUTE, minute);
    await p.flush();
  }

  async setReminderId(reminderId: number): Promise<void> {
    const p = this.requirePrefs();
    await p.put(KEY_REMINDER_ID, reminderId);
    await p.flush();
  }

  async setThemePalette(palette: string): Promise<void> {
    const p = this.requirePrefs();
    await p.put(KEY_THEME_PALETTE, isValidThemePalette(palette) ? palette : DEFAULT_THEME_PALETTE);
    await p.flush();
  }

  async setThemeMode(mode: string): Promise<void> {
    const p = this.requirePrefs();
    await p.put(KEY_THEME_MODE, isValidThemeMode(mode) ? mode : DEFAULT_THEME_MODE);
    await p.flush();
  }

  async setAutoPlayAudio(enabled: boolean): Promise<void> {
    const p = this.requirePrefs();
    await p.put(KEY_AUTO_PLAY_AUDIO, enabled === true);
    await p.flush();
  }
}
