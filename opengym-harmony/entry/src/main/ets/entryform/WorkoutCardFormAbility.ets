/*
 * WorkoutCardFormAbility — the desktop card's data provider.
 *
 * The card (WorkoutCardPage) runs in its own process and cannot read the app, so this ability
 * reads the snapshot the app wrote (through WidgetBridgePlugin → WidgetStore) and hands the card a
 * small formBindingData: the title, the "done / planned" line, the accent and the week's heatmap
 * as a JSON string.
 *
 * onAddForm can only answer synchronously, so it returns an empty first frame and refreshes as
 * soon as the snapshot is read; onUpdateForm (the system's timed refresh) does the same.
 */

import { FormExtensionAbility, formBindingData, formProvider, formInfo } from '@kit.FormKit';
import { Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { readSnapshot } from '../common/WidgetStore';
import { Json } from '../common/Json';

export default class WorkoutCardFormAbility extends FormExtensionAbility {
  onAddForm(want: Want): formBindingData.FormBindingData {
    const formId: string = this.formIdOf(want);
    this.refresh(formId);
    return formBindingData.createFormBindingData(this.emptyData());
  }

  onUpdateForm(formId: string): void {
    this.refresh(formId);
  }

  private formIdOf(want: Want): string {
    try {
      const params: Record<string, Object> | undefined = want.parameters;
      if (params !== undefined) {
        const id: Object | undefined = params[formInfo.FormParam.IDENTITY_KEY];
        if (id !== undefined) {
          return String(id);
        }
      }
    } catch (e) {
      // The identity is missing; this card cannot be refreshed now.
    }
    return '';
  }

  private refresh(formId: string): void {
    if (formId.length === 0) {
      return;
    }
    readSnapshot(this.context).then((snap: string) => {
      const data: string = this.buildData(snap);
      formProvider.updateForm(formId, formBindingData.createFormBindingData(data)).catch((error: BusinessError) => {
        console.error('[WorkoutCard] updateForm failed:', error.message);
      });
    }).catch((error: BusinessError) => {
      console.error('[WorkoutCard] readSnapshot failed:', error.message);
    });
  }

  private emptyData(): string {
    return Json.build([
      '"title":' + Json.str('本周运动'),
      '"subtitle":' + Json.str(''),
      '"accent":' + Json.str('#a3e635'),
      '"heat":' + Json.str('[]')
    ]);
  }

  private buildData(snap: string): string {
    const json = new Json(snap);
    const heatRaw: string = json.raw('heatmap') ?? '[]';
    const weekRaw: string | undefined = json.raw('week');
    const week: Json = weekRaw !== undefined ? new Json(weekRaw) : new Json('{}');
    const done: number = week.num('done');
    const planned: number = week.num('planned');
    const labelsRaw: string | undefined = json.raw('labels');
    const labels: Json = labelsRaw !== undefined ? new Json(labelsRaw) : new Json('{}');
    const title: string = labels.str('thisWeek', '本周运动');
    const accent: string = json.str('accent', '#a3e635');
    const subtitle: string = String(done) + ' / ' + String(planned);
    return Json.build([
      '"title":' + Json.str(title),
      '"subtitle":' + Json.str(subtitle),
      '"accent":' + Json.str(accent),
      '"heat":' + Json.str(heatRaw)
    ]);
  }
}
