/*
 * Index — the page the app lives on.
 *
 * HarmonyOS NEXT has no Capacitor runtime, so the phone shell is an ArkUI Web component with
 * the openGym React app inside it and a native bridge beside it. This file is where that
 * shell is set up.
 *
 * Three things here are not optional, and each of them was a white screen before it was
 * right:
 *
 *  1. The app is an ES-module bundle (Vite output, <script type="module">), and ArkWeb will
 *     not load a module from a file:// or resource:// URL — the kernel treats every module
 *     import on those schemes as a cross-origin request and blocks it. So the page is served
 *     from https://localhost, and every request for it is answered from the package by
 *     onInterceptRequest. The domain never resolves: the requests never leave the phone.
 *     See common/LocalAssets.ets for why the domain is exactly this one.
 *
 *  2. The bridge is registered through the javaScriptProxy property. registerJavaScriptProxy
 *     called too early does not reach the page, and the page would then wait for a bridge
 *     that is not there — every native call would time out instead of failing fast.
 *
 *  3. The back gesture belongs to the page first. The page's own router may have somewhere
 *     to go, and only when it says no does the app step back through the WebView's history,
 *     and only when that is exhausted does the app leave.
 */

import { webview } from '@kit.ArkWeb';
import { UIContext } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { Configuration, ConfigurationConstant } from '@kit.AbilityKit';
import common from '@ohos.app.ability.common';
import { HarmonyBridge } from '../common/HarmonyBridge';
import { SensorGate } from '../common/SensorGate';
import { PluginHandler } from '../common/PluginHandler';
import { Json } from '../common/Json';
import { APP_ORIGIN, localPathOf, readAsset, mimeOf, notFoundBody } from '../common/LocalAssets';
import { SecureStoragePlugin } from '../plugins/SecureStoragePlugin';
import { FilesystemPlugin } from '../plugins/FilesystemPlugin';
import { LocalNotificationsPlugin } from '../plugins/LocalNotificationsPlugin';
import { BarcodeScannerPlugin } from '../plugins/BarcodeScannerPlugin';
import { SharePlugin } from '../plugins/SharePlugin';
import { AppPlugin } from '../plugins/AppPlugin';
import { SplashScreenPlugin } from '../plugins/SplashScreenPlugin';
import { HttpPlugin } from '../plugins/HttpPlugin';
import { GymReminderPlugin } from '../plugins/GymReminderPlugin';
import { HealthConnectPlugin } from '../plugins/HealthConnectPlugin';
import { BleScalePlugin } from '../plugins/scale/BleScalePlugin';

@Entry
@Component
struct Index {
  private controller: webview.WebviewController = new webview.WebviewController();
  private uiContext: UIContext = this.getUIContext();
  private bridge: HarmonyBridge = new HarmonyBridge();
  private appPlugin: AppPlugin = new AppPlugin();
  private sensorGate: SensorGate | null = null;
  // First-launch sensor prompt: one dialog at a time; requests that arrive while it is open
  // wait and get the same answer, instead of stacking dialogs on top of each other.
  private sensorAsking: boolean = false;
  private sensorPending: OnPermissionRequestEvent[] = [];
  // The system's light/dark mode, mirrored from AppStorage. Watching it lets the page follow the
  // OS live instead of reading the scheme once on mount (Configuration / AppStorage: official
  // dark-light adaptation pattern).
  @StorageProp('colorMode') @Watch('onColorModeChange')
  colorMode: ConfigurationConstant.ColorMode = ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
  private gymReminder: GymReminderPlugin = new GymReminderPlugin();
  private bleScale: BleScalePlugin = new BleScalePlugin();

  aboutToAppear(): void {
    this.setup();
  }

  /**
   * The OS switched between light and dark. The page owns its own theme (dark / light / system),
   * so push only the system's new colour mode to it: a page set to 'system' re-resolves, a page
   * with a fixed choice ignores the event. Nothing is restyled here in ArkUI — the Web component
   * paints the whole UI and its own CSS does the rest.
   */
  onColorModeChange(): void {
    const dark: boolean = this.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    this.appPlugin.fireSystemThemeChange(dark);
  }

