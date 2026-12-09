/*
 * SensorGate — the one-time "shake for snow" permission prompt.
 *
 * ArkWeb asks the shell through onPermissionRequest every time the Christmas page reads
 * devicemotion. Asking on every request is intrusive, and the answer has to survive a WebView
 * reload. So the choice is kept in the app's own preferences (the official lightweight
 * key-value store), together with the version it was given for:
 *
 *   - install / first use of a version: show the Chinese dialog once;
 *   - every later request in that version: answer silently with the remembered decision;
 *   - after an update (versionCode changed): show it once again.
 *
 * The version comes from bundleManager.getBundleInfoForSelfSync, never from a hardcoded number,
 * so the gate follows the build declared in app.json5 automatically. No preference store in this
 * app is encrypted; only a yes/no answer and a version number are kept here, never a secret.
 */

import { preferences } from '@kit.ArkData';
import { bundleManager } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import common from '@ohos.app.ability.common';

const STORE: string = 'opengym_sensor';
const KEY_VERSION: string = 'askedVersion';
const KEY_DECISION: string = 'decision';
const GRANTED: string = 'granted';

export class SensorGate {
  private store: preferences.Preferences | null = null;
  private version: number = -1;

  constructor(context: common.Context) {
    try {
      this.store = preferences.getPreferencesSync(context, { name: STORE });
    } catch (error) {
      console.error('[SensorGate] open failed:', (error as BusinessError).message);
    }
    try {
      this.version = bundleManager.getBundleInfoForSelfSync(
        bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT).versionCode;
    } catch (error) {
      console.error('[SensorGate] version failed:', (error as BusinessError).message);
    }
  }

  /** Whether this installed version still owes the user one prompt. */
  shouldAsk(): boolean {
    if (!this.store) {
      return true;
    }
    try {
      const asked = this.store.getSync(KEY_VERSION, -1) as number;
      return asked !== this.version;
    } catch (error) {
      console.error('[SensorGate] read failed:', (error as BusinessError).message);
      return true;
    }
  }

  /** The answer remembered for this version. A store that cannot be read means deny. */
  granted(): boolean {
    if (!this.store) {
      return false;
    }
    try {
      return this.store.getSync(KEY_DECISION, '') as string === GRANTED;
    } catch (error) {
      console.error('[SensorGate] read decision failed:', (error as BusinessError).message);
      return false;
    }
  }

  /** Remember the answer for this version, so later requests never show the dialog again. */
  remember(granted: boolean): void {
    if (!this.store) {
      return;
    }
    try {
      this.store.putSync(KEY_VERSION, this.version);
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
