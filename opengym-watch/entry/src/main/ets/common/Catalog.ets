/*
 * The watch's bundled exercise catalogue and starter routines. Exercises use the openGym
 * catalogue's four-character ids where they correspond to a real movement, keeping exIds
 * compatible with the phone side.
 */

import { ExerciseDef, Routine } from './Models';

export const GROUP_ALL: string = '全部';

export const GROUPS: string[] = ['全部', '胸', '背', '肩', '腿', '手臂', '核心', '全身'];

export const EXERCISES: ExerciseDef[] = [
  { id: '0001', name: '杠铃卧推', group: '胸', equip: '杠铃' },
  { id: '0003', name: '哑铃卧推', group: '胸', equip: '哑铃' },
  { id: '0005', name: '上斜哑铃卧推', group: '胸', equip: '哑铃' },
  { id: '0011', name: '俯卧撑', group: '胸', equip: '自重' },
  { id: '0013', name: '双杠臂屈伸', group: '胸', equip: '自重' },
  { id: '0021', name: '引体向上', group: '背', equip: '自重' },
  { id: '0023', name: '杠铃划船', group: '背', equip: '杠铃' },
  { id: '0025', name: '哑铃单臂划船', group: '背', equip: '哑铃' },
  { id: '0027', name: '高位下拉', group: '背', equip: '器械' },
  { id: '0029', name: '坐姿划船', group: '背', equip: '器械' },
  { id: '0031', name: '站姿推举', group: '肩', equip: '杠铃' },
  { id: '0033', name: '哑铃侧平举', group: '肩', equip: '哑铃' },
  { id: '0035', name: '阿诺德推举', group: '肩', equip: '哑铃' },
  { id: '0037', name: '面拉', group: '肩', equip: '绳索' },
  { id: '0041', name: '杠铃深蹲', group: '腿', equip: '杠铃' },
  { id: '0043', name: '高脚杯深蹲', group: '腿', equip: '哑铃' },
  { id: '0045', name: '罗马尼亚硬拉', group: '腿', equip: '杠铃' },
  { id: '0047', name: '保加利亚分腿蹲', group: '腿', equip: '哑铃' },
  { id: '0049', name: '腿举', group: '腿', equip: '器械' },
  { id: '0051', name: '站姿提踵', group: '腿', equip: '自重' },
  { id: '0053', name: '臀推', group: '腿', equip: '杠铃' },
  { id: '0061', name: '杠铃弯举', group: '手臂', equip: '杠铃' },
  { id: '0063', name: '哑铃弯举', group: '手臂', equip: '哑铃' },
  { id: '0065', name: '绳索下压', group: '手臂', equip: '绳索' },
  { id: '0067', name: '窄距卧推', group: '手臂', equip: '杠铃' },
  { id: '0071', name: '卷腹', group: '核心', equip: '自重' },
  { id: '0073', name: '悬垂举腿', group: '核心', equip: '自重' },
  { id: '0075', name: '俄罗斯转体', group: '核心', equip: '自重' },
  { id: '0077', name: '死虫', group: '核心', equip: '自重' },
  { id: '0081', name: '壶铃摆荡', group: '全身', equip: '壶铃' },
  { id: '0083', name: '波比跳', group: '全身', equip: '自重' },
  { id: '0085', name: '划船机', group: '全身', equip: '有氧' },
  { id: '0087', name: '跑步机', group: '全身', equip: '有氧' }
];

export function findExercise(id: string): ExerciseDef | null {
  for (const ex of EXERCISES) {
    if (ex.id === id) {
      return ex;
    }
  }
  return null;
}

export function exerciseName(id: string): string {
  const ex: ExerciseDef | null = findExercise(id);
  return ex ? ex.name : '动作 ' + id;
}

export const ROUTINES: Routine[] = [
  {
    id: 'r-full-body',
    name: '全身入门',
    desc: '四个基础动作，一次练到全身',
    exercises: [
      { exId: '0041', sets: 3, w: 40, r: 8, rest: 90 },
      { exId: '0003', sets: 3, w: 16, r: 8, rest: 90 },
      { exId: '0029', sets: 3, w: 35, r: 10, rest: 75 },
      { exId: '0071', sets: 3, w: 0, r: 12, rest: 60 }
    ]
  },
  {
    id: 'r-push',
    name: '上肢推',
    desc: '胸、肩、三头一起推',
    exercises: [
      { exId: '0001', sets: 4, w: 50, r: 6, rest: 120 },
      { exId: '0005', sets: 3, w: 18, r: 8, rest: 90 },
      { exId: '0031', sets: 3, w: 30, r: 8, rest: 90 },
      { exId: '0065', sets: 3, w: 20, r: 10, rest: 60 }
    ]
  },
  {
    id: 'r-pull',
    name: '拉背日',
    desc: '背部和二头，把背练宽',
    exercises: [
      { exId: '0021', sets: 4, w: 0, r: 6, rest: 120 },
      { exId: '0023', sets: 3, w: 45, r: 8, rest: 90 },
      { exId: '0027', sets: 3, w: 45, r: 10, rest: 75 },
      { exId: '0063', sets: 3, w: 12, r: 10, rest: 60 }
    ]
  },
  {
    id: 'r-legs',
    name: '下肢力量',
    desc: '深蹲、硬拉与单腿，稳扎稳打',
    exercises: [
      { exId: '0041', sets: 4, w: 60, r: 6, rest: 120 },
      { exId: '0045', sets: 3, w: 50, r: 8, rest: 90 },
      { exId: '0047', sets: 3, w: 12, r: 10, rest: 75 },
      { exId: '0051', sets: 3, w: 0, r: 15, rest: 60 }
    ]
  }
];

export function findRoutine(id: string): Routine | null {
  for (const rt of ROUTINES) {
    if (rt.id === id) {
      return rt;
    }
  }
  return null;
}

/** Total working sets in a routine. */
export function routineSets(rt: Routine): number {
  let n: number = 0;
  for (const ex of rt.exercises) {
    n += ex.sets;
  }
  return n;
}

/** Routine lines as a short text, one per exercise. */
export function routineSummary(rt: Routine): string {
  return rt.exercises.length + ' 个动作 · ' + routineSets(rt) + ' 组';
}