  /** Wire the bridge and the plugins. */
  private setup(): void {
    this.bridge.setController(this.controller);
    this.sensorGate = new SensorGate(getContext(this) as common.Context);

    // The plugins the page may call. The names match the Capacitor plugin names the app
    // imports (frontend/src/lib/harmony/plugins.js).
    this.bridge.register('SecureStorage', new SecureStoragePlugin());
    this.bridge.register('Filesystem', new FilesystemPlugin());
    this.bridge.register('LocalNotifications', new LocalNotificationsPlugin());
    this.bridge.register('BarcodeScanner', new BarcodeScannerPlugin());
    this.bridge.register('Share', new SharePlugin());
    this.bridge.register('App', this.appPlugin);
    this.bridge.register('SplashScreen', new SplashScreenPlugin());
    this.bridge.register('CapacitorHttp', new HttpPlugin());
    this.bridge.register('GymReminder', this.gymReminder);
    // The HarmonyOS edition's own health store: local read/write to 华为运动健康 via the system
    // Health Service Kit. The page calls it through the same HealthConnect name Android uses, so
    // lib/health-sync.js needs no platform branch.
    this.bridge.register('HealthConnect', new HealthConnectPlugin());
    // Bluetooth weight scale: scan / connect / read to a real 体重秤, plus manual entry on the page.
    this.bridge.register('Scale', this.bleScale);
    this.bridge.register('Channel', new ChannelPlugin());
    this.bridge.register('Capacitor', new CapacitorPlugin());

    // The events the page waits for.
    this.appPlugin.setEmitter(this.bridge);
    this.gymReminder.setEmitter(this.bridge);
    this.bleScale.setEmitter(this.bridge);
  }

  /**
   * Answer a request for one of the app's own files.
   *
   * The page runs on https://localhost, so every asset it asks for comes through here and is
   * answered from the package. A request for anything else — the paired server, the AI
   * provider — is passed on to the network untouched.
   */
  private intercept(event: OnInterceptRequestEvent): WebResourceResponse | null {
    try {
      if (!event || !event.request) {
        return null;
      }
      const url: string = event.request.getRequestUrl();
      const path: string | undefined = localPathOf(url);
      if (path === undefined) {
        // Not ours. Letting it through is what lets the page talk to the paired server.
        return null;
      }

      const context = getContext(this) as common.UIAbilityContext;
      const bytes: Uint8Array | undefined = readAsset(context, path);
      const response: WebResourceResponse = new WebResourceResponse();
      response.setResponseCode(bytes === undefined ? 404 : 200);
      response.setReasonMessage(bytes === undefined ? 'Not Found' : 'OK');
      response.setResponseMimeType(mimeOf(path));
      response.setResponseEncoding('utf-8');
      response.setResponseIsReady(true);
      if (bytes === undefined) {
        response.setResponseData(notFoundBody(path));
      } else {
        response.setResponseData(bytes.buffer as ArrayBuffer);
      }
      return response;
    } catch (error) {
      console.error('[Index] intercept failed:', (error as BusinessError).message);
      return null;
    }
  }

  /**
   * The back gesture. The page gets the first word: its router may have somewhere to go.
   */
  onBackPress(): boolean {
    try {
      // The page asked first; if it handled the gesture it said so by now.
      if (this.controller.accessBackward()) {
        this.controller.backward();
        return true;
      }
    } catch (error) {
      console.error('[Index] backward failed:', (error as BusinessError).message);
    }
    return false;
  }

  /**
   * Resolve the one-time sensor prompt: remember the answer for good, then settle every
   * request that waited on it with the same decision.
   */
  private answerSensor(gate: SensorGate | null, granted: boolean): void {
    gate?.remember(granted);
    this.sensorAsking = false;
    const pending: OnPermissionRequestEvent[] = this.sensorPending;
    this.sensorPending = [];
    for (const ev of pending) {
      if (granted) {
        ev.request.grant(ev.request.getAccessibleResource());
      } else {
        ev.request.deny();
      }
    }
  }

