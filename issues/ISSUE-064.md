# ISSUE-064 平板/宽屏（四栏）专有缺陷——phase-77 真机验收

> **状态**：✅ 全部已修并真机验证（2026-09-27，Xiaomi Pad 7S Pro `25053RP5CC`，Android 16 / HyperOS）。
> **交付**：`pipoc|pipog-v1.1.2-arm64-release.apk`（versionCode 114，同签名 `450abf95…10b556`）。
> **背景**：phase-76（ISSUE-063）当轮只连了手机（OPPO 360dp），**四栏宽屏（≥1101dp）路径未连机**，
> 于是「只在平板/宽屏才渲染」的问题整批漏网——rail 版本位、引擎面板 296dp、菜单锚点都属于这一类。

## 复现条件

小米平板横屏 **1280×854dp**（`resolveDensity` → `PiDensity.wide`）：
rail 76 + 会话列 272 + 聊天（636dp）+ 引擎面板 296 = 四栏并置（`ui/panes.dart`）。
竖屏 854dp 走 `PiDensity.tablet`（rail + 单页），手机 360dp 走 `phone`（底部导航）——
后两档 phase-76 都验过，唯独 `wide` 没有。

## 缺陷与修复

| # | 真机症状 | 根因 | 修复 |
|---|----------|------|------|
| **T8** | rail 底部显示 **v1.1.0**，而 pubspec 已 1.1.1 | `main.dart` 的 `_version` 常量没跟着版本走；该版本位**只在 tablet/wide** 渲染（手机 `iconOnly` 无版本位） | 常量改 `v1.1.2` + 注释写明必须与 pubspec 同步 |
| **T2** | 聊天「更多」菜单弹到**窗口最右**、压在 296dp 引擎面板上，与按钮明显脱节 | `_showSessionMenu()` 用 `Overlay`（整窗）宽 − 8 + 硬编码 `y=56` 定位 | 按「更多」按钮的 `RenderBox` 锚定（button GlobalKey，菜单右缘对齐按钮右缘） |
| **T5** | 平板旋转（854↔1280）后**输入框内容丢失**（附件/`/` 回显/流式停止按钮同理） | slot 2 在 `ChatPage` ↔ `WideChatRow`（内含 ChatPage）之间换 widget 类型 → State 整棵重建 | 同一个 `GlobalKey` 挂在两处的 ChatPage 上，Flutter 搬移 State 而非重建 |
| **T1** | 引擎**面板** 296dp 的按钮把长回执塞进 label（`自检失败：<首行>` / `失败: $e`）→ RenderFlex overflow | `PiPrimaryButton` / `PiGhostButton` 的 label 在定宽 Row 里不可收缩 | label 包 `Flexible` + `maxLines:1` + 省略号 |
| **T10** | 一次自检失败后，界面长期显示「上次自检 N s ✓」（**假 ✓**） | 失败也写 `engine.lastSelfTestSec`，两个读方无条件拼 `✓`；该统计**只在平板/宽屏可见** | 只在成功时落盘 |
| **T3** | 四栏引擎面板里的工作区长路径被**静默裁切** | pane 的 `Text(maxLines: 2)` 没有 `overflow` | 加 `TextOverflow.ellipsis`（页面版本来就是对的） |
| **C1** | 装包对话框仍把 `npm:@foo/bar` 列为「合法写法」，实际 `spawn npm ENOENT` | phase-48 文案止损只删了 git 系列，npm 的实测判死（2026-09-23）在 phase-48 之后 | 对话框只列 `./local/path`，并注明 `npm:` 不可用（ISSUE-047） |

真机证据（`_scratch/`）：`t22.png`（修前菜单压住引擎面板）、`v2.png`（修后贴按钮）、
`v1.png`（rail `v1.1.2`）、`v3.png`（旋转后输入框文本仍在）。

## 顺带记录（如实留档，本期不改）

- **T6 重复 ViewModel**：wide 下 `IndexedStack` 同时挂 `EnginePage` + `EnginePane`、
  `SessionsPage` + `SessionsPane` → 两套 ViewModel / 两个 SessionBrowser，
  `get_session_stats`、`listSessions`、`EngineLog.tail` 各跑两遍。属架构问题（需共享 VM 或懒建栈子项），
  本期不动，记在此处备查。
- **T4 / T9 规格偏差**：规格 §5 要求触控目标 ≥48dp，实测 `PiChip` 25dp、`PiTextAction` ~20dp、
  按钮 30–34dp 未达标；`PiMetrics.wideColumn` / `msgGap` / `codeSize` 等为死字段。
  属观感与规范项，未拍板不改。
- 四栏在**恰好 1101dp** 时聊天列只剩 457dp（固定列 644dp + rail 76）——这是规格 §5 的既定设计，
  本机 1280dp 下为 636dp；**不是缺陷**，但窄平板横屏的观感值得后续留意。

## 验收闸门

- `dart analyze`：No issues found（strict-casts/inference/raw-types 全开）。
- `tools/run-logic-tests.ps1`：**18/18 通过**，退出码 0。
- `dart run tools/check-engine-libs.dart`：22 个 ELF 自洽。
- 真机：v1.1.2 双 flavor 同签名覆盖安装（数据/凭证保留），四栏 + 竖屏逐页无裁切；
  旋转保状态、菜单锚点、rail 版本号三项修复均已真机复验。
