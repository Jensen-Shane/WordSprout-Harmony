import { textToSpeech } from '@kit.CoreSpeechKit';
import { BusinessError } from '@kit.BasicServicesKit';

class TtsListener implements textToSpeech.SpeakListener {
  private onErrorCallback: (code: number, message: string) => void;

  constructor(onErrorCallback: (code: number, message: string) => void) {
    this.onErrorCallback = onErrorCallback;
  }

  onStart(requestId: string, response: textToSpeech.StartResponse): void {
  }

  onComplete(requestId: string, response: textToSpeech.CompleteResponse): void {
  }

  onStop(requestId: string, response: textToSpeech.StopResponse): void {
  }

  onError(requestId: string, errorCode: number, errorMessage: string): void {
    this.onErrorCallback(errorCode, errorMessage);
  }
}

export class TtsManager {
  private engine: textToSpeech.TextToSpeechEngine | null = null;
  private initializing: Promise<textToSpeech.TextToSpeechEngine | null> | null = null;
  private seq: number = 0;

  private async ensureEngine(onError: (message: string) => void): Promise<textToSpeech.TextToSpeechEngine | null> {
    if (this.engine !== null) {
      return this.engine;
    }
    if (this.initializing !== null) {
      return this.initializing;
    }
    this.initializing = this.createEngine(onError);
    try {
      return await this.initializing;
    } finally {
      this.initializing = null;
    }
  }

  private async createEngine(onError: (message: string) => void): Promise<textToSpeech.TextToSpeechEngine | null> {
    try {
      const params: textToSpeech.CreateEngineParams = {
        language: 'en-US',
        person: 8,
        online: 1,
        extraParams: {
          'style': 'interaction-broadcast',
          'locate': 'CN',
          'name': 'wordsproutTts',
        },
      };
      const engine = await textToSpeech.createEngine(params);
      engine.setListener(new TtsListener((code: number, message: string) => {
        onError(`朗读失败（${code}）：${message}`);
      }));
      this.engine = engine;
      return engine;
    } catch (e) {
      this.engine = null;
      onError('英文语音尚未就绪，请到「设置 → 英文朗读」下载英文语音包后重试');
      return null;
    }
  }

  async getEnglishVoiceStatus(): Promise<string> {
    try {
      const query: textToSpeech.VoiceQuery = {
        requestId: `wsq${Date.now()}${this.seq++}`,
        online: 1,
      };
      const voices = await textToSpeech.listVoices(query);
      for (let i = 0; i < voices.length; i++) {
        const v = voices[i];
        if (v.language.toLowerCase().indexOf('en') >= 0 && v.person === 8) {
          return v.status === undefined ? 'UNKNOWN' : v.status;
        }
      }
      return 'NONE';
    } catch (e) {
      return 'UNKNOWN';
    }
  }

  downloadEnglishVoice(onProgress: (text: string) => void): Promise<boolean> {
    return new Promise<boolean>((resolve: (ok: boolean) => void) => {
      let settled = false;
      const finish = (ok: boolean): void => {
        if (!settled) {
          settled = true;
          resolve(ok);
        }
      };
      const params: textToSpeech.VoiceDownload = {
        requestId: `wsd${Date.now()}${this.seq++}`,
        language: 'en-US',
        person: 8,
        style: 'interaction-broadcast',
      };
      try {
        textToSpeech.downloadVoice(params, (error: BusinessError, response: textToSpeech.DownloadResponse) => {
          if (error) {
            const code = error.code === undefined ? 0 : error.code;
            if (code === 1002300010) {
              finish(true);
              return;
            }
            onProgress(code === 1002300008 ? '下载失败，请检查网络后重试' : `下载失败（${code}）`);
            finish(false);
            return;
          }
          if (!response) {
            finish(false);
            return;
          }
          response.on('progress', (schedule: string) => {
            onProgress(`正在下载英文语音包… ${schedule}`);
          });
          response.on('complete', (info: textToSpeech.VoiceInfo) => {
            finish(true);
          });
          response.on('cancel', (info: string) => {
            onProgress('已取消下载');
            finish(false);
          });
          response.on('error', (err: BusinessError) => {
            onProgress('下载出错，请检查网络后重试');
            finish(false);
          });
        });
      } catch (e) {
        finish(false);
      }
    });
  }

  async speak(text: string, onError: (message: string) => void): Promise<void> {
    const clean = text.trim();
    if (clean.length === 0) {
      return;
    }
    const engine = await this.ensureEngine(onError);
    if (engine === null) {
      return;
    }
    try {
      if (engine.isBusy()) {
        engine.stop();
      }
      this.seq++;
      const params: textToSpeech.SpeakParams = {
        requestId: `wordsprout${Date.now()}${this.seq}`,
        extraParams: {
          'queueMode': 0,
          'speed': 0.95,
          'volume': 1.0,
          'pitch': 1.0,
        },
      };
      engine.speak(clean, params);
    } catch (e) {
      onError('朗读失败，请稍后重试');
    }
  }

  shutdown(): void {
    if (this.engine !== null) {
      try {
        this.engine.stop();
        this.engine.shutdown();
      } catch (e) {
        // ignore
      }
      this.engine = null;
    }
  }
}
