/*
 * WidgetStore — where the widget snapshot lives, shared by two abilities.
 *
 * The page writes the Home Screen snapshot (buildWidgetSnapshot in lib/widgets.js) through the
 * WidgetBridge plugin, and the desktop card reads it. The two run in different processes — the
 * page in EntryAbility, the card in WorkoutCardFormAbility — so the snapshot has to sit in
 * persisted storage both can open: the app's preferences. A Preferences store is a file in the
 * app sandbox, so it is the same store whichever ability opens it.
 */

import { preferences } from '@kit.ArkData';
import common from '@ohos.app.ability.common';

const STORE_NAME: string = 'opengym_widget';
const SNAPSHOT_KEY: string = 'snapshot';

/** Write the snapshot (a JSON string) so the desktop card can read it. */
export async function writeSnapshot(ctx: common.Context, snapshot: string): Promise<void> {
  const store: preferences.Preferences = await preferences.getPreferences(ctx, { name: STORE_NAME });
  await store.put(SNAPSHOT_KEY, snapshot);
  await store.flush();
}

/** Read the snapshot, or '' when nothing was written yet. */
export async function readSnapshot(ctx: common.Context): Promise<string> {
  try {
    const store: preferences.Preferences = await preferences.getPreferences(ctx, { name: STORE_NAME });
    const value: preferences.ValueType = await store.get(SNAPSHOT_KEY, '');
    return typeof value === 'string' ? value : '';
  } catch (error) {
    return '';
  }
}
