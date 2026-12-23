# 智练场 · 华为手表版（openGym Watch for HarmonyOS）

openGym 的手机壳有 Apple Watch、Wear OS、Garmin 与 Zepp 四个手表端。本目录是**华为手表**
（HarmonyOS wearable）的原生 ArkTS / ArkUI 应用：沿用同一套训练模型与交互，面向圆形小屏，
只使用系统组件与系统 Symbol 图标。

- 应用名：**智练场**（与手机版一致）
- 包名：`ch.duartesantos.opengym.watch`
- 版本：**1.4.7 / versionCode 10001 / build 1**
- 设备类型：`wearable`（HarmonyOS 7 / API 26，DevEco Studio 26.0.0 Release）
- 源码入口：`entry/src/main/ets/pages/Index.ets`

---

## 一、与上游手表端的功能对照

| 能力 | 上游 Apple Watch / Wear OS / Garmin / Zepp | 华为手表版（本次） |
| --- | --- | --- |
| 训练计划 | 快照下发手机的计划 | 内置 4 套计划：全身入门 / 上肢推 / 拉背日 / 下肢力量；可查看每个动作的组数、次数、重量 |
| 开始训练 | 从计划开始或延续进行中的训练 | 从计划开始、自由训练、或从动作库直接添加动作开始 |
| 计划详情与动作预览 | 是 | 是（动作、组数 × 次数、参考重量） |
| 组完成打勾 | 是 | 点击右侧圆形勾选；完成后变暗并进入休息倒计时 |
| 休息倒计时 | 环形进度、+15 / -15 / Skip、下一组预览 | 原生 `Progress` 环形倒计时、±15 秒 / 跳过、下一组提示、到点振动 |
| 重量 / 次数 / 休息编辑 | 手表端可改 | 点击组行进入编辑：重量（kg 按 2.5 步进、lb 按 5 lb 步进）、次数 ±1、休息 ±15 秒 |
| 加组 / 删组 | 是 | 动作标题右侧「+组」加组；编辑页可删除未完成且非唯一的组 |
| 结束与总结 | 完成摘要 | 训练总结：时长、完成组数、总次数、总容量 |
| 历史记录 | 是 | 本地历史列表 + 详情（逐动作逐组），可删除单条 |
| 动作库 | 手机计划为主 | 33 个动作、8 个肌群/类型筛选，支持加入当前训练 |
| 单位 | kg / lb | 设置内切换 kg / lb（内部统一按 kg 存储，显示时换算） |
| 体重记录 / 每日状态 / 心率 / 肌肉分布 / 训练备注 | 上游有 | **本版未做**，见「未包含的能力」 |
| 震动反馈 | 是 | 完成一组、休息结束、开始/结束训练时振动（可在设置关闭） |
| 训练时常亮 | 是 | 设置内「训练时屏幕常亮」，调用 `window.setWindowKeepScreenOn` |

## 二、未包含的能力（如实说明）

1. **手机 ↔ 手表实时同步**：上游通过 Apple WatchConnectivity / Wear OS Data Layer 实现
   「快照（手机→手表）+ 事件队列（手表→手机）」，协议见上游 `docs/WATCH_SYNC.md`。
   华为手表的跨设备通道是 **Wear Engine Kit**，需要在 AppGallery Connect 创建应用、申请设备协同
   权限并配置签名后才能初始化，本机没有 AGC 凭据，因此本版**只做手表本地闭环**，不假装已同步。
   数据模型的字段（`wid / exId / entryIdx / sid / w / r / sec / at`）与上游协议同名，
   后续接入 Wear Engine 时可直接把 `ActiveSession` / outbox 事件映射到上游协议。
2. **心率、卡路里、华为运动健康写入**：需要 Health Service Kit 授权与真机验证，本版未接。
3. **多语言**：当前界面为简体中文；上游手表端为多语言，后续可迁移到 `resources` 多语言目录。
4. **体重记录、每日状态、训练备注、肌肉分布、心率区间**：上游手表端有，本版未实现。

## 三、目录结构

```
opengym-watch/
├── AppScope/                    # 应用级配置与分层图标（与手机版共享图标资源）
├── entry/src/main/
│   ├── ets/
│   │   ├── entryability/EntryAbility.ets   # 入口，加载 pages/Index
│   │   ├── common/Models.ets               # 数据模型、计时/单位/统计格式化（对齐同步协议字段）
│   │   ├── common/Catalog.ets              # 内置动作库（33 个动作）与 4 套计划
│   │   ├── common/Store.ets                # preferences 本地持久化（settings / active / history）
│   │   └── pages/Index.ets                 # 全部页面：首页/计划/详情/训练/休息/编辑/总结/历史/动作库/设置
│   ├── module.json5                        # deviceTypes: ["wearable"]；权限仅 VIBRATE
│   └── resources/                          # 字符串、颜色、图标资源
├── README.md
└── CHANGELOG.md
```

数据存储：`preferences`（`opengym_watch`）三个键——`settings`、`active`（进行中的训练，杀掉重开可恢复）、
`history`（已完成记录），均为 JSON 字符串；每次写入后 `flush`。

## 四、构建

```bash
cd opengym-watch
export JAVA_HOME=/Applications/DevEco-Studio.app/Contents/jbr/Contents/Home
export DEVECO_SDK_HOME=/Applications/DevEco-Studio.app/Contents/sdk
export PATH=/Applications/DevEco-Studio.app/Contents/tools/node/bin:$PATH
node hvigorw.js assembleHap --mode module -p product=default -p buildMode=debug --no-daemon
# 产物：entry/build/default/outputs/default/entry-default-unsigned.hap
```

本机构建产物：`openGym-HuaweiWatch-1.4.7-20261223-unsigned.hap`（约 333 KB，未签名）。

## 五、安装（未签名包不能直接安装）

包名以 `-unsigned` 结尾，**未签名，不能直接安装到真机**：

1. 用 DevEco Studio 26.0.0 Release 打开 `opengym-watch`（或命令行 `assembleHap` 前配置签名）；
2. 在 `build-profile.json5` 配置手表设备对应的签名证书与 Profile（需在 AppGallery Connect 添加手表设备类型）；
3. 重新 `assembleHap` 得到已签名 HAP；
4. 手表开启开发者模式与 USB 调试（或使用无线调试），`hdc install <signed.hap>`。

本仓库不附带任何签名证书与 AGC 配置。

## 六、已验证与未验证

- 已验证：DevEco hvigor 编译成功（34 个任务），生成 HAP；`module.json` 中 `deviceTypes=["wearable"]`、
  `bundleName=ch.duartesantos.opengym.watch`、版本 `1.4.7 / 10001 / 1`、权限仅 `ohos.permission.VIBRATE`。
- 未验证：真机/Previewer 上的布局与交互（无可用手表设备），尤其是圆形屏边距、振动与屏幕常亮行为。
  真机首次运行建议按[真机验证清单]逐项确认：首页 → 开始训练 → 计划 → 勾选一组（看休息环）→ 编辑组 →
  完成 → 总结 → 历史 → 动作库 → 设置。

## 七、版权

基于 openGym（AGPL-3.0-or-later）。品牌名「智练场」，版权、NOTICE 与源码归属保持不变。
