/*
 * SensorGate — the once-per-install "shake for snow" permission prompt.
 *
 * ArkWeb asks the shell through onPermissionRequest every time the Christmas page reads
 * devicemotion. Asking on every request is intrusive, and the answer has to survive a WebView
 * reload. So the choice is kept in the app's own preferences (the official lightweight
 * key-value store), together with an "asked" flag that is independent of the app version:
 *
 *   - first launch after install: show the Chinese dialog once;
 *   - every later request — page reloads, restarts and app updates included: answer silently
 *     with the remembered decision.
 *
 * The flag is never tied to versionCode, so updating the app does not bring the dialog back;
 * only clearing the app's data or reinstalling starts over. A legacy `askedVersion` key written
 * by earlier builds (r3 / r4) counts as answered, so upgrading from them does not ask again.
 * No preference store in this app is encrypted; only a yes/no answer and an asked flag are kept
 * here, never a secret.
 */

import { preferences } from '@kit.ArkData';
import { BusinessError } from '@kit.BasicServicesKit';
import common from '@ohos.app.ability.common';

const STORE: string = 'opengym_sensor';
const KEY_ASKED: string = 'asked';
const KEY_LEGACY_VERSION: string = 'askedVersion';
const KEY_DECISION: string = 'decision';
const GRANTED: string = 'granted';

export class SensorGate {
  // Fallback when the preference store cannot be opened: still answer once per process.
  private static memoryAsked: boolean = false;
  private static memoryDecision: boolean = false;
  private store: preferences.Preferences | null = null;

  constructor(context: common.Context) {
    try {
      this.store = preferences.getPreferencesSync(context, { name: STORE });
    } catch (error) {
      console.error('[SensorGate] open failed:', (error as BusinessError).message);
    }
  }

  /** Whether this install still owes the user the one prompt. */
  shouldAsk(): boolean {
    if (!this.store) {
      return !SensorGate.memoryAsked;
    }
    try {
      const asked: boolean = this.store.getSync(KEY_ASKED, false) as boolean === true;
      // Builds before r5 recorded only the version they asked for; that answer still stands.
      const legacyAsked: number = this.store.getSync(KEY_LEGACY_VERSION, -1) as number;
      return !asked && legacyAsked < 0;
    } catch (error) {
      console.error('[SensorGate] read failed:', (error as BusinessError).message);
      return true;
    }
  }

  /** The remembered answer. A store that cannot be read means deny. */
  granted(): boolean {
    if (!this.store) {
      return SensorGate.memoryDecision;
    }
    try {
      return this.store.getSync(KEY_DECISION, '') as string === GRANTED;
    } catch (error) {
      console.error('[SensorGate] read decision failed:', (error as BusinessError).message);
      return false;
    }
  }

  /** Remember the answer for this install, so later requests never show the dialog again. */
  remember(granted: boolean): void {
    SensorGate.memoryAsked = true;
    SensorGate.memoryDecision = granted;
    if (!this.store) {
      return;
    }
    try {
      this.store.putSync(KEY_ASKED, true);
      this.store.putSync(KEY_DECISION, granted ? GRANTED : 'denied');
      // putSync only changes memory; flush is what survives a WebView eviction or a restart.
      this.store.flush().catch((error: BusinessError) => {
        console.error('[SensorGate] flush failed:', error.message);
      });
    } catch (error) {
      console.error('[SensorGate] remember failed:', (error as BusinessError).message);
    }
  }
}
