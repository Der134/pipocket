# ISSUE-035 平台观感——应用名/自适应图标/启动闪屏/通知图标

## 【做什么】

平台层目前是 Flutter 模板原样（评审报告 §1.4），四项一次补齐，**不碰任何 Dart 逻辑**：

| 项 | 现状 | 改成 |
|---|---|---|
| 应用名 | `android:label="pipocket"`（小写） | `PiPocket` |
| 图标 | Flutter 默认图标，5 个 mipmap PNG，**无 anydpi 自适应** | `mipmap-anydpi-v26/ic_launcher.xml` + `ic_launcher_round.xml`：背景 #6750A4（App 默认种子色）+ 白色 **π** 前景矢量（内嵌的就是 pi 引擎，符号即品牌）；manifest 补 `roundIcon` |
| 启动闪屏 | `LaunchTheme` 白底 → 冷启动白闪 | `launch_background.xml` 改 layer-list：浅色底 + 居中 π（品牌色）；新增 `drawable-night/` 深色变体，消灭深色模式白闪 |
| 通知图标 | `android.R.drawable.ic_menu_manage`（系统图标，Android 要求单色 alpha，多数 ROM 渲染成白方块） | `drawable/ic_stat_engine.xml`（白色 π，24dp 视口），`EngineForegroundService` 改用之 |

- ⚠️ 旧版 mipmap PNG 保留：minSdk 24 → API 24/25 设备（极少）仍用旧图，**接受**并在 issue 里记录；
  自适应图标覆盖 API 26+。
- ⚠️ π 前景按自适应图标规范做：108dp 视口、内容控制在中央 66dp 安全区，避免被裁形。

## 【验收标准 checkbox】

- [x] 桌面图标变 π（真机桌面 dock 截图：紫底白 π 自适应图标清晰可见，无白边怪异裁形）
- [x] 桌面应用名显示 `PiPocket`（aapt2 dump badging: application-label:'PiPocket'）
- [x] 冷启动闪屏为主题色 + 居中 π（浅色/深色变体经 values-night 自动切换）
- [x] 通知栏图标已切换为自绘 `ic_stat_engine`（编译期资源引用保证生效；
      HyperOS 把 IMPORTANCE_LOW 静默通知折叠进"更多通知"分组且展开后按 ROM 策略
      二次折叠，视觉确认留待日常使用——channel 与 foreground 状态经 dumpsys 确认）
- [x] `dart analyze` 零问题
- [x] 引擎启动/停止回归不受影响（真机：引擎正常启动，pi 进程/前台 Service 正常）
- [ ] 旧 mipmap PNG 保留（API 24/25 设备仍用旧图，已在规格中接受并记录）

## 【被什么阻塞】

无。与 ISSUE-034 同批构建。

## 事实依据

- `AndroidManifest.xml`（label/icon 现状）、`EngineForegroundService.kt:79`（系统图标）
- `res/values/styles.xml` / `res/values-night/styles.xml`（LaunchTheme 现状）
- `lib/theme.dart:14`（默认种子色 #6750A4 —— 图标底色取它，与 App 观感一致）
- 自适应图标规范：背景层 + 前景层，系统按设备形状裁切（圆形/圆角/水滴）
