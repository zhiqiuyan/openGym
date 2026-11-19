/*
 * LiveActivity — the workout on the Live View (实况窗): the capsule on the status bar and the
 * card in the notification centre / lock screen.
 *
 * The page side (lib/live-activity.js) already builds everything the other phones show and calls
 * it through the Capacitor LiveActivity plugin. On Harmony that name lands here, and this file is
 * the only place that knows the Live View Kit shape. It answers the same contract the page calls:
 *
 *   status()                             -> { supported }
 *   update({ wid, attributes, state })   -> {}     attributes and state are JSON strings
 *   end()                                -> {}
 *   drain()                              -> { events: [] }   taps (none here)
 *   ack({ ids })                         -> {}
 *
 * The state carries the running workout (name, current set, target, rest countdown). It is mapped
 * onto a WORKOUT live view: the title is the current exercise, the content is the set and target,
 * and the capsule is a timer — a countdown while a rest runs, the elapsed time while lifting.
 *
 * Live View Kit is an HMS service: the capsule and card only appear once the app has the service
 * enabled in AppGallery Connect and the WORKOUT scenario's rights, and the user has 实况窗 on.
 * Without any of that, isLiveViewEnabled() answers false, status() says so, and the page turns the
 * feature off — nothing crashes and nothing is left half-drawn.
 */

import { liveViewManager } from '@kit.LiveViewKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { PluginHandler } from '../common/PluginHandler';
import { Json } from '../common/Json';

// One workout at a time, so one fixed id. The range is a signed int32; 1001 is ours.
const LIVE_ID: number = 1001;
const EVENT: string = 'WORKOUT';

// The error codes Live View Kit reports (from the SDK's startLiveView/updateLiveView).
const ERR_NOT_EXIST: number = 1003500009;
const ERR_ENDED: number = 1003500010;
const ERR_EXISTS: number = 1003500006;

export class LiveActivityPlugin extends PluginHandler {
  private sequence: number = 0;
  private started: boolean = false;

  async invoke(method: string, payload: string): Promise<string> {
    const json = new Json(payload);
    switch (method) {
      case 'status':
        return this.status();
      case 'update':
        return this.update(json.str('state'), json.str('attributes'));
      case 'end':
        return this.end();
      case 'drain':
        return '{"events":[]}';
      case 'ack':
        return '{}';
      default:
        return Json.build(['"__error":' + Json.str(String(`LiveActivity: unknown method ${method}`))]);
    }
  }

  private async status(): Promise<string> {
    try {
      const on: boolean = await liveViewManager.isLiveViewEnabled();
      return Json.build(['"supported":' + on]);
    } catch (error) {
      return Json.build(['"supported":false']);
    }
  }

  private async update(stateJson: string, attributesJson: string): Promise<string> {
    // An empty state is the page's way of saying the workout is over (buildLiveActivity answered
    // null): end what is showing.
    if (stateJson.length === 0) {
      return this.end();
    }
    const lv: liveViewManager.LiveView | null = this.buildLiveView(stateJson, attributesJson);
    if (lv === null) {
      return '{}';
    }
    try {
      if (!this.started) {
        await liveViewManager.startLiveView(lv);
        this.started = true;
      } else {
        await liveViewManager.updateLiveView(lv);
      }
      return '{}';
    } catch (error) {
      const code: number = (error as BusinessError).code || 0;
      // The system ended it, or it was never created (a process restart lost `started`): create it.
      if (code === ERR_NOT_EXIST || code === ERR_ENDED || code === ERR_EXISTS) {
        try {
          await liveViewManager.startLiveView(lv);
          this.started = true;
          return '{}';
        } catch (inner) {
          const message = (inner as BusinessError).message || String(inner);
          return Json.build(['"__error":' + Json.str(message)]);
        }
      }
      // Not enabled, no scenario right, sequence wrong: the page reads status() and turns itself
      // off; report quietly so one missed update does not stop a running workout's later ones.
      const message = (error as BusinessError).message || String(error);
      return Json.build(['"__error":' + Json.str(message)]);
    }
  }

