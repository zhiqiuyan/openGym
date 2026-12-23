/*
 * Index — 智练场手表版的主页面。
 *
 * 华为手表（HarmonyOS wearable）屏幕为圆形小屏，应用采用单页多屏切换：
 * 首页 / 训练计划 / 计划详情 / 训练中 / 总结 / 历史 / 动作库 / 设置 / 编辑组。
 * 所有界面只使用 ArkUI 系统组件与系统 Symbol 图标，品牌色来自应用资源。
 * 训练数据保存在手表本地（preferences），字段与上游手机↔手表同步协议保持一致
 * （wid / exId / entryIdx / setIdx / sid / w / r / sec / at），便于后续接入
 * Wear Engine 时直接复用这套模型。
 */

import common from '@ohos.app.ability.common';
import { BusinessError } from '@kit.BasicServicesKit';
import { window } from '@kit.ArkUI';
import { vibrator } from '@kit.SensorServiceKit';
import { WatchStore } from '../common/Store';
import {
  ActiveSession,
  ExerciseDef,
  HistoryRecord,
  NextSet,
  Routine,
  RoutineExercise,
  SessionExercise,
  SetRow,
  Settings,
  allSetCount,
  cloneSession,
  defaultSettings,
  doneSetCount,
  formatClock,
  formatDate,
  formatDateFull,
  formatDuration,
  formatTime,
  makeSet,
  newId,
  nextOpenSet,
  sessionVolume,
  unitStepKg,
  volumeText,
  weightNumberText,
  weightText
} from '../common/Models';
import {
  EXERCISES,
  GROUPS,
  GROUP_ALL,
  ROUTINES,
  findExercise,
  findRoutine,
  routineSummary
} from '../common/Catalog';

interface EditTarget {
  exIdx: number;
  setIdx: number;
}

@Entry
@Component
struct Index {
  private store: WatchStore | null = null;
  private timer: number = -1;
  @State route: string = 'home';
  @State settings: Settings = defaultSettings();
  @State active: ActiveSession | null = null;
  @State history: HistoryRecord[] = [];
  @State now: number = Date.now();
  @State lastFinished: HistoryRecord | null = null;
  @State selectedRoutineId: string = '';
  @State historyDetail: HistoryRecord | null = null;
  @State editingSet: EditTarget | null = null;
  @State libraryGroup: string = GROUP_ALL;
  @State libraryFromSession: boolean = false;

  aboutToAppear(): void {
    this.store = new WatchStore(getContext(this) as common.Context);
    this.loadState();
    this.now = Date.now();
    this.timer = setInterval(() => {
      this.tick();
    }, 250);
  }

  aboutToDisappear(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
    this.setAwake(false);
  }

  onBackPress(): boolean {
    if (this.editingSet !== null) {
      this.editingSet = null;
      return true;
    }
    if (this.route === 'home') {
      return false;
    }
    if (this.route === 'session') {
      this.route = 'home';
      this.syncAwake();
      return true;
    }
    if (this.route === 'summary') {
      this.route = 'home';
      return true;
    }
    if (this.route === 'historyDetail') {
      this.route = 'history';
      return true;
    }
    if (this.route === 'routineDetail') {
      this.route = 'routines';
      return true;
    }
    if (this.route === 'library' && this.libraryFromSession) {
      this.route = 'session';
      return true;
    }
    this.route = 'home';
    return true;
  }

  // ---------------------------------------------------------------- state

  private loadState(): void {
    const s: WatchStore | null = this.store;
    if (!s) {
      return;
    }
    const settingsRaw: string = s.getString('settings', '');
    if (settingsRaw.length > 0) {
      try {
        const loaded: Settings = JSON.parse(settingsRaw) as Settings;
        this.settings = loaded;
      } catch (e) {
        this.settings = defaultSettings();
      }
    }
    const activeRaw: string = s.getString('active', '');
    if (activeRaw.length > 0) {
      try {
        this.active = JSON.parse(activeRaw) as ActiveSession;
      } catch (e) {
        this.active = null;
      }
    }
    const historyRaw: string = s.getString('history', '');
    if (historyRaw.length > 0) {
      try {
        this.history = JSON.parse(historyRaw) as HistoryRecord[];
      } catch (e) {
        this.history = [];
      }
    }
  }

  private persistSettings(): void {
    this.store?.setString('settings', JSON.stringify(this.settings));
  }

  private persistHistory(): void {
    this.store?.setString('history', JSON.stringify(this.history));
  }

  private mutateActive(fn: (s: ActiveSession) => void): void {
    const cur: ActiveSession | null = this.active;
    if (!cur) {
      return;
    }
    const copy: ActiveSession = cloneSession(cur);
    fn(copy);
    this.active = copy;
    this.store?.setString('active', JSON.stringify(copy));
  }

  private resetActive(): void {
    this.active = null;
    this.store?.remove('active');
  }

  private tick(): void {
    const t: number = Date.now();
    this.now = t;
    const s: ActiveSession | null = this.active;
    if (s !== null && s.restEnd > 0 && t >= s.restEnd) {
      this.mutateActive((a: ActiveSession) => {
        a.restEnd = 0;
        a.restTotal = 0;
        a.restLabel = '';
      });
      this.buzz(320);
    }
  }

  private buzz(ms: number): void {
    if (!this.settings.vibrate) {
      return;
    }
    try {
      vibrator.startVibration({ type: 'time', duration: ms }, { id: 0, usage: 'alarm' })
        .then(() => {
        })
        .catch((err: BusinessError) => {
          console.error('[Index] vibrate failed: ' + err.message);
        });
    } catch (e) {
      console.error('[Index] vibrate threw');
    }
  }

  private setAwake(on: boolean): void {
    try {
      window.getLastWindow(getContext(this) as common.Context)
        .then((win: window.Window) => {
          win.setWindowKeepScreenOn(on).catch((err: BusinessError) => {
            console.error('[Index] keepScreenOn failed: ' + err.message);
          });
        })
        .catch((err: BusinessError) => {
          console.error('[Index] getLastWindow failed: ' + err.message);
        });
    } catch (e) {
      console.error('[Index] awake threw');
    }
  }

