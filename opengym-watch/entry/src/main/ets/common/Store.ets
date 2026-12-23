/*
 * Watch-local persistence. The official lightweight key-value store (preferences) keeps the
 * settings, the running session and the saved history as JSON strings. putSync changes memory
 * only; flush is what survives a restart, so every write flushes.
 */

import { preferences } from '@kit.ArkData';
import { BusinessError } from '@kit.BasicServicesKit';
import common from '@ohos.app.ability.common';

const STORE_NAME: string = 'opengym_watch';

export class WatchStore {
  private prefs: preferences.Preferences | null = null;

  constructor(context: common.Context) {
    try {
      this.prefs = preferences.getPreferencesSync(context, { name: STORE_NAME });
    } catch (error) {
      console.error('[WatchStore] open failed: ' + (error as BusinessError).message);
    }
  }

  getString(key: string, fallback: string): string {
    if (!this.prefs) {
      return fallback;
    }
    try {
      return this.prefs.getSync(key, fallback) as string;
    } catch (error) {
      console.error('[WatchStore] read failed: ' + (error as BusinessError).message);
      return fallback;
    }
  }

  setString(key: string, value: string): void {
    if (!this.prefs) {
      return;
    }
    try {
      this.prefs.putSync(key, value);
      this.prefs.flush().catch((error: BusinessError) => {
        console.error('[WatchStore] flush failed: ' + error.message);
      });
    } catch (error) {
      console.error('[WatchStore] write failed: ' + (error as BusinessError).message);
    }
  }

  remove(key: string): void {
    if (!this.prefs) {
      return;
    }
    try {
      this.prefs.deleteSync(key);
      this.prefs.flush().catch((error: BusinessError) => {
        console.error('[WatchStore] flush failed: ' + error.message);
      });
    } catch (error) {
      console.error('[WatchStore] delete failed: ' + (error as BusinessError).message);
    }
  }
}
