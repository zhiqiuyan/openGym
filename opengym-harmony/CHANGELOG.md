# 鸿蒙版版本记录

版本号从 1.4.5 起与上游 openGym 的 `versionName` 对齐（此前 1.0.0–1.3.0 为独立版本线）。
`AppScope/app.json5` 是唯一来源：`versionName` 显示给用户并与上游同步，`versionCode` 沿用鸿蒙版
自有序列、每版 +1（覆盖安装要求严格递增，故不与 Android 的 versionCode 共用数字），
`buildVersion` 每版 +1。

每次发版：`node tools/bump-version.mjs <patch|minor|major> --note "..."` → `node tools/sync-web.mjs`
→ `assembleHap` → 新建 tag `harmony-v<版本>` 与独立 Release（**不要覆盖已有 Release 的附件**）。
Release 附件名带版本号，另附 `.sha256` 与 `SHA256SUMS`。`/releases/latest` 始终指向最新版，
应用内「检查更新」与仓库 README 都用这个地址，发新版无需改代码。

## 1.4.7 (2026-12-16)

- r5：降低圣诞老人飞行频次——间隔由 90 秒改为 10 分钟（`FLIGHT_GAP_MS`），首次出现前的等待由 6–10 秒改为 20–24 秒（`FLIGHT_PAUSE_MS`），并把上次出现时间记入 `localStorage`，重启应用后同样受间隔约束；传感器授权弹窗改为**仅首次安装后出现一次**——去掉按 `versionCode` 重置的逻辑（`SensorGate` 改存终身 `asked` 标记，兼容 r3/r4 的旧 `askedVersion` 键，升级不再重复弹窗），首次弹窗期间的并发请求排队共用同一答案；`versionCode` 10015 → 10016、`buildVersion` 16 → 17（versionName 仍为 1.4.7）
- r4：修复「新功能」弹窗英文——`locales/zh.js` 与 `locales/zh-TW.js` 缺少 v1.4.7 更新说明 5 条译文（其余语言包在上游均已翻译），首次启动时的「1.4.7 新功能」弹窗中 5 行内容显示为英文；已补齐简繁中文译文。`versionCode` 10014 → 10015、`buildVersion` 15 → 16（versionName 仍为 1.4.7）
- r3：修复系统/启动器显示的应用名称为「openGym」的问题——`AppScope/resources/base/element/string.json` 的 `app_name` 改为「智练场」（此前只有 entry 模块字符串是「智练场」，应用级资源覆盖了它）；`versionCode` 10013 → 10014、`buildVersion` 14 → 15（versionName 仍为 1.4.7）
- r2：版本号升至 `1.4.7`，`versionCode` 10012 → 10013、`buildVersion` 13 → 14
- 同步上游 v1.4.7 前端功能：新增 `LazyView` 懒加载视图、`MeasurementsCard` 测量卡片、RTL 首屏方向处理，`lib/` 下 8 个模块迁移为 TypeScript，语言包、动作数据与组件更新；鸿蒙定制全部保留（首页「智练场」、DeepSeek 教练卡、鸿蒙 Symbol 图标、顶栏渐变、主题随系统、个人信息/徽章、华为运动健康、蓝牙体重秤、圣诞主题）
- r2 修复「个人信息」打不开：合并时 `views/settings-pages.js` 取了上游版，丢失 `PAGES.profile` 路由项与 `pageVisible('profile')` 鸿蒙门控，`/settings/profile` 被重定向回设置首页；已补回 profile / Apple Health / Health Connect 门控、集成页华为健康与称重搜索词、关于页更新检查与徽章搜索条目，并保留上游 v1.4.7 新增页面
- r2 恢复被上游覆盖的鸿蒙定制：圣诞彩灯透明 SVG 灯泡、全六角雪花、去除顶部色带光晕（r16/r17）与训练页灯串三段贝塞尔下垂曲线（r18）
- r1 为 1.4.6/10012 过渡包且个人信息入口不可用，已作废；当前交付 r2

## 1.4.6 (2026-12-07)

