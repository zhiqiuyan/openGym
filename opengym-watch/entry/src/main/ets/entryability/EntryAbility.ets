/*
 * EntryAbility — 手表版入口：加载单页 Index，窗口使用黑色背景与手表默认全屏。
 */
import { UIAbility } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';

export default class EntryAbility extends UIAbility {
  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index', (err: BusinessError) => {
      if (err.code) {
        console.error('[EntryAbility] loadContent failed: ' + err.message);
      }
    });
  }
}