  private syncAwake(): void {
    const on: boolean = this.route === 'session' && this.active !== null && this.settings.keepAwake;
    this.setAwake(on);
  }

  // ---------------------------------------------------------------- actions

  private startRoutine(rt: Routine): void {
    const exercises: SessionExercise[] = [];
    for (let i = 0; i < rt.exercises.length; i++) {
      const re: RoutineExercise = rt.exercises[i];
      const name: string = this.nameOf(re.exId);
      const sets: SetRow[] = [];
      for (let j = 0; j < re.sets; j++) {
        sets.push(makeSet(re.w, re.r, re.rest > 0 ? re.rest : this.settings.restSec));
      }
      exercises.push({ exId: re.exId, name: name, entryIdx: i, sets: sets });
    }
    this.active = {
      wid: newId('watch'),
      name: rt.name,
      routineId: rt.id,
      startedAt: Date.now(),
      exercises: exercises,
      restEnd: 0,
      restTotal: 0,
      restLabel: ''
    };
    this.store?.setString('active', JSON.stringify(this.active));
    this.route = 'session';
    this.now = Date.now();
    this.syncAwake();
    this.buzz(20);
  }

  private startFree(): void {
    this.active = {
      wid: newId('watch'),
      name: '自由训练',
      routineId: '',
      startedAt: Date.now(),
      exercises: [],
      restEnd: 0,
      restTotal: 0,
      restLabel: ''
    };
    this.store?.setString('active', JSON.stringify(this.active));
    this.route = 'session';
    this.now = Date.now();
    this.syncAwake();
    this.buzz(20);
  }

  private nameOf(exId: string): string {
    const def: ExerciseDef | null = findExercise(exId);
    return def ? def.name : '动作';
  }

  private lastWeightFor(exId: string): number {
    for (const h of this.history) {
      for (const ex of h.exercises) {
        if (ex.exId === exId && ex.sets.length > 0) {
          const w: number = ex.sets[ex.sets.length - 1].w;
          if (w > 0) {
            return w;
          }
        }
      }
    }
    return 0;
  }

  private addExercise(exId: string): void {
    if (this.active === null) {
      this.startFree();
    }
    const name: string = this.nameOf(exId);
    const w: number = this.lastWeightFor(exId);
    const rest: number = this.settings.restSec;
    const sets: SetRow[] = [makeSet(w, 10, rest), makeSet(w, 10, rest), makeSet(w, 10, rest)];
    this.mutateActive((a: ActiveSession) => {
      a.exercises.push({ exId: exId, name: name, entryIdx: a.exercises.length, sets: sets });
      a.restEnd = 0;
      a.restTotal = 0;
      a.restLabel = '';
    });
    this.route = 'session';
    this.syncAwake();
  }

  private addSet(exIdx: number): void {
    this.mutateActive((a: ActiveSession) => {
      const ex: SessionExercise = a.exercises[exIdx];
      const last: SetRow = ex.sets[ex.sets.length - 1];
      const w: number = last ? last.w : this.lastWeightFor(ex.exId);
      const r: number = last ? last.r : 10;
      const rest: number = last ? last.rest : this.settings.restSec;
      ex.sets.push(makeSet(w, r, rest));
    });
  }

  private removeSet(exIdx: number, setIdx: number): void {
    this.mutateActive((a: ActiveSession) => {
      const ex: SessionExercise = a.exercises[exIdx];
      if (ex.sets.length <= 1 || ex.sets[setIdx].done) {
        return;
      }
      ex.sets.splice(setIdx, 1);
      a.restEnd = 0;
      a.restTotal = 0;
      a.restLabel = '';
    });
    this.editingSet = null;
  }

  private toggleSetDone(exIdx: number, setIdx: number): void {
    const now: number = Date.now();
    let startedRest: boolean = false;
    this.mutateActive((a: ActiveSession) => {
      if (exIdx < 0 || exIdx >= a.exercises.length) {
        return;
      }
      const ex: SessionExercise = a.exercises[exIdx];
      if (setIdx < 0 || setIdx >= ex.sets.length) {
        return;
      }
      const st: SetRow = ex.sets[setIdx];
      if (!st.done) {
        st.done = true;
        st.doneAt = now;
        if (st.rest > 0) {
          a.restEnd = now + st.rest * 1000;
          a.restTotal = st.rest;
          a.restLabel = ex.name + ' · 第 ' + (setIdx + 1) + ' 组';
          startedRest = true;
        }
      } else {
        st.done = false;
        st.doneAt = 0;
        a.restEnd = 0;
        a.restTotal = 0;
        a.restLabel = '';
      }
    });
    this.now = now;
    this.buzz(startedRest ? 12 : 8);
  }

  private openEdit(exIdx: number, setIdx: number): void {
    this.editingSet = { exIdx: exIdx, setIdx: setIdx };
  }

  private closeEdit(): void {
    this.editingSet = null;
  }

  private editWeight(deltaKg: number): void {
    const tgt: EditTarget | null = this.editingSet;
    if (!tgt) {
      return;
    }
    this.mutateActive((a: ActiveSession) => {
      const st: SetRow = a.exercises[tgt.exIdx].sets[tgt.setIdx];
      st.w = Math.max(0, Math.round((st.w + deltaKg) * 100) / 100);
    });
  }

  private editReps(delta: number): void {
    const tgt: EditTarget | null = this.editingSet;
    if (!tgt) {
      return;
    }
    this.mutateActive((a: ActiveSession) => {
      const st: SetRow = a.exercises[tgt.exIdx].sets[tgt.setIdx];
      st.r = Math.max(1, st.r + delta);
    });
  }

  private editRest(delta: number): void {
    const tgt: EditTarget | null = this.editingSet;
    if (!tgt) {
      return;
    }
    this.mutateActive((a: ActiveSession) => {
      const st: SetRow = a.exercises[tgt.exIdx].sets[tgt.setIdx];
      st.rest = Math.max(0, Math.min(600, st.rest + delta));
    });
  }