  build() {
    Column() {
      Web({ src: APP_ORIGIN + '/index.html', controller: this.controller })
        .javaScriptAccess(true)
        .domStorageAccess(true)
        .fileAccess(true)
        .javaScriptProxy(this.bridge.javaScriptProxy)
        .mixedMode(MixedMode.All)
        // Let ArkWeb's prefers-color-scheme follow the system. Without this the page's
        // matchMedia('(prefers-color-scheme: dark)') is frozen and a 'system' theme never
        // changes. forceDarkAccess stays false: the page already paints its own two themes and
        // a forced dark algorithm would only invert colours the page chose deliberately.
        .darkMode(WebDarkMode.Auto)
        .forceDarkAccess(false)
        .width('100%')
        .layoutWeight(1)
        .onInterceptRequest((event: OnInterceptRequestEvent): WebResourceResponse | null => {
          return this.intercept(event);
        })
        // Christmas 'shake for a snow globe' reads devicemotion from the page. ArkWeb reports
        // ProtectedResourceType.TYPE_SENSOR here. Ask only on the first launch after the app is
        // installed; every later request (restarts and app updates included) answers silently
        // with the remembered decision (SensorGate, common/SensorGate.ets).
        .onPermissionRequest((event: OnPermissionRequestEvent) => {
          if (!event) return;
          const resources: string[] = event.request.getAccessibleResource();
          // Only the motion sensor is relevant here; deny camera/microphone/other requests.
          let hasSensor: boolean = false;
          for (const r of resources) { if (r === 'TYPE_SENSOR') { hasSensor = true; } }
          if (!hasSensor) { event.request.deny(); return; }
          const gate: SensorGate | null = this.sensorGate;
          if (!gate || gate.shouldAsk()) {
            this.sensorPending.push(event);
            if (this.sensorAsking) return;
            this.sensorAsking = true;
            this.uiContext.showAlertDialog({
              title: '摇一摇，雪花水晶球',
              message: '允许页面使用运动传感器，摇一摇手机就能让水晶球里的雪花飘起来，好吗？',
              primaryButton: { value: '拒绝', action: () => { this.answerSensor(gate, false); } },
              secondaryButton: { value: '允许', action: () => { this.answerSensor(gate, true); } },
              cancel: () => { this.answerSensor(gate, false); }
            });
            return;
          }
          // Already answered once for this install: no dialog, just apply the same decision.
          if (gate.granted()) { event.request.grant(resources); } else { event.request.deny(); }
        })
        .onPageEnd(() => {
          console.info('[Index] page loaded');
        })
        .onErrorReceive((event: OnErrorReceiveEvent) => {
          // A chunk the WebView cannot parse kills the module graph before anything runs, and
          // the boot logo would lift forever. Say so where it can be seen.
          console.error('[Index] page error:', event.error.getErrorInfo());
        })
    }
    .width('100%')
    .height('100%')
    // Layer ③ of the immersive title-bar: the window/page background, in an app resource colour
    // rather than a hardcoded hex. It matches the window background set in EntryAbility, so the
    // first frame and transitions never reveal a white band under the status bar.
    .backgroundColor($r('app.color.page_background'))
  }
}

/**
 * Channel — where this copy of the app came from, which decides who updates it.
 *
 * Harmony has no in-app updater: the app store does it. The answer 'sideload' is what makes
 * lib/channel.js treat this build as one that looks after its own updates, and the Harmony
 * build ships no updater, so that branch does nothing.
 */
class ChannelPlugin extends PluginHandler {
  async invoke(method: string, _payload: string): Promise<string> {
    if (method === 'get') {
      return '{"channel":"sideload"}';
    }
    return Json.error('Channel: unknown method ' + method);
  }
}

/**
 * Capacitor — the few core calls that are not plugin calls.
 *
 * convertFileSrc turns a native file path into a URL the page can load; the app uses it for
 * the photos and videos it keeps offline.
 */
class CapacitorPlugin extends PluginHandler {
  async invoke(method: string, payload: string): Promise<string> {
    if (method === 'convertFileSrc') {
      const parts = new Json(payload);
      const path: string = parts.str('path', '');
      const url: string = path.length > 0 ? 'file://' + path : '';
      return '{"url":' + Json.str(url) + '}';
    }
    return Json.error('Capacitor: unknown method ' + method);
  }
}
