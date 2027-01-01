import { WordBookDb } from './data/WordBookDb';
import { AppPrefs } from './data/AppPrefs';
import { TtsManager } from './tts/TtsManager';

/** 全局共享的单例服务：数据库、偏好设置与系统语音。 */
export class AppServices {
  static readonly db: WordBookDb = new WordBookDb();
  static readonly prefs: AppPrefs = new AppPrefs();
  static readonly tts: TtsManager = new TtsManager();
}