  private adjustRest(deltaSec: number): void {
    const now: number = Date.now();
    this.mutateActive((a: ActiveSession) => {
      if (a.restEnd <= 0) {
        return;
      }
      const next: number = a.restEnd + deltaSec * 1000;
      if (next <= now) {
        a.restEnd = 0;
        a.restTotal = 0;
        a.restLabel = '';
      } else {
        a.restEnd = next;
        const remainSec: number = Math.ceil((next - now) / 1000);
        if (remainSec > a.restTotal) {
          a.restTotal = remainSec;
        }
      }
    });
    this.now = now;
  }

  private skipRest(): void {
    this.mutateActive((a: ActiveSession) => {
      a.restEnd = 0;
      a.restTotal = 0;
      a.restLabel = '';
    });
    this.now = Date.now();
  }

  private finishSession(): void {
    const s: ActiveSession | null = this.active;
    if (!s) {
      return;
    }
    const ended: number = Date.now();
    let reps: number = 0;
    for (const ex of s.exercises) {
      for (const st of ex.sets) {
        if (st.done) {
          reps += st.r;
        }
      }
    }
    const rec: HistoryRecord = {
      wid: s.wid,
      name: s.name,
      startedAt: s.startedAt,
      endedAt: ended,
      durationSec: Math.max(1, Math.round((ended - s.startedAt) / 1000)),
      totalSets: doneSetCount(s.exercises),
      totalReps: reps,
      volume: sessionVolume(s.exercises),
      exercises: JSON.parse(JSON.stringify(s.exercises)) as SessionExercise[]
    };
    const nextHistory: HistoryRecord[] = [rec];
    for (const h of this.history) {
      nextHistory.push(h);
    }
    this.history = nextHistory;
    this.persistHistory();
    this.resetActive();
    this.lastFinished = rec;
    this.editingSet = null;
    this.route = 'summary';
    this.setAwake(false);
    this.buzz(120);
  }