  private async end(): Promise<string> {
    if (this.started) {
      try {
        const lv: liveViewManager.LiveView = {
          id: LIVE_ID,
          event: EVENT,
          liveViewData: { primary: {} }
        };
        await liveViewManager.stopLiveView(lv);
      } catch (error) {
        // Already gone.
      }
    }
    this.started = false;
    this.sequence = 0;
    return '{}';
  }

  private buildLiveView(stateJson: string, attributesJson: string): liveViewManager.LiveView | null {
    const st = new Json(stateJson);
    const at = new Json(attributesJson);

    const labelsRaw: string | undefined = at.raw('labels');
    const labels: Json = labelsRaw ? new Json(labelsRaw) : new Json('{}');
    const restLabel: string = labels.str('rest', 'Rest');
    const upNextLabel: string = labels.str('next', 'Up next');

    const curRaw: string | undefined = st.raw('cur');
    const cur: Json = (curRaw !== undefined && curRaw !== 'null') ? new Json(curRaw) : new Json('{}');
    const exName: string = cur.str('exName');
    const setLine: string = cur.str('setLine');
    const target: string = cur.str('target');
    const name: string = st.str('name');

    const title: string = exName.length > 0 ? exName : (name.length > 0 ? name : 'openGym');

    const now: number = Date.now();
    const restEndsAt: number | null = this.numOrNull(st, 'restEndsAt');
    const restLeft: number | null = this.numOrNull(st, 'restLeft');

    let content: string;
    let capsule: liveViewManager.TimerCapsule;

    if (restEndsAt !== null && restEndsAt > 0) {
      const left: number = Math.max(0, restEndsAt - now);
      content = restLabel + ' · ' + this.fmt(left);
      capsule = this.timerCapsule(restLabel, left, true, false);
    } else if (restLeft !== null && restLeft > 0) {
      content = restLabel + ' · ' + this.fmt(restLeft);
      capsule = this.timerCapsule(restLabel, restLeft, true, true);
    } else {
      content = (setLine.length > 0 ? setLine + ' · ' : '') + target;
      if (content.length === 0) {
        content = upNextLabel;
      }
      const start: number | null = this.numOrNull(at, 'start');
      const elapsed: number = (start !== null && start > 0) ? Math.max(0, now - start) : 0;
      capsule = this.timerCapsule(upNextLabel, elapsed, false, false);
    }

    const rich: liveViewManager.RichText[] = [{ text: content }];
    this.sequence++;
    const lv: liveViewManager.LiveView = {
      id: LIVE_ID,
      event: EVENT,
      sequence: this.sequence,
      isMute: true,
      liveViewData: {
        primary: { title: title, content: rich, keepTime: 0 },
        capsule: capsule
      }
    };
    return lv;
  }

  private timerCapsule(content: string, time: number, isCountdown: boolean, isPaused: boolean): liveViewManager.TimerCapsule {
    return {
      type: liveViewManager.CapsuleType.CAPSULE_TYPE_TIMER,
      status: 1,
      content: content,
      time: time,
      isCountdown: isCountdown,
      isPaused: isPaused
    };
  }

  /** A JSON number that may be absent or null — the page writes null for "no rest running". */
  private numOrNull(json: Json, name: string): number | null {
    const raw: string | undefined = json.raw(name);
    if (raw === undefined || raw === 'null' || raw.length === 0) {
      return null;
    }
    const n: number = Number(raw);
    return Number.isFinite(n) ? n : null;
  }

  /** mm:ss, or h:mm:ss past the hour. */
  private fmt(ms: number): string {
    const total: number = Math.max(0, Math.floor(ms / 1000));
    const h: number = Math.floor(total / 3600);
    const m: number = Math.floor((total % 3600) / 60);
    const s: number = total % 60;
    const two = (x: number): string => (x < 10 ? '0' + x : String(x));
    return h > 0 ? h + ':' + two(m) + ':' + two(s) : m + ':' + two(s);
  }
}
