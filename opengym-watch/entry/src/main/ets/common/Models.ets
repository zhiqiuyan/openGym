/*
 * Data model for the watch app. Field names mirror the upstream phone↔watch sync protocol
 * (wid, exId, entryIdx, setIdx, sid, w, r, sec, at) so a future Wear Engine adapter can carry
 * the same objects without translation. Storage is local to the watch for now.
 */

export interface ExerciseDef {
  id: string;
  name: string;
  group: string;
  equip: string;
}

export interface RoutineExercise {
  exId: string;
  sets: number;
  w: number;
  r: number;
  rest: number;
}

export interface Routine {
  id: string;
  name: string;
  desc: string;
  exercises: RoutineExercise[];
}

export interface SetRow {
  sid: string;
  w: number;
  r: number;
  rest: number;
  done: boolean;
  doneAt: number;
}

export interface SessionExercise {
  exId: string;
  name: string;
  entryIdx: number;
  sets: SetRow[];
}

export interface ActiveSession {
  wid: string;
  name: string;
  routineId: string;
  startedAt: number;
  exercises: SessionExercise[];
  restEnd: number;
  restTotal: number;
  restLabel: string;
}

export interface HistoryRecord {
  wid: string;
  name: string;
  startedAt: number;
  endedAt: number;
  durationSec: number;
  totalSets: number;
  totalReps: number;
  volume: number;
  exercises: SessionExercise[];
}

export interface Settings {
  unit: string;
  restSec: number;
  vibrate: boolean;
  keepAwake: boolean;
}

export function defaultSettings(): Settings {
  return {
    unit: 'kg',
    restSec: 90,
    vibrate: true,
    keepAwake: true
  };
}

export function pad2(n: number): string {
  const v: number = Math.floor(n);
  return v < 10 ? '0' + v : '' + v;
}

/** Elapsed time as mm:ss, or h:mm:ss past an hour. */
export function formatClock(ms: number): string {
  const total: number = Math.max(0, Math.floor(ms / 1000));
  const h: number = Math.floor(total / 3600);
  const m: number = Math.floor((total % 3600) / 60);
  const s: number = total % 60;
  return h > 0 ? h + ':' + pad2(m) + ':' + pad2(s) : pad2(m) + ':' + pad2(s);
}

/** A duration in seconds as "X 分 Y 秒" / "Y 秒" / "X 小时 Y 分". */
export function formatDuration(sec: number): string {
  const total: number = Math.max(0, Math.floor(sec));
  if (total < 60) {
    return total + ' 秒';
  }
  const m: number = Math.floor(total / 60);
  if (m < 60) {
    const s: number = total % 60;
    return s === 0 ? m + ' 分钟' : m + ' 分 ' + s + ' 秒';
  }
  const h: number = Math.floor(m / 60);
  const rm: number = m % 60;
  return rm === 0 ? h + ' 小时' : h + ' 小时 ' + rm + ' 分';
}

const WEEKDAYS: string[] = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];

export function formatDate(ts: number): string {
  const d: Date = new Date(ts);
  return (d.getMonth() + 1) + '月' + d.getDate() + '日 ' + WEEKDAYS[d.getDay()];
}

export function formatDateFull(ts: number): string {
  const d: Date = new Date(ts);
  return d.getFullYear() + '年' + (d.getMonth() + 1) + '月' + d.getDate() + '日 ' +
    WEEKDAYS[d.getDay()] + ' ' + pad2(d.getHours()) + ':' + pad2(d.getMinutes());
}

export function formatTime(ts: number): string {
  const d: Date = new Date(ts);
  return pad2(d.getHours()) + ':' + pad2(d.getMinutes());
}

/** Weight in kg rendered in the user's unit; null/0 stays a bare 0. */
export function weightText(kg: number, unit: string): string {
  if (unit === 'lb') {
    const lb: number = kg * 2.20462;
    return (Math.round(lb * 10) / 10) + ' lb';
  }
  const v: number = Math.round(kg * 10) / 10;
  return v + ' kg';
}

export function weightNumberText(kg: number, unit: string): string {
  if (unit === 'lb') {
    return '' + (Math.round(kg * 2.20462 * 10) / 10);
  }
  return '' + (Math.round(kg * 10) / 10);
}

export function unitStepKg(unit: string): number {
  return unit === 'lb' ? 5 / 2.20462 : 2.5;
}

export function volumeText(kg: number, unit: string): string {
  const v: number = unit === 'lb' ? kg * 2.20462 : kg;
  return Math.round(v) + (unit === 'lb' ? ' lb' : ' kg');
}

export function newId(prefix: string): string {
  const r: number = Math.floor(Math.random() * 1679616);
  const tail: string = r.toString(36);
  return prefix + '-' + Date.now().toString(36) + '-' + tail;
}

export function makeSet(w: number, r: number, rest: number): SetRow {
  return { sid: newId('w'), w: w, r: r, rest: rest, done: false, doneAt: 0 };
}

export function cloneSession(src: ActiveSession): ActiveSession {
  return JSON.parse(JSON.stringify(src)) as ActiveSession;
}

export function doneSetCount(exercises: SessionExercise[]): number {
  let n: number = 0;
  for (const ex of exercises) {
    for (const st of ex.sets) {
      if (st.done) {
        n++;
      }
    }
  }
  return n;
}

export function allSetCount(exercises: SessionExercise[]): number {
  let n: number = 0;
  for (const ex of exercises) {
    n += ex.sets.length;
  }
  return n;
}

export function sessionVolume(exercises: SessionExercise[]): number {
  let v: number = 0;
  for (const ex of exercises) {
    for (const st of ex.sets) {
      if (st.done) {
        v += st.w * st.r;
      }
    }
  }
  return v;
}

/** The first set still open, with where it lives; null when everything is ticked. */
export interface NextSet {
  exIdx: number;
  setIdx: number;
  exName: string;
  w: number;
  r: number;
  setNumber: number;
  setCount: number;
}

export function nextOpenSet(exercises: SessionExercise[]): NextSet | null {
  for (let i = 0; i < exercises.length; i++) {
    const ex: SessionExercise = exercises[i];
    for (let j = 0; j < ex.sets.length; j++) {
      if (!ex.sets[j].done) {
        return {
          exIdx: i,
          setIdx: j,
          exName: ex.name,
          w: ex.sets[j].w,
          r: ex.sets[j].r,
          setNumber: j + 1,
          setCount: ex.sets.length
        };
      }
    }
  }
  return null;
}
