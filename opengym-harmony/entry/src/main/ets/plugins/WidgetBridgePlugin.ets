/*
 * WidgetBridge — the page-side half of the desktop card.
 *
 * On Android the widget reads a SharedPreferences snapshot the app writes; here the desktop card
 * (WorkoutCardFormAbility) reads the same snapshot from the app's preferences. The page's contract
 * is the one lib/widgets.js and lib/widget-logger.js actually call:
 *
 *   write({ json })   -> {}     the snapshot, as a JSON string
 *   drain()           -> { events: [] }   widget taps (none on Harmony yet)
 *   ack({ ids })      -> {}
 *
 * Nothing here has to know the snapshot's shape: it is stored verbatim and the card decodes it.
 */

import { BusinessError } from '@kit.BasicServicesKit';
import common from '@ohos.app.ability.common';
import { PluginHandler } from '../common/PluginHandler';
import { Json } from '../common/Json';
import { writeSnapshot } from '../common/WidgetStore';

export class WidgetBridgePlugin extends PluginHandler {
  async invoke(method: string, payload: string): Promise<string> {
    const json = new Json(payload);
    switch (method) {
      case 'write':
        return this.write(json.str('json'));
      case 'drain':
        // No tap targets on the Harmony card yet: the page drains nothing.
        return '{"events":[]}';
      case 'ack':
        return '{}';
      default:
        return Json.build(['"__error":' + Json.str(String(`WidgetBridge: unknown method ${method}`))]);
    }
  }

  private async write(snapshot: string): Promise<string> {
    try {
      await writeSnapshot(getContext() as common.Context, snapshot);
      return '{}';
    } catch (error) {
      const message = (error as BusinessError).message || String(error);
      return Json.build(['"__error":' + Json.str(message)]);
    }
  }
}