- 版本号与上游 v1.4.6 对齐；`versionCode` 10007 → 10008、`buildVersion` 8 → 9（鸿蒙自有序列，严格递增）
- r15：修复首次启动英文文案——传感器授权弹窗改为中文，25 个语言包补齐 v1.4.6 更新说明译文；`versionCode` 10008 → 10009、`buildVersion` 9 → 10（versionName 仍为 1.4.6）
- r16：重绘顶部圣诞彩灯——灯泡改为金属灯座（双纹）+ 圆润玻璃泡 + 双高光 + 柔和光晕，仍然只有灯泡/光晕/线、无背景；移除 `data-xm-tint` 顶部莓红/暖金渐变（原本正好在彩灯条后面形成一条色带），只保留底部两角氛围色；`versionCode` 10009 → 10010、`buildVersion` 10 → 11（versionName 仍为 1.4.6），新增静态契约测试锁定该表现
- r17：背景飘雪里原本只有 1/3 是六角雪花 SVG，其余 2/3 是 CSS 实心圆点——现全部改为六角雪花 SVG（同一形状、不同大小），移除圆点样式与 `xm-star` 区分类；状态栏 HDS 渐变模糊的遮罩与色调由「0–44% 平台 + 44–100% 渐变」「到 70% 截断」改为纯线性 0%→100% 全程衰减，消除标题区一整块实模糊的硬边；`versionCode` 10010 → 10011、`buildVersion` 11 → 12（versionName 仍为 1.4.6），两项均加静态契约测试锁定
- r18：训练页顶部彩灯原本用 CSS `::before` 画一条 1px 直线、灯泡按 2/4px 交替排布，与其他界面的下垂灯串不一致——现改用同款三段贝塞尔下垂曲线（缩小版 viewBox 300×10、三段 `Q` 控制点），9 颗灯泡按曲线悬挂，直线伪元素移除；`versionCode` 10011 → 10012、`buildVersion` 12 → 13（versionName 仍为 1.4.6），加运行时与静态契约测试锁定
- 同步上游 v1.4.6 四项功能：圣诞日历、摇一摇雪花、全局自定义热身梯度、首页卡片拖拽排序
- 摇一摇按官网《使用运动和方向传感器监测设备状态》接入：Web 侧标准 `DeviceMotionEvent`，原生侧 `ohos.permission.ACCELEROMETER` + `onPermissionRequest` 用户授权，只授予传感器，摄像头/麦克风一律拒绝
- 修复状态栏渐变模糊：上游 1.4.6 带入的固定磨砂层（`body::before`，z-index 30）盖住 HDS 渐变层（`.top-blur`，z-index 8），把 0 → 64vp 的过渡压成一道硬边；鸿蒙构建现在只由渐变层接管顶部区域，另加静态契约测试锁定该层级关系
- 保留实况窗与桌面卡片已删除的决策；r14 包内无相关代码与资源

## 1.4.5 (2026-11-18)

- 版本号从本版起对齐上游 openGym（此前鸿蒙版用独立版本线 1.0.0–1.3.0）
- 同步上游 v1.4.5 全部功能：循环训练（Circuit/AMRAP/EMOM/Tabata）、分享卡片、语音提示、每日问卷/日志、进度照片对比、计划导入导出（实况窗为上游功能，鸿蒙版未落地，见下）
- 补齐蓝牙体重秤 Scale 插件的 Web 端 shim，两端插件表对齐
- 个人信息页新增「徽章」区：右侧直接显示已固定的徽章（未固定时显示已得数量），点开可固定最多 3 枚；此前只有「统计 → 连续周 → 等级」一处入口，且没有训练记录时根本不绘制，等于找不到
- 个人信息页「体重」数值后不再带右箭头，与身高、出生年等字段的排版一致（点按仍进「集成」）
- 顶部渐变模糊（HDS 标题栏效果）：页面上滑时状态栏下方的内容渐次虚化并沉入背景，静止时无效果、滚动 64vp 达到满值，与 `HdsNavigation` 的 `titleBar.scrollEffectOpts`（`GRADIENT_BLUR`，`blurEffectiveStartOffset 0` / `blurEffectiveEndOffset 64`）同一条曲线；原生壳是一个 Web 组件，滚动发生在其内部，故由页面侧 `components/TopBlur.jsx` 实现
- 包体瘦身：清掉历次构建遗留的哈希命名 chunk，HAP 由 284 MB 降至 246 MB（动作媒体 13109 个文件未动）
- 桌面卡片（Form Kit）：r8 曾以 `WorkoutCardFormAbility` / `WidgetBridge` 接入 2×2 本周热力图。2026-11-20 用户拍板删除：原生 Form 扩展、卡片页面、快照存储与 Web shim 已全部移除；上游 `lib/widgets.js` / `widget-logger.js` 是 iOS/Android 共用代码（鸿蒙平台本就返回 null），保持不变
- 实况窗（Live View Kit）：r8 曾以 `LiveActivityPlugin` 接入 `WORKOUT` 场景，前置条件是 AGC 开通 Live View Kit 并申请 WORKOUT 场景权限。2026-11-20 用户拍板删除：未开通权限时该能力恒为降级态，不产生用户价值。原生插件 / 注册 / Web shim / Kit 白名单已全部移除；上游 `lib/live-activity.js` 是本版训练状态快照的公共代码（在鸿蒙平台本就返回 null），保持不变；桌面卡片亦于同日按用户决定删除

