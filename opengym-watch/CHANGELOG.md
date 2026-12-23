# 智练场手表版版本记录

手表版版本线与手机鸿蒙版对齐到上游 `1.4.7`，`AppScope/app.json5` 是唯一版本来源；
`versionCode` 独立序列、每版 +1。

## 1.4.7 (2026-12-23)

- 新建华为手表（HarmonyOS wearable）原生 ArkTS 应用 `opengym-watch`，包名 `ch.duartesantos.opengym.watch`
- 参考上游 Apple Watch / Wear OS / Garmin / Zepp 手表端功能，实现手表本地闭环：
  首页（训练中卡片 / 开始训练 / 自由训练 / 历史 / 动作库 / 本周统计）、4 套内置训练计划与详情、
  训练中逐组打勾、环形休息倒计时（±15 秒 / 跳过 / 下一组预览 / 到点振动）、组编辑（重量 / 次数 / 休息）、
  加组 / 删组、训练总结（时长 / 组数 / 次数 / 容量）、历史列表与详情（可删除）、33 个动作库与肌群筛选、
  设置（kg/lb、默认休息、振动、屏幕常亮、清空记录）
- 数据模型字段对齐上游手机↔手表协议（wid / exId / entryIdx / sid / w / r / sec / at），本地用
  preferences 持久化 settings / active / history；手机↔手表实时同步（Wear Engine Kit）需 AGC 配置，未包含
- `versionCode` 10001、`buildVersion` 1；未签名 HAP 构建通过（34 任务），权限仅 `ohos.permission.VIBRATE`
