/*
 * App — the app itself: its state, the back gesture and leaving.
 *
 * The contract on the page side:
 *   getState()  -> { isActive: boolean }
 *   exitApp()   -> void
 *   addListener('backButton', cb)      the hardware back
 *   addListener('appStateChange', cb)  foreground / background
 *
 * The back gesture is the interesting one. On Harmony the page runs inside the Web component,
 * so the system back gesture arrives here first: the page is asked whether it can handle it
 * (it can, when its own router has somewhere to go), and only then does the app step back
 * through the WebView's own history. Index.ets does that part.
 */

import common from '@ohos.app.ability.common';
import { window, ColorMetrics } from '@kit.ArkUI';
import { PluginHandler } from '../common/PluginHandler';
import { EventHolder } from '../common/EventHolder';
import { Json } from '../common/Json';

export class AppPlugin extends PluginHandler {
  /** The bridge back to the page, for the events the page subscribed to. */
  private emitter: EventHolder | null = null;
  private active: boolean = true;

  setEmitter(emitter: EventHolder): void {
    this.emitter = emitter;
  }

  async invoke(method: string, _payload: string): Promise<string> {
    switch (method) {
      case 'getState':
        return Json.build(['"isActive":' + String(this.active)]);
      case 'exitApp':
        this.exit();
        return '{}';
      case 'setTheme': {
        // The page is the single source of truth for its own theme (it may be fixed even when
        // the OS flips). Paint the native window — the part behind the status bar and the
        // first frame — to match, instead of leaving it on the dark launch colour. Resource
        // colours through ColorMetrics.resourceColor: no hex is hardcoded here.
        const p: Json = new Json(_payload);
        const light: boolean = p.bool('light', false);
        this.applyWindowTheme(light);
        return '{}';
      }
      default:
        return Json.build(['"__error":' + Json.str(String(`App: unknown method ${method}`))]);
    }
  }

  /** The app went to the background or came back to the front. */
  setActive(active: boolean): void {
    this.active = active;
    if (this.emitter) {
      this.emitter.emit('App.appStateChange', Json.build(['"isActive":' + String(active)]));
    }
  }

  /** The back gesture arrived; the page decides whether it handles it. */
  fireBackButton(): void {
    if (this.emitter) {
      this.emitter.emit('App.backButton', '{}');
    }
  }

  /**
   * The OS switched between light and dark. The page decides what that means for its own
   * theme: only a profile set to 'system' follows this, a fixed dark/light choice keeps its
   * own look. The emitter is the bridge, so the event reaches App.addListener on the page.
   */
  fireSystemThemeChange(dark: boolean): void {
    if (this.emitter) {
      this.emitter.emit('App.systemThemeChange', Json.build(['"dark":' + String(dark)]));
    }
  }

  /**
   * Match the native window to the page's resolved theme. The window colour is what shows in the
   * status bar area and on the first frame before Web has painted; a stale dark window under a
   * light page is exactly the "unsmooth" flash seen when the two disagree. Both colours are app
   * resources — page_background has a base (light) and a dark qualifier — so no literal colour
   * is written in code, and the status-bar icons flip with the page.
   */
  private applyWindowTheme(light: boolean): void {
    window.getLastWindow(getContext()).then((mainWindow: window.Window) => {
      // The page owns the theme, so pick the resource explicitly rather than relying on the
      // system qualifier (a fixed dark profile can run on a light system, and vice versa).
      mainWindow.setWindowBackgroundColor(ColorMetrics.resourceColor(
        light ? $r('app.color.page_background_light') : $r('app.color.page_background')));
      // A light icon on a dark page, a dark icon on a light page. A boolean, not a literal
      // colour: the system supplies the actual icon colours for each mode.
      mainWindow.setWindowSystemBarProperties({
        isStatusBarLightIcon: !light
      }).catch((e: BusinessError) => {
        console.error('[App] setWindowSystemBarProperties failed:', e.message);
      });
    }).catch((e: BusinessError) => {
      console.error('[App] getLastWindow failed:', e.message);
    });
  }

  /** Leave the app. */
  private exit(): void {
    try {
      const context = getContext() as common.UIAbilityContext;
      context.terminateSelf();
    } catch (e) {
      console.error('[App] exit failed');
    }
  }
}
