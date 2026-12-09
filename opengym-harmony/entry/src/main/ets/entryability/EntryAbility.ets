/*
 * EntryAbility — the app's entry point.
 *
 * openGym keeps everything in the WebView, so this does the little that belongs to the app
 * rather than the page: the window's own settings (the app is dark, edge to edge), the
 * lifecycle events the App plugin reports to the page, and the files directory the page's
 * bridge writes into.
 */

import { AbilityConstant, Configuration, UIAbility, Want } from '@kit.AbilityKit';
import { window, ColorMetrics } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG: string = 'openGym';

export default class EntryAbility extends UIAbility {
  /**
   * The stage, kept here.
   *
   * API 26's UIAbility has no `windowStage` property of its own any more — the stage comes
   * in as an argument and, unless it is kept, it is gone by the time the window is ready.
   */
  private stage: window.WindowStage | undefined = undefined;

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(0x0000, TAG, 'onCreate');
    // Seed the system colour mode so Index's @StorageProp starts from the real value rather than
    // COLOR_MODE_NOT_SET; a theme set to 'system' is resolved correctly on the very first frame.
    const mode: Configuration = this.context.config;
    AppStorage.setOrCreate('colorMode', mode.colorMode);
  }

  /**
   * The OS flipped light/dark (or another configuration changed). Publish the new colour mode
   * through AppStorage — the official dark-light adaptation pattern — so the page's
   * @StorageProp/@Watch in Index.ets fires and pushes App.systemThemeChange to the Web side.
   * The page decides whether to follow it: a fixed dark/light choice ignores it.
   */
  onConfigurationUpdate(newConfig: Configuration): void {
    AppStorage.setOrCreate('colorMode', newConfig.colorMode);
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(0x0000, TAG, 'onWindowStageCreate');
    this.stage = windowStage;
    windowStage.loadContent('pages/Index', (err: BusinessError) => {
      if (err.code) {
        hilog.error(0x0000, TAG, 'loadContent failed: %{public}s', err.message);
        return;
      }
      hilog.info(0x0000, TAG, 'loadContent ok');
      // The window is drawn edge to edge, the way the app's own layout expects on the
      // other phones. It can only happen once the stage exists, so it goes here.
      this.setWindowLayout();
    });
  }

  onWindowStageDestroy(): void {
    hilog.info(0x0000, TAG, 'onWindowStageDestroy');
    this.stage = undefined;
  }

  onForeground(): void {
    hilog.info(0x0000, TAG, 'onForeground');
  }

  onBackground(): void {
    hilog.info(0x0000, TAG, 'onBackground');
  }

  onDestroy(): void {
    hilog.info(0x0000, TAG, 'onDestroy');
  }

  /**
   * The window itself: dark, and drawn edge to edge so the app's own layout reaches the
   * corners the way it does on the other phones.
   *
   * Two window-level things happen here, matching the immersive title-bar's three layers:
   *   1. Full-screen layout — the Web component reaches under the status bar, so the page's own
   *      gradient blur (components/TopBlur.jsx) can cover the whole top edge.
   *   2. Window background colour — the page is dark by default and its JS theme does not follow
   *      the system, so the fallback colour is the app's own $r('app.color.page_background'), not
   *      a system-following one. This is what stops a white band showing through on the first
   *      frame or during a transition, before the Web content has painted (layer ③ of the
   *      immersive title-bar: "window background colour fallback / prevent white flash").
   */
  private async setWindowLayout(): Promise<void> {
    const stage = this.stage;
    if (!stage) {
      return;
    }
    try {
      const mainWindow: window.Window = await stage.getMainWindow();
      await mainWindow.setWindowLayoutFullScreen(true);
      // An app resource colour, deliberately: the page defaults to dark and switches theme in JS
      // rather than following the system, so a system-following window colour would flash light.
      // setWindowBackgroundColor takes string | ColorMetrics (not Resource); ColorMetrics.resourceColor
      // is the official bridge from $r('app.color.*') to that type, so no hex is hardcoded here.
      mainWindow.setWindowBackgroundColor(ColorMetrics.resourceColor($r('app.color.page_background')));
    } catch (err) {
      hilog.error(0x0000, TAG, 'setWindowLayout failed: %{public}s',
        (err as BusinessError).message);
    }
  }
}
