# ISSUE-064 平板/宽屏（四栏）专有缺陷——phase-77 真机验收

> **状态**：✅ 全部已修并真机验证（2026-09-27，Xiaomi Pad 7S Pro `25053RP5CC`，Android 16 / HyperOS）。
> **交付**：`pipoc|pipog-v1.1.2-arm64-release.apk`（versionCode 114，同签名 `450abf95…10b556`）。
> **背景**：phase-76（ISSUE-063）当轮只连了手机（OPPO 360dp），**四栏宽屏（≥1101dp）路径未连机**，
> 于是「只在平板/宽屏才渲染」的问题整批漏网——rail 版本位、引擎面板 296dp、菜单锚点都属于这一类。
> **手机 360dp 复验**：2026-09-28 phase-81（v1.1.5/117）在 OPPO PMA110 上复验 T2/T5/T1（+C1 文案），
> 并抓到同族新缺陷 ISSUE-067（旋转丢引擎页回执）——见文末「手机侧 360dp 复验」段。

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

## 手机侧 360dp 复验（phase-81，2026-09-28，OPPO PMA110，v1.1.5/117）

phase-77 这批修复改的是共享代码，phase-81 在 360dp 手机上逐条复验（证据 `_scratch/ph/`）：

| 项 | 手机侧结论 |
|---|---|
| **T2**「更多」菜单锚定按钮 | **PASS**：竖/横各点一次——菜单文本包围盒**右缘 − 按钮右缘 = 0px**（竖、横都是 0.0dp），菜单右缘 − 窗口右缘 = −56px（竖）/ −64px（横），与旧实现「overlay 宽 − 8dp」的 −32px 明显不同（`ph13_portrait_menu.*`、`ph14_landscape_menu.*`） |
| **T5** 旋转丢输入状态 | **PASS（文本口径）**：键入 `M3-KEEP-12345` → 竖→横→竖 三次回读**严格相等**（`ph19/ph20/ph21_m3_*`）。**注意**：手机竖/横都命中 `phone\|phoneLandscape`，slot 2 的 widget 类型不变，GlobalKey 在手机上是无操作；真正生效的是「输入内容不随重建丢」这一层。**带附件 chip 的变体未做**（无证据） |
| **T1** 按钮长回执 overflow 防抖 | **PASS（几何 + logcat）**：360dp 竖屏走 narrow 分支，按钮整行堆叠（`连通性自检` 1192px，`停止引擎`/`强制重启` 各 580px 同行）；横屏 792dp 三按钮同行两两不交叠、最右 3004 < 屏宽 3168；全程 logcat grep `overflowed\|RenderFlex\|OVERFLOW` **命中 0 条**（M4 当次 12028 行 / 收尾 9635 行，`ph56`、`ph99`） |
| **T10** 自检失败不落盘 | 手机侧**只做了读侧**（成功自检 → 重启 App 仍在 → 修 ISSUE-067 后跨旋转保留）；**失败路径未在手机复现**（制造失败需断网/坏 key，成本高）→ 手机侧记为未验证 |
| T8 rail 版本号 / T3 面板长路径 / T6 重复 VM | 手机**永远不会渲染 `wide`**（`_EnginePaneState`、`PiRail(version:)` 都只在 tablet/wide），**不经手机验证** |
| C1 装包对话框 `npm:` 文案如实化 | 手机设置页 M7 复验：对话框文案完整、target 原样回显、可取消（详见 `ISSUE-066.md`） |

- 同族新缺陷：手机旋转后引擎页「上次自检」回执丢失且转回不恢复 → **ISSUE-067**（v1.1.5/117 已修复并复验）。
- 顺带观察（与 phase-77 平板的 1/3 次未恢复不同）：**手机端装包后首次启动自动拉起引擎 2/2 次都成功**
  （装 v1.1.4 后首启 + 显式 `am force-stop` 重开），未复现该观察项（`ph46_engine_after_autorecover.*`）。

## 验收闸门



- `dart analyze`：No issues found（strict-casts/inference/raw-types 全开）。
- `tools/run-logic-tests.ps1`：**18/18 通过**，退出码 0。
- `dart run tools/check-engine-libs.dart`：22 个 ELF 自洽。
- 真机：v1.1.2 双 flavor 同签名覆盖安装（数据/凭证保留），四栏 + 竖屏逐页无裁切；
  旋转保状态、菜单锚点、rail 版本号三项修复均已真机复验。
- phase-81（2026-09-28）手机 360dp 复验轮的三项闸门同口径通过：
  `_scratch/ph/ph60_dart_analyze.txt` / `ph62_logic_tests.txt` / `ph63_engine_libs.txt`。