## 1.2.0 (2026-11-13)

- 集成蓝牙体重秤：扫描并连接真实蓝牙秤直读体重（小米/云麦/体知/香山/三诺等广播型协议），同时保留手动填写；集成页「本机」新增「蓝牙体重秤」入口，含中文文案与浅色/深色适配

## 1.1.1 (2026-11-09)

- 完整原生编译：`HealthConnectPlugin.ets` 按本机 Health Service Kit 声明重写并编入 `ets/modules.abc`，取代 1.1.0 的 rawfile 重打包版
- 个人信息：入口置顶替代「这部手机」，支持昵称与头像；「华为运动健康」「记录称重」移入一级菜单「集成」；基本信息改为三级标题弹窗输入
- UI 一致性：基本信息与派生指标统一标准 Row 尺寸、小图标与文字边距；二级菜单卡片配色与一级菜单统一（`var(--surface)`）
- 应用图标：分层图标主体由占画布 38.7% 等比放大至 61.8%（官方《应用图标》V17「图形网格」方向）
- 工程：`opengym-harmony/` 原生工程源码纳入仓库，附 `.gitignore` 与 `local.properties.example`；README 增加复现构建章节
- 文档：更正 Health Kit 接入前置条件（AGC scopes / client_id / 公钥指纹 / HUAWEI ID 授权）与 HAP 打包说明

## 1.1.0 (2026-11-06)

- 新增个人信息管理（身高/体重/BMI/健康体重范围/基础代谢率，鸿蒙 7.0 风格）
- 华为运动健康改为本机 Health Service Kit 直连：替代 Android 的 Health Connect 云中转方案，直接本地读写体重/身高/心率/步数/睡眠/训练记录；原生 `HealthConnectPlugin` 已写入工程，需 DevEco 完整重编译后随 HAP 生效（页面侧复用上游 `health-sync` 管线，无需平台分支）
- 主页左上角标题 `openGym` → 「开放健身房」

## 1.0.2 (2026-11-06)

- 同步上游 DuarteSantos8/openGym main 8fb98b16（305 个提交，v1.4.4 线），保留鸿蒙版中文包、DeepSeek/自定义模型、关于页与浅色二级页修复；繁体指令/描述补齐为全量

## 1.0.1 (2026-11-06)

- 修复 AI 教练 API key 无法持久化（SecureStorage 位置参数与原生载荷双向转换）；建立版本迭代机制，检查更新指向 /releases/latest

## 1.0.0 (2026-11-05)

首个鸿蒙版发行。独立版本线 `1.0.0`（versionCode 10000），自有更新通道，不读取上游 Android APK
的发布源。包含全量简体中文动作指导与动作描述、AI 教练 DeepSeek 提供商与自定义模型输入、
重设计的「关于与更新」页（版权与许可）、浅色模式二级菜单卡片融入背景的修复。

已知问题：安全存储的鸿蒙转发层只传一个参数，AI 教练的 API key 无法写入设备，聊天时报
`no API key configured for <provider>`。该问题在 1.0.1 修复；1.0.0 的 Release 附件后来被
同名热修复包覆盖，因此不再作为可安装的基线，请直接使用 1.0.1 及之后的版本。