  private confirmDiscard(): void {
    this.getUIContext().showAlertDialog({
      title: '放弃本次训练？',
      message: '本次已经勾选的组不会保存。',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '放弃',
        action: () => {
          this.resetActive();
          this.editingSet = null;
          this.route = 'home';
          this.setAwake(false);
        }
      },
      cancel: () => {
      }
    });
  }

  private confirmDeleteHistory(wid: string): void {
    this.getUIContext().showAlertDialog({
      title: '删除这条记录？',
      message: '删除后无法恢复。',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '删除',
        action: () => {
          const kept: HistoryRecord[] = [];
          for (const h of this.history) {
            if (h.wid !== wid) {
              kept.push(h);
            }
          }
          this.history = kept;
          this.persistHistory();
          this.historyDetail = null;
          this.route = 'history';
        }
      },
      cancel: () => {
      }
    });
  }

  private confirmClearAll(): void {
    this.getUIContext().showAlertDialog({
      title: '清空所有记录？',
      message: '将删除全部训练历史与本次进行中的训练。',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '清空',
        action: () => {
          this.history = [];
          this.persistHistory();
          this.resetActive();
          this.lastFinished = null;
          this.route = 'home';
        }
      },
      cancel: () => {
      }
    });
  }

  private cycleUnit(): void {
    const next: Settings = {
      unit: this.settings.unit === 'kg' ? 'lb' : 'kg',
      restSec: this.settings.restSec,
      vibrate: this.settings.vibrate,
      keepAwake: this.settings.keepAwake
    };
    this.settings = next;
    this.persistSettings();
  }

  private changeRestSec(delta: number): void {
    const v: number = Math.max(15, Math.min(300, this.settings.restSec + delta));
    const next: Settings = {
      unit: this.settings.unit,
      restSec: v,
      vibrate: this.settings.vibrate,
      keepAwake: this.settings.keepAwake
    };
    this.settings = next;
    this.persistSettings();
  }

  private setVibrate(on: boolean): void {
    const next: Settings = {
      unit: this.settings.unit,
      restSec: this.settings.restSec,
      vibrate: on,
      keepAwake: this.settings.keepAwake
    };
    this.settings = next;
    this.persistSettings();
  }

  private setKeepAwake(on: boolean): void {
    const next: Settings = {
      unit: this.settings.unit,
      restSec: this.settings.restSec,
      vibrate: this.settings.vibrate,
      keepAwake: on
    };
    this.settings = next;
    this.persistSettings();
    this.syncAwake();
  }

  // ---------------------------------------------------------------- helpers

  private isResting(s: ActiveSession): boolean {
    return s.restEnd > 0 && s.restEnd > this.now;
  }

  private restRemainSec(s: ActiveSession): number {
    return Math.max(0, Math.ceil((s.restEnd - this.now) / 1000));
  }

  private restRemainMs(s: ActiveSession): number {
    return Math.max(0, s.restEnd - this.now);
  }

  private nextSetText(s: ActiveSession): string {
    const n: NextSet | null = nextOpenSet(s.exercises);
    if (n === null) {
      return '所有组已完成，可以结束训练';
    }
    return '下一组 · ' + n.exName + ' ' + weightText(n.w, this.settings.unit) + ' × ' + n.r;
  }

  private weekCount(): number {
    const since: number = Date.now() - 7 * 24 * 3600 * 1000;
    let n: number = 0;
    for (const h of this.history) {
      if (h.endedAt >= since) {
        n++;
      }
    }
    return n;
  }

  private weekMinutes(): number {
    const since: number = Date.now() - 7 * 24 * 3600 * 1000;
    let sec: number = 0;
    for (const h of this.history) {
      if (h.endedAt >= since) {
        sec += h.durationSec;
      }
    }
    return Math.round(sec / 60);
  }

  private filteredExercises(): ExerciseDef[] {
    if (this.libraryGroup === GROUP_ALL) {
      return EXERCISES;
    }
    const out: ExerciseDef[] = [];
    for (const ex of EXERCISES) {
      if (ex.group === this.libraryGroup) {
        out.push(ex);
      }
    }
    return out;
  }

  private doneText(ex: SessionExercise): string {
    let n: number = 0;
    for (const st of ex.sets) {
      if (st.done) {
        n++;
      }
    }
    return n + '/' + ex.sets.length;
  }

  // ---------------------------------------------------------------- shared UI

  @Builder
  TopBar(title: string, back: string) {
    Row() {
      Button({ type: ButtonType.Circle }) {
        SymbolGlyph($r('sys.symbol.chevron_left'))
          .fontSize(20)
          .fontColor([$r('app.color.text')])
      }
      .width(40)
      .height(40)
      .backgroundColor($r('app.color.surface'))
      .onClick(() => {
        this.route = back;
        this.syncAwake();
      })

      Text(title)
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ left: 8 })
        .layoutWeight(1)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  StatCell(label: string, value: string) {
    Column({ space: 2 }) {
      Text(value)
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text'))
      Text(label)
        .fontSize(11)
        .fontColor($r('app.color.text_muted'))
    }
    .layoutWeight(1)
  }

  // ---------------------------------------------------------------- home

  @Builder
  HomeScreen() {
    Column() {
      Scroll() {
        Column({ space: 10 }) {
          Row() {
            Column({ space: 2 }) {
              Text('智练场')
                .fontSize(22)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text'))
              Text(formatDate(this.now))
                .fontSize(12)
                .fontColor($r('app.color.text_muted'))
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Button({ type: ButtonType.Circle }) {
              SymbolGlyph($r('sys.symbol.gearshape'))
                .fontSize(19)
                .fontColor([$r('app.color.text')])
            }
            .width(42)
            .height(42)
            .backgroundColor($r('app.color.surface'))
            .onClick(() => {
              this.route = 'settings';
            })
          }
          .width('100%')

          if (this.active !== null) {
            Column({ space: 6 }) {
              Row({ space: 6 }) {
                SymbolGlyph($r('sys.symbol.timer'))
                  .fontSize(14)
                  .fontColor([$r('app.color.accent')])
                Text('训练进行中')
                  .fontSize(12)
                  .fontColor($r('app.color.accent'))
              }

              Text((this.active as ActiveSession).name)
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text'))

              Text(formatClock(this.now - (this.active as ActiveSession).startedAt))
                .fontSize(22)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text'))

              Button('继续训练')
                .width('100%')
                .height(44)
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.accent_text'))
                .backgroundColor($r('app.color.accent'))
                .borderRadius(22)
                .onClick(() => {
                  this.route = 'session';
                  this.syncAwake();
                })
            }
            .width('100%')
            .padding(12)
            .borderRadius(16)
            .backgroundColor($r('app.color.surface'))
            .alignItems(HorizontalAlign.Start)
          } else {
            Button('开始训练')
              .width('100%')
              .height(54)
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor($r('app.color.accent_text'))
              .backgroundColor($r('app.color.accent'))
              .borderRadius(27)
              .onClick(() => {
                this.route = 'routines';
              })
          }

          Row({ space: 8 }) {
            Column({ space: 4 }) {
              SymbolGlyph($r('sys.symbol.play_fill'))
                .fontSize(18)
                .fontColor([$r('app.color.text')])
              Text('自由训练')
                .fontSize(11)
                .fontColor($r('app.color.text_muted'))
            }
            .layoutWeight(1)
            .height(58)
            .justifyContent(FlexAlign.Center)
            .borderRadius(14)
            .backgroundColor($r('app.color.surface'))
            .onClick(() => {
              if (this.active === null) {
                this.startFree();
              } else {
                this.route = 'session';
                this.syncAwake();
              }
            })

            Column({ space: 4 }) {
              SymbolGlyph($r('sys.symbol.clock'))
                .fontSize(18)
                .fontColor([$r('app.color.text')])
              Text('历史记录')
                .fontSize(11)
                .fontColor($r('app.color.text_muted'))
            }
            .layoutWeight(1)
            .height(58)
            .justifyContent(FlexAlign.Center)
            .borderRadius(14)
            .backgroundColor($r('app.color.surface'))
            .onClick(() => {
              this.route = 'history';
            })

            Column({ space: 4 }) {
              SymbolGlyph($r('sys.symbol.list_bullet'))
                .fontSize(18)
                .fontColor([$r('app.color.text')])
              Text('动作库')
                .fontSize(11)
                .fontColor($r('app.color.text_muted'))
            }
            .layoutWeight(1)
            .height(58)
            .justifyContent(FlexAlign.Center)
            .borderRadius(14)
            .backgroundColor($r('app.color.surface'))
            .onClick(() => {
              this.libraryFromSession = false;
              this.route = 'library';
            })
          }
          .width('100%')

          Text('本周 ' + this.weekCount() + ' 次训练 · ' + this.weekMinutes() + ' 分钟')
            .fontSize(11)
            .fontColor($r('app.color.text_muted'))
            .margin({ top: 2 })
        }
        .width('100%')
        .padding({ top: 22, bottom: 16, left: 10, right: 10 })
      }
      .scrollBar(BarState.Off)
      .width('100%')
      .height('100%')
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
  }

  // ---------------------------------------------------------------- routines

  @Builder
  RoutinesScreen() {
    Column({ space: 8 }) {
      this.TopBar('训练计划', 'home')
      Scroll() {
        Column({ space: 8 }) {
          ForEach(ROUTINES, (rt: Routine) => {
            Column({ space: 3 }) {
              Text(rt.name)
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text'))
              Text(rt.desc)
                .fontSize(11)
                .fontColor($r('app.color.text_muted'))
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(routineSummary(rt))
                .fontSize(11)
                .fontColor($r('app.color.accent'))
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .padding({ top: 10, bottom: 10, left: 12, right: 12 })
            .borderRadius(14)
            .backgroundColor($r('app.color.surface'))
            .onClick(() => {
              this.selectedRoutineId = rt.id;
              this.route = 'routineDetail';
            })
          }, (rt: Routine) => rt.id)
        }
        .width('100%')
        .padding({ bottom: 10 })
      }
      .scrollBar(BarState.Off)
      .layoutWeight(1)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding({ top: 18, bottom: 12, left: 8, right: 8 })
  }

  @Builder
  RoutineDetail(rt: Routine) {
    Column({ space: 8 }) {
      this.TopBar(rt.name, 'routines')
      Scroll() {
        Column({ space: 8 }) {
          Text(rt.desc)
            .fontSize(12)
            .fontColor($r('app.color.text_muted'))
            .width('100%')

          Column({ space: 6 }) {
            ForEach(rt.exercises, (re: RoutineExercise, idx: number) => {
              Row({ space: 6 }) {
                Text(this.nameOf(re.exId))
                  .fontSize(14)
                  .fontColor($r('app.color.text'))
                  .layoutWeight(1)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(re.sets + ' × ' + re.r + ' · ' + weightText(re.w, this.settings.unit))
                  .fontSize(12)
                  .fontColor($r('app.color.text_muted'))
              }
              .width('100%')
              .height(30)
            }, (re: RoutineExercise, idx: number) => rt.id + '-' + idx)
          }
          .width('100%')
          .padding({ top: 8, bottom: 8, left: 10, right: 10 })
          .borderRadius(14)
          .backgroundColor($r('app.color.surface'))

          Button('开始这个计划')
            .width('100%')
            .height(46)
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.accent_text'))
            .backgroundColor($r('app.color.accent'))
            .borderRadius(23)
            .onClick(() => {
              this.startRoutine(rt);
            })
        }
        .width('100%')
        .padding({ bottom: 10 })
      }
      .scrollBar(BarState.Off)
      .layoutWeight(1)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding({ top: 18, bottom: 12, left: 8, right: 8 })
  }

  // ---------------------------------------------------------------- session

  @Builder
  RestPanel(s: ActiveSession) {
    Column({ space: 6 }) {
      Stack() {
        Progress({ value: this.restRemainSec(s), total: Math.max(1, s.restTotal), type: ProgressType.Ring })
          .width(104)
          .height(104)
          .color($r('app.color.accent'))
          .backgroundColor($r('app.color.surface_high'))
          .style({ strokeWidth: 7 })
        Column({ space: 0 }) {
          Text(formatClock(this.restRemainMs(s)))
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.text'))
          Text('休息')
            .fontSize(10)
            .fontColor($r('app.color.text_muted'))
        }
      }

      Row({ space: 6 }) {
        Button('-15')
          .width(56)
          .height(36)
          .fontSize(13)
          .fontColor($r('app.color.text'))
          .backgroundColor($r('app.color.surface_high'))
          .borderRadius(18)
          .onClick(() => {
            this.adjustRest(-15);
          })
        Button('跳过')
          .width(64)
          .height(36)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.accent_text'))
          .backgroundColor($r('app.color.accent'))
          .borderRadius(18)
          .onClick(() => {
            this.skipRest();
          })
        Button('+15')
          .width(56)
          .height(36)
          .fontSize(13)
          .fontColor($r('app.color.text'))
          .backgroundColor($r('app.color.surface_high'))
          .borderRadius(18)
          .onClick(() => {
            this.adjustRest(15);
          })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  SessionScreen(s: ActiveSession) {
    Column({ space: 6 }) {
      Row({ space: 6 }) {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.chevron_left'))
            .fontSize(19)
            .fontColor([$r('app.color.text')])
        }
        .width(36)
        .height(36)
        .backgroundColor($r('app.color.surface'))
        .onClick(() => {
          this.route = 'home';
          this.syncAwake();
        })

        Column({ space: 0 }) {
          Text(s.name)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(doneSetCount(s.exercises) + '/' + allSetCount(s.exercises) + ' 组 · ' +
          formatClock(this.now - s.startedAt))
            .fontSize(10)
            .fontColor($r('app.color.text_muted'))
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .margin({ left: 4 })

        Button('完成')
          .width(52)
          .height(34)
          .fontSize(13)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.accent_text'))
          .backgroundColor($r('app.color.accent'))
          .borderRadius(17)
          .onClick(() => {
            this.finishSession();
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (this.isResting(s)) {
        this.RestPanel(s)
        Text(this.nextSetText(s))
          .fontSize(11)
          .fontColor($r('app.color.text_muted'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      } else {
        Row({ space: 8 }) {
          Text(volumeText(sessionVolume(s.exercises), this.settings.unit))
            .fontSize(12)
            .fontColor($r('app.color.text_muted'))
          Text('容量')
            .fontSize(10)
            .fontColor($r('app.color.text_muted'))
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
      }

      if (s.exercises.length === 0) {
        Column({ space: 8 }) {
          Text('还没有动作')
            .fontSize(14)
            .fontColor($r('app.color.text_muted'))
          Button('添加动作')
            .height(40)
            .fontSize(14)
            .fontColor($r('app.color.accent_text'))
            .backgroundColor($r('app.color.accent'))
            .borderRadius(20)
            .onClick(() => {
              this.libraryFromSession = true;
              this.libraryGroup = GROUP_ALL;
              this.route = 'library';
            })
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .width('100%')
      } else {
        List({ space: 6 }) {
          ForEach(s.exercises, (ex: SessionExercise, exIdx: number) => {
            ListItem() {
              Column({ space: 2 }) {
                Row({ space: 4 }) {
                  Text(ex.name)
                    .fontSize(13)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text'))
                    .layoutWeight(1)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(this.doneText(ex))
                    .fontSize(10)
                    .fontColor($r('app.color.text_muted'))
                  Text('+组')
                    .fontSize(11)
                    .fontColor($r('app.color.accent'))
                    .padding({ left: 6, right: 2, top: 2, bottom: 2 })
                    .onClick(() => {
                      this.addSet(exIdx);
                    })
                }
                .width('100%')

                ForEach(ex.sets, (st: SetRow, setIdx: number) => {
                  Row({ space: 4 }) {
                    Text('' + (setIdx + 1))
                      .fontSize(11)
                      .fontColor(st.done ? $r('app.color.accent') : $r('app.color.text_muted'))
                      .width(16)
                      .textAlign(TextAlign.Center)

                    Text(weightNumberText(st.w, this.settings.unit) + ' ' + this.settings.unit + ' × ' + st.r)
                      .fontSize(14)
                      .fontColor(st.done ? $r('app.color.text_muted') : $r('app.color.text'))
                            .layoutWeight(1)
                      .padding({ top: 6, bottom: 6 })
                      .onClick(() => {
                        this.openEdit(exIdx, setIdx);
                      })

                    Button({ type: ButtonType.Circle }) {
                      if (st.done) {
                        SymbolGlyph($r('sys.symbol.checkmark'))
                          .fontSize(13)
                          .fontColor([$r('app.color.accent_text')])
                      }
                    }
                    .width(34)
                    .height(34)
                    .backgroundColor(st.done ? $r('app.color.accent') : $r('app.color.surface_high'))
                    .onClick(() => {
                      this.toggleSetDone(exIdx, setIdx);
                    })
                  }
                  .width('100%')
                  .height(38)
                }, (st: SetRow, setIdx: number) => st.sid + '-' + setIdx + '-' + (st.done ? '1' : '0') + '-' + st.w + '-' + st.r + '-' + st.rest)
              }
              .width('100%')
              .padding({ top: 6, bottom: 6, left: 8, right: 8 })
              .borderRadius(12)
              .backgroundColor($r('app.color.surface'))
            }
          }, (ex: SessionExercise, exIdx: number) => ex.exId + '-' + exIdx + '-' + ex.sets.length + '-' + this.doneText(ex))
        }
        .scrollBar(BarState.Off)
        .layoutWeight(1)
        .width('100%')

        Row({ space: 8 }) {
          Button('添加动作')
            .layoutWeight(1)
            .height(36)
            .fontSize(13)
            .fontColor($r('app.color.text'))
            .backgroundColor($r('app.color.surface'))
            .borderRadius(18)
            .onClick(() => {
              this.libraryFromSession = true;
              this.libraryGroup = GROUP_ALL;
              this.route = 'library';
            })
          Button('放弃')
            .width(60)
            .height(36)
            .fontSize(13)
            .fontColor($r('app.color.danger'))
            .backgroundColor($r('app.color.surface'))
            .borderRadius(18)
            .onClick(() => {
              this.confirmDiscard();
            })
        }
        .width('100%')
      }
    }
    .width('100%')
    .height('100%')
    .padding({ top: 16, bottom: 12, left: 8, right: 8 })
  }

  @Builder
  EditSheet(s: ActiveSession, t: EditTarget) {
    Column({ space: 8 }) {
      Row({ space: 6 }) {
        Text('编辑 · 第 ' + (t.setIdx + 1) + ' 组')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text'))
          .layoutWeight(1)
        Text(s.exercises[t.exIdx].name)
          .fontSize(11)
          .fontColor($r('app.color.text_muted'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .width('100%')

      Row({ space: 4 }) {
        Text('重量')
          .fontSize(12)
          .fontColor($r('app.color.text_muted'))
          .width(56)
        Button('-')
          .width(36)
          .height(36)
          .fontSize(18)
          .fontColor($r('app.color.text'))
          .backgroundColor($r('app.color.surface_high'))
          .borderRadius(18)
          .onClick(() => {
            this.editWeight(-unitStepKg(this.settings.unit));
          })
        Text(weightNumberText(s.exercises[t.exIdx].sets[t.setIdx].w, this.settings.unit) + ' ' + this.settings.unit)
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text'))
          .textAlign(TextAlign.Center)
          .width(84)
        Button('+')
          .width(36)
          .height(36)
          .fontSize(18)
          .fontColor($r('app.color.text'))
          .backgroundColor($r('app.color.surface_high'))
          .borderRadius(18)
          .onClick(() => {
            this.editWeight(unitStepKg(this.settings.unit));
          })
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)

      Row({ space: 4 }) {
        Text('次数')
          .fontSize(12)
          .fontColor($r('app.color.text_muted'))
          .width(56)
        Button('-')
          .width(36)
          .height(36)
          .fontSize(18)
          .fontColor($r('app.color.text'))
          .backgroundColor($r('app.color.surface_high'))
          .borderRadius(18)
          .onClick(() => {
            this.editReps(-1);
          })
        Text('' + s.exercises[t.exIdx].sets[t.setIdx].r)
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text'))
          .textAlign(TextAlign.Center)
          .width(84)
        Button('+')
          .width(36)
          .height(36)
          .fontSize(18)
          .fontColor($r('app.color.text'))
          .backgroundColor($r('app.color.surface_high'))
          .borderRadius(18)
          .onClick(() => {
            this.editReps(1);
          })
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)

      Row({ space: 4 }) {
        Text('休息')
          .fontSize(12)
          .fontColor($r('app.color.text_muted'))
          .width(56)
        Button('-')
          .width(36)
          .height(36)
          .fontSize(18)
          .fontColor($r('app.color.text'))
          .backgroundColor($r('app.color.surface_high'))
          .borderRadius(18)
          .onClick(() => {
            this.editRest(-15);
          })
        Text(s.exercises[t.exIdx].sets[t.setIdx].rest + ' 秒')
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text'))
          .textAlign(TextAlign.Center)
          .width(84)
        Button('+')
          .width(36)
          .height(36)
          .fontSize(18)
          .fontColor($r('app.color.text'))
          .backgroundColor($r('app.color.surface_high'))
          .borderRadius(18)
          .onClick(() => {
            this.editRest(15);
          })
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)

      Row({ space: 8 }) {
        if (s.exercises[t.exIdx].sets.length > 1 && !s.exercises[t.exIdx].sets[t.setIdx].done) {
          Button('删除此组')
            .layoutWeight(1)
            .height(38)
            .fontSize(13)
            .fontColor($r('app.color.danger'))
            .backgroundColor($r('app.color.surface'))
            .borderRadius(19)
            .onClick(() => {
              this.removeSet(t.exIdx, t.setIdx);
            })
        }
        Button('完成')
          .layoutWeight(1)
          .height(38)
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.accent_text'))
          .backgroundColor($r('app.color.accent'))
          .borderRadius(19)
          .onClick(() => {
            this.closeEdit();
          })
      }
      .width('100%')
      .margin({ top: 2 })
    }
    .width('100%')
    .height('100%')
    .padding({ top: 24, bottom: 16, left: 12, right: 12 })
    .justifyContent(FlexAlign.Center)
  }

  // ---------------------------------------------------------------- summary

  @Builder
  SummaryScreen(rec: HistoryRecord) {
    Scroll() {
      Column({ space: 8 }) {
        SymbolGlyph($r('sys.symbol.star_fill'))
          .fontSize(34)
          .fontColor([$r('app.color.accent')])
          .margin({ top: 6 })
        Text('训练完成')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text'))
        Text(rec.name)
          .fontSize(12)
          .fontColor($r('app.color.text_muted'))

        Row() {
          this.StatCell('时长', formatDuration(rec.durationSec))
          this.StatCell('完成组数', '' + rec.totalSets)
        }
        .width('100%')
        .padding({ top: 8, bottom: 8 })
        .borderRadius(14)
        .backgroundColor($r('app.color.surface'))

        Row() {
          this.StatCell('总次数', '' + rec.totalReps)
          this.StatCell('总容量', volumeText(rec.volume, this.settings.unit))
        }
        .width('100%')
        .padding({ top: 8, bottom: 8 })
        .borderRadius(14)
        .backgroundColor($r('app.color.surface'))

        Button('回到首页')
          .width('100%')
          .height(44)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.accent_text'))
          .backgroundColor($r('app.color.accent'))
          .borderRadius(22)
          .onClick(() => {
            this.route = 'home';
          })
      }
      .width('100%')
      .padding({ top: 18, bottom: 16, left: 10, right: 10 })
    }
    .scrollBar(BarState.Off)
    .width('100%')
    .height('100%')
  }

  // ---------------------------------------------------------------- history

  @Builder
  HistoryScreen() {
    Column({ space: 8 }) {
      this.TopBar('训练记录', 'home')
      if (this.history.length === 0) {
        Column({ space: 6 }) {
          SymbolGlyph($r('sys.symbol.clock'))
            .fontSize(28)
            .fontColor([$r('app.color.text_muted')])
          Text('还没有训练记录')
            .fontSize(14)
            .fontColor($r('app.color.text_muted'))
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 8 }) {
          ForEach(this.history, (h: HistoryRecord) => {
            ListItem() {
              Column({ space: 3 }) {
                Text(h.name)
                  .fontSize(15)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text'))
                Text(formatDate(h.startedAt) + ' ' + formatTime(h.startedAt))
                  .fontSize(11)
                  .fontColor($r('app.color.text_muted'))
                Text(formatDuration(h.durationSec) + ' · ' + h.totalSets + ' 组 · ' +
                volumeText(h.volume, this.settings.unit))
                  .fontSize(11)
                  .fontColor($r('app.color.accent'))
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
              .padding({ top: 10, bottom: 10, left: 12, right: 12 })
              .borderRadius(14)
              .backgroundColor($r('app.color.surface'))
              .onClick(() => {
                this.historyDetail = h;
                this.route = 'historyDetail';
              })
            }
          }, (h: HistoryRecord) => h.wid)
        }
        .scrollBar(BarState.Off)
        .layoutWeight(1)
        .width('100%')
      }
    }
    .width('100%')
    .height('100%')
    .padding({ top: 18, bottom: 12, left: 8, right: 8 })
  }

  @Builder
  HistoryDetail(rec: HistoryRecord) {
    Column({ space: 8 }) {
      this.TopBar(rec.name, 'history')
      Scroll() {
        Column({ space: 8 }) {
          Text(formatDateFull(rec.startedAt))
            .fontSize(12)
            .fontColor($r('app.color.text_muted'))
            .width('100%')

          Row() {
            this.StatCell('时长', formatDuration(rec.durationSec))
            this.StatCell('组数', '' + rec.totalSets)
          }
          .width('100%')
          .padding({ top: 8, bottom: 8 })
          .borderRadius(14)
          .backgroundColor($r('app.color.surface'))

          Row() {
            this.StatCell('次数', '' + rec.totalReps)
            this.StatCell('容量', volumeText(rec.volume, this.settings.unit))
          }
          .width('100%')
          .padding({ top: 8, bottom: 8 })
          .borderRadius(14)
          .backgroundColor($r('app.color.surface'))

          ForEach(rec.exercises, (ex: SessionExercise, exIdx: number) => {
            Column({ space: 4 }) {
              Text(ex.name)
                .fontSize(13)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text'))
                .width('100%')
              ForEach(ex.sets, (st: SetRow, setIdx: number) => {
                Row() {
                  if (st.done) {
                    Row({ space: 4 }) {
                      SymbolGlyph($r('sys.symbol.checkmark'))
                        .fontSize(11)
                        .fontColor([$r('app.color.accent')])
                      Text(weightNumberText(st.w, this.settings.unit) + ' ' + this.settings.unit + ' × ' + st.r)
                        .fontSize(13)
                        .fontColor($r('app.color.text'))
                            }
                  } else {
                    Text('未完成')
                      .fontSize(12)
                      .fontColor($r('app.color.text_muted'))
                  }
                }
                .width('100%')
                .height(26)
              }, (st: SetRow, setIdx: number) => exIdx + '-' + st.sid + '-' + setIdx)
            }
            .width('100%')
            .padding({ top: 8, bottom: 8, left: 10, right: 10 })
            .borderRadius(14)
            .backgroundColor($r('app.color.surface'))
          }, (ex: SessionExercise, exIdx: number) => rec.wid + '-' + exIdx + '-' + ex.name)

          Button('删除这条记录')
            .width('100%')
            .height(40)
            .fontSize(13)
            .fontColor($r('app.color.danger'))
            .backgroundColor($r('app.color.surface'))
            .borderRadius(20)
            .onClick(() => {
              this.confirmDeleteHistory(rec.wid);
            })
        }
        .width('100%')
        .padding({ bottom: 10 })
      }
      .scrollBar(BarState.Off)
      .layoutWeight(1)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding({ top: 18, bottom: 12, left: 8, right: 8 })
  }

  // ---------------------------------------------------------------- library

  @Builder
  LibraryScreen() {
    Column({ space: 8 }) {
      this.TopBar('动作库', this.libraryFromSession ? 'session' : 'home')

      Scroll() {
        Row({ space: 6 }) {
          ForEach(GROUPS, (g: string) => {
            Text(g)
              .fontSize(12)
              .fontColor(this.libraryGroup === g ? $r('app.color.accent_text') : $r('app.color.text'))
              .backgroundColor(this.libraryGroup === g ? $r('app.color.accent') : $r('app.color.surface'))
              .padding({ left: 12, right: 12, top: 6, bottom: 6 })
              .borderRadius(14)
              .onClick(() => {
                this.libraryGroup = g;
              })
          }, (g: string) => g)
        }
        .padding({ left: 2, right: 2 })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')
      .height(36)

      List({ space: 6 }) {
        ForEach(this.filteredExercises(), (ex: ExerciseDef) => {
          ListItem() {
            Row({ space: 8 }) {
              Column({ space: 2 }) {
                Text(ex.name)
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor($r('app.color.text'))
                Text(ex.group + ' · ' + ex.equip)
                  .fontSize(11)
                  .fontColor($r('app.color.text_muted'))
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Button({ type: ButtonType.Circle }) {
                SymbolGlyph($r('sys.symbol.plus'))
                  .fontSize(14)
                  .fontColor([$r('app.color.accent_text')])
              }
              .width(32)
              .height(32)
              .backgroundColor($r('app.color.accent'))
              .onClick(() => {
                this.addExercise(ex.id);
              })
            }
            .width('100%')
            .padding({ top: 7, bottom: 7, left: 10, right: 10 })
            .borderRadius(12)
            .backgroundColor($r('app.color.surface'))
          }
        }, (ex: ExerciseDef) => ex.id + '-' + this.libraryGroup)
      }
      .scrollBar(BarState.Off)
      .layoutWeight(1)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding({ top: 18, bottom: 12, left: 8, right: 8 })
  }

  // ---------------------------------------------------------------- settings

  @Builder
  SettingRow(label: string, value: string, onTap: () => void) {
    Row() {
      Text(label)
        .fontSize(13)
        .fontColor($r('app.color.text'))
        .layoutWeight(1)
      Text(value)
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.accent'))
        .padding({ left: 8, top: 6, bottom: 6 })
    }
    .width('100%')
    .height(42)
    .padding({ left: 12, right: 12 })
    .borderRadius(12)
    .backgroundColor($r('app.color.surface'))
    .onClick(onTap)
  }

  @Builder
  SettingsScreen() {
    Column({ space: 8 }) {
      this.TopBar('设置', 'home')
      Scroll() {
        Column({ space: 6 }) {
          this.SettingRow('重量单位', this.settings.unit === 'kg' ? '公斤 kg' : '磅 lb', () => {
            this.cycleUnit();
          })

          Row() {
            Text('默认组间休息')
              .fontSize(13)
              .fontColor($r('app.color.text'))
              .layoutWeight(1)
            Button('-')
              .width(30)
              .height(30)
              .fontSize(16)
              .fontColor($r('app.color.text'))
              .backgroundColor($r('app.color.surface_high'))
              .borderRadius(15)
              .onClick(() => {
                this.changeRestSec(-15);
              })
            Text(this.settings.restSec + ' 秒')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.accent'))
              .width(48)
              .textAlign(TextAlign.Center)
            Button('+')
              .width(30)
              .height(30)
              .fontSize(16)
              .fontColor($r('app.color.text'))
              .backgroundColor($r('app.color.surface_high'))
              .borderRadius(15)
              .onClick(() => {
                this.changeRestSec(15);
              })
          }
          .width('100%')
          .height(46)
          .padding({ left: 12, right: 12 })
          .borderRadius(12)
          .backgroundColor($r('app.color.surface'))

          Row() {
            Text('完成一组时振动')
              .fontSize(13)
              .fontColor($r('app.color.text'))
              .layoutWeight(1)
            Toggle({ type: ToggleType.Switch, isOn: this.settings.vibrate })
              .onChange((isOn: boolean) => {
                this.setVibrate(isOn);
              })
          }
          .width('100%')
          .height(44)
          .padding({ left: 12, right: 10 })
          .borderRadius(12)
          .backgroundColor($r('app.color.surface'))

          Row() {
            Text('训练时屏幕常亮')
              .fontSize(13)
              .fontColor($r('app.color.text'))
              .layoutWeight(1)
            Toggle({ type: ToggleType.Switch, isOn: this.settings.keepAwake })
              .onChange((isOn: boolean) => {
                this.setKeepAwake(isOn);
              })
          }
          .width('100%')
          .height(44)
          .padding({ left: 12, right: 10 })
          .borderRadius(12)
          .backgroundColor($r('app.color.surface'))

          Button('清空所有记录')
            .width('100%')
            .height(40)
            .fontSize(13)
            .fontColor($r('app.color.danger'))
            .backgroundColor($r('app.color.surface'))
            .borderRadius(20)
            .onClick(() => {
              this.confirmClearAll();
            })

          Column({ space: 2 }) {
            Text('智练场 · 手表版')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text'))
            Text('版本 1.4.7（1）')
              .fontSize(11)
              .fontColor($r('app.color.text_muted'))
            Text('基于 openGym · AGPL-3.0')
              .fontSize(10)
              .fontColor($r('app.color.text_muted'))
          }
          .width('100%')
          .padding({ top: 8, bottom: 10 })
        }
        .width('100%')
      }
      .scrollBar(BarState.Off)
      .layoutWeight(1)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding({ top: 18, bottom: 12, left: 8, right: 8 })
  }

  // ---------------------------------------------------------------- root

  build() {
    Stack() {
      if (this.editingSet !== null && this.active !== null) {
        this.EditSheet(this.active as ActiveSession, this.editingSet as EditTarget)
      } else if (this.route === 'session' && this.active !== null) {
        this.SessionScreen(this.active as ActiveSession)
      } else if (this.route === 'summary' && this.lastFinished !== null) {
        this.SummaryScreen(this.lastFinished as HistoryRecord)
      } else if (this.route === 'routines') {
        this.RoutinesScreen()
      } else if (this.route === 'routineDetail' && findRoutine(this.selectedRoutineId) !== null) {
        this.RoutineDetail(findRoutine(this.selectedRoutineId) as Routine)
      } else if (this.route === 'history') {
        this.HistoryScreen()
      } else if (this.route === 'historyDetail' && this.historyDetail !== null) {
        this.HistoryDetail(this.historyDetail as HistoryRecord)
      } else if (this.route === 'library') {
        this.LibraryScreen()
      } else if (this.route === 'settings') {
        this.SettingsScreen()
      } else {
        this.HomeScreen()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.bg'))
  }
}
