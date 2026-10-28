# PiPocket 验收记录（PRD §8）

> 逐条 PASS/FAIL。真机：Xiaomi Pad 7S Pro（25053RP5CC，Android 16 / SDK 36，serial 02888C1205441540）
> 与 OPPO PMA110（3B1647011PA00000，Android 16 / ColorOS，360dp 手机）。
> 更新日期：**2026-10-28**（表头条目）；**正文章节实到 §63 / phase-157（v1.2.49 / 238，2026-10-11）**；
> 当前交付版本 **v1.4.4 / 253**（2026-10-28，平板已装；手机仍 v1.4.3 / 252）。
> 已更正（2026-10-28）：原表头为「更新日期 2026-09-29，同步到 phase-86，交付版本 v1.1.10 / 122」——
> 该值停留在 **v1.1.10 双 APK 时代**，正文却已写到 §63/phase-157，属表头与正文自相矛盾（LESSONS L16/L31）。
> 以版本口径看工作区根 [CHANGELOG.md](../../CHANGELOG.md)，以验收口径看本文件正文。
> **本轮（phase-86）四件事**：① **ISSUE-069（横屏键盘遮左 rail）修复真机 PASS**（手机，**观测版本 v1.1.9/121**：IME 态 rail 四项与 IME 矩形交集全为 0px；修复前基线 会话/聊天/设置 各被覆盖 176px = 44dp。本版 v1.1.10 只装了平板 —— `ui/nav.dart` 在 1.1.9→1.1.10 之间未改动，故结论对本版同样成立）；
> ② **ISSUE-075（引擎运行中单击会话行静默 no-op）修复真机 PASS**（平板：同会话点击 → toast「已是当前会话」；草稿会话下点历史会话行 → **切换真的成功**并出新 toast）；
> ③ **O8（内置 npm 11.19.0）真机端到端 PASS**（平板：`pi install npm:is-number` / `pi list` / `pi remove` 退出码均 0；原 `spawn npm ENOENT` 已消除）；
> ④ **ISSUE-061 诊断面真机 PASS**（诊断版一次真实 compact 落盘 `[diag →] … type=compact` / `[diag ←] … compaction_start`、`compaction_end`、`type=response elapsedMs=10`）——**但 stall 与跨供应商对照仍「不可判定」**（大会话复现未做，见 §6 O12）。
> 历史同步档位（保留）：**phase-84（平板）+ phase-83（手机）**（平板 phase-84：ISSUE-067 判别面被证伪并重定位 + F1/F2 修复与真机复验；手机 phase-82/83：图片附件模型描述 PASS、工作区 `/sdcard/Documents` PASS、App 版本位上屏 PASS）。
> ——以下为 **phase-81** 手机侧复验的档位说明（历史记录，保留）：
> M1 顶栏 / M2 菜单锚点 / M3 旋转保留输入 / M4 overflow+logcat / M5 扩展上屏 ISSUE-065 / M6 A4 计数
> ISSUE-066 / M7 O10 装包回显 / M8 bash-node O2·D5 / M10 全页体检 16 档 0 越界 / M11 PiPoG 深色抽查。
> ⚠️ **档位口径**：M1~M4/M6~M8/M10/M11 含竖屏 360dp 证据；**M5 手机卡 phase-81 实拍为横屏 792dp，
> 竖屏 360dp 已由 phase-83 D6 补拍**（长文案夹具加长后省略号逐字触发；原「夹具文案太短」只说明省略号需加长夹具才出现）。
> **D8 更正**——`kimi-k2.6` 就在 `get_available_models` 里（32 项全 `opencode-go/*`，picker 单屏 7 行、
> 它是第 13 行），ISSUE-063:87-88 的「不在列表 / 切不回」是可见性假象；手机档新缺陷
> **ISSUE-067 旋转丢引擎页回执**已修并复验；交付 **v1.1.5 / 117**）。
> **手机侧增量（phase-82 / phase-83，2026-09-28）**：**图片附件模型描述 PASS**（phase-82：探针图
> `PLUTO-9173` + `PiPocket O5 probe`，后者只存在于图像像素 ⇒ 排除文件名污染；phase-83 D5 附件 chip 旋转变体亦 PASS）；
> **工作区 `/sdcard/Documents` PASS**（phase-83 D1：模型 bash `pwd` 字面 = `/storage/emulated/0/Documents` + 切回双证）；
> **App 自身版本位上屏 PASS**（phase-83 B11，v1.1.6/118；该改动已在 **v1.1.7/119** 合并）。
> 另：手机侧 compact 已实测（phase-83 D3/B9：**两个供应商均无回执**，见 §2 与 §6 O12）；
> 新登记 **O13 = ISSUE-068**（默认模型被 opencode-go 网关下架）、**O14 = ISSUE-069**（横屏键盘覆盖左 rail，待拍板）。
> 本文件只记**验收结论**；逐 phase 的过程叙述与真机验收明细在 `docs/progress.md`。

## 1. 主线闸门（B1 纯本机架构，ISSUE-017~021）

| # | 验收项 | 结果 | 证据 |
|---|--------|------|------|
| ISSUE-017 A | ARM64 node 在真机跑通 | ✅ PASS | 闸门实测（phase-04） |
| ISSUE-017 B | pi 0.85.1 RPC 模式真机跑通 | ✅ PASS | 同上 |
| ISSUE-017 C | App 沙盒内 exec node 成功 | ✅ PASS | phase-05 |
| **ISSUE-017 D** | **长时间稳定性** | ⚠️ **部分验证 → 已关闭（2026-09-23，phase-49）** | O3 首轮实测抓到真问题：ColorOS 切后台 26 秒 `o-stop` 杀进程（前台 Service 无效）→ ISSUE-050 三层加固 + 加白后后台存活 ≈30min、force-stop 自动恢复 PASS；**分场景长测（息屏/断网）用户拍板跳过**。见 §6 O3 |
| ISSUE-018 | 引擎资产入 APK + 首启落盘 + 通信实测 | ✅ PASS | phase-08；后续 ISSUE-032 加了 `assetVersion` 版本判定，**时点值 = 5（pi 0.87.1）**；**当前资产 = 12（pi 1.3.0，v1.4.4 / 253）** |

> 已更正（2026-10-20 二次）：原「当前资产 = **10**（pi 1.1.0，v1.3.0 / 240）」→「**12**（pi 1.3.0，v1.4.1 / 250；11 = v1.4.0）」→「**12**（pi 1.3.0，v1.4.2 / 251）」→「**12**（pi 1.3.0，v1.4.3 / 252）」→ 现「**12**（pi 1.3.0，v1.4.4 / 253）」。（依据：`app/assets/engine/engine_manifest.json:1`；`app/pubspec.yaml:19` = `version: 1.4.4+253`；`releases/VERSIONS-v1.4.4.md` §1）
> 已更正（2026-10-11）：原「当前资产 = **5**（pi 0.87.1）」→「**当前资产 = 10**（pi 1.1.0）」（5 = phase-61~85 期间的历史时点值；本文件 `:101` 记的 5→6 亦为历史）。（依据：`app/assets/engine/engine_manifest.json:1`；根仓 CHANGELOG.md:15-29；`releases/VERSIONS-v1.3.0.md:16,28`）
| ISSUE-019 | 引擎服务化 + 聊天页 E2E（流式/统计/停止） | ✅ PASS | phase-09 |
| ISSUE-020 | key 录入 → 写私有目录 auth.json + 供应商状态 | ✅ PASS | phase-09/10；供应商目录已扩到 **38 家**（phase-13 + ISSUE-024 补 moonshotai；phase-81 复核 `app/lib/providers.dart` 共 38 条 `ProviderSpec`） |
| ISSUE-021 | 内置 bash 工具链工具调用闭环 | ⚠️ **结论修正：见 ISSUE-044** | phase-10 当时判 PASS **是误判**——`libiconv.so` 错命名使 bash 一直链接失败，且工具卡实时输出从不上屏，两个 bug 互相掩盖。phase-44 真机修复并 E2E 复验（工具卡显示真实 `bash-link-fixed-99`），另加 `tools/check-engine-libs.dart` 守护 |

## 2. 页面验收（PRD §2）

| 页面 | 验收项 | 结果 | 备注 |
|------|--------|------|------|
| P1 引擎页 | 引擎状态卡 / key 一次性录入（不回显）/ 工作目录选择 | ✅ PASS | 远程桥接已移除（B1 拍板）；工作目录经 `switch_session` 实现（cwd 无法由 RPC 直设） |
| P1 引擎页 | 状态文案随引擎启停如实翻转 | ✅ PASS | phase-45（ISSUE-045）平板真机双向复验 |
| P1 引擎页 | 扩展加载可见性 + 扩展 `setTitle/setStatus/setWidget` 上屏 | ✅ **PASS（2026-09-28 phase-79 平板 + phase-81 手机横屏 792dp + phase-83 手机竖屏 360dp）** | 平板（phase-79）：登记 `fixtures/uidemo2.ts` → 重启引擎 → `/uidemo2`（零 token）→ 卡片实拍「标题：TITLE-MARKER-7788 / 状态 uidemo2：K1-状态-已写入 / W1-line-1 / W1-line-2」；跨 Tab 可达 + 取消路径 + 停引擎清空落点均 PASS。**手机（phase-81，v1.1.5/117，横屏 792dp 实拍）**：同一夹具在手机引擎页复拍四行逐行命中，`set_editor_text` 命中 `EDITOR-MARKER-8899`、notify 三色各一张（`_scratch/ph/ph31`/`ph32`/`ph33`）。✅ **竖屏 360dp 已补实拍（phase-83 D6）**：长文案夹具 `ph3long.ts` → `/uidemo2`（零 token）→ 360dp 竖屏引擎卡四行**均单行、以 `…` 收尾、无溢出**（截图判据 `_scratch/ph3/d6_34_engine_card.png`；卡片宽 1328px ≤ 1440px；`adb logcat -d` 13024 行 `overflowed|RenderFlex` **0 命中**）。原先「夹具文案太短、省略号未触发」只说明**省略号需夹具加长后才出现**，不构成未验证。**顺带修掉 v2 重写丢失的上屏回显**（v1.1.0~v1.1.2 只落 bridge 不上屏，issue 正文曾记「上屏成立」）→ `ISSUE-065.md`。**未验证**：手机侧清除语义/停引擎清空落点（只有平板证据） |
| P2 会话列表 | 真数据列表 / 继续 / 新建 / 搜索 | ✅ PASS | 搜索为 phase-36（ISSUE-040） |
| P2 会话列表 | 删除 / 重命名 / 导出 HTML / 克隆 / 分叉 | ✅ PASS | phase-16（ISSUE-012）全量实现（`session_manager.dart`）；**fork 在线回归已 PASS**（§6 O4，phase-64）；手机端长按菜单 + 导出 HTML 回执 phase-76 复验 PASS |
| P3 聊天页 | 流式渲染 / 发送 / 停止 / 模型与思考双 chip / 用量费用条 | ✅ PASS | phase-09/10，打字机与平滑跟随由 phase-30（ISSUE-025）补强；顶栏长模型名重排（ISSUE-063）后手机竖/横屏 phase-76 复验 PASS，**phase-81 手机 360dp 再用 43 字符模型名复验 M1 PASS**（竖屏 chip 240dp 内省略、与思考 chip 间距 7.0dp；横屏 chip 收 863px 不重叠） |
| P3 聊天页 | 工具调用折叠卡显示实时输出 | ✅ PASS | **phase-44 才是真 PASS**（见 §1 ISSUE-021 修正）；按 `toolCallId` 精确回填 |
| P3 聊天页 | steer/followUp 询问、立即压缩、长按分叉 | ✅ PASS（compact 收益不可证） | 在线回归 phase-64 PASS（§6 O4）；**手机端 steer 弹窗/投递 phase-76 复验 PASS**（并修掉 v2 发送入口丢失，ISSUE-063）；compact 回执具体数字与上下文占位为 phase-66（ISSUE-060），**压缩收益不可证**见 §6 O11。**⚠️ 手机端 compact 已实测（phase-83 D3/B9）**：`opencode-go/deepseek-v4.1-flash` **12m46s 无回执**（`$0.11→$0.14`）、**deepseek 官方 `deepseek-v4-pro` 6m50s 无回执**（`$0.11→$0.28`）⇒ 两个供应商均**无回执**且都先扣费，见 §6 O12 |
| P3 聊天页 | 附件：文本内联 + 图片 base64 + PDF/Office 明确拒绝 | ✅ **全通道 PASS（三面均有真机证据；手机侧文本/图片/附件 chip 旋转三面均已实测）** | phase-35（ISSUE-028）真机端到端 PASS；**手机 SAF → 文本内联 → 模型 phase-76 复验 PASS**；**图片的模型描述 phase-78 平板实测 PASS**（小米平板：SAF 选 1200×800 探针图 → chip `vision_probe.png · 32KB` → `deepseek-v4-flash-vision-exp` 正确报出「蓝三角（左上）/ 黄方块（居中）/ 红圆（右下）」与逐字母 `V-I-S-I-O-N-9-1-9-7`；见 §6 O5）。**手机侧图片附件已实测 PASS（phase-82）**：探针图 1200×600 含 `PLUTO-9173` + `PiPocket O5 probe` → SAF → chip `probe_PLUTO-9173.png · 14KB` → 模型 `opencode-go/deepseek-v4-flash-vision-exp` **两条文字逐字命中**；反混淆：`PiPocket O5 probe` 只存在于图像像素（文件名 / 输入框文本 / 全仓 grep 均 0 命中）⇒ 排除照抄文件名。**附件 chip 旋转变体 phase-83 D5 亦 PASS**（夹具 `ph3-note.txt · 60 B`，竖→横→竖三档 chip 与草稿文本全程保留、无裁切；未发送）。⚠️ 附带：chip 的删除 `×` **存在且已接线**（`chat_page.dart:1299` 注释、`:1379` `Icon(Icons.close, size: 13)`），但仅 **13px、无语义标签**，实测 tap / 长按 / 点右缘均未命中 ⇒ 属**已记录未拍板的 `<48dp` 触控目标偏差**（`ISSUE-064` T4/T9），**不是缺功能**。**2026-09-29 phase-85 补充（O5 更正）**：手机侧换视觉模型 `opencode-go/deepseek-v4-flash-vision-exp` 复测 **PASS**（逐字母 `Z-Q-7-MARBLE-4419` + 三图形颜色/位置/朝向全对，摘要见 §6 O5）。⚠️ **次要文案问题（已登记 `ISSUE-028`）**：在**文本模型**下 App 仍写「（附件：图片 xxx，已作为视觉输入）」且**不提示该模型不支持图片** ⇒ 用户可能误判为"图已送达但模型装看不见"；这是**文案/交互提示**问题，**不是通道缺陷** |
| P3 聊天页 | 本地命令 `/cd /pwd /ws /help` | ✅ PASS | phase-28（ISSUE-029 阶段 2） |
| P3 聊天页 | 复制最后回复 / 连通性自检 | ✅ PASS | phase-35（ISSUE-037/039），自检 0.9s 回复 OK |
| P4 设置页 | PRD §5 全部 42 项映射（12 分组，无空白项） | ✅ PASS | phase-15（ISSUE-013）+ `engine_args.json` 启动参数机制，真机验证 |
| P4 设置页 | 扩展与技能安装面板文案如实 | ✅ **PASS（2026-09-27 phase-77 修复；phase-81 手机 360dp 复验）** | 2026-09-23 实测：`pi install ./local/path` → `Installed`（退出码 0）；`pi install npm:lodash` → **`spawn npm ENOENT`**（退出码 1）。phase-77（ISSUE-064 C1）起对话框**只列 `./local/path`**、并注明 `npm:` 不可用。**手机 360dp（phase-81）**：装包确认框文案完整、target 原样回显、可取消（M7，`_scratch/ph/ph35`）。**未验证**：手机侧未做「helper 中不再出现 `npm:@foo/bar`」的逐字断言。~~要让 `npm:` 真可用仍需按 §6 O8 接入~~ → ✅ **已更新（2026-09-29 phase-86，v1.1.10/122）**：O8 落地后 **`npm:` 已可用**（真机 PASS，见 §5 `npm:` 行与 §6 O8），装包输入框 helper 现为「可用写法：npm:<包名>（走 App 内置 npm，需先安装引擎资产）」（`app/lib/settings_page.dart:414-415`，代码级核对）；phase-77 当时注明「npm: 不可用」是正确口径，保留为历史 |
| 「关于」 | 版权说明 / 真实 pi 版本 | ✅ PASS | 设置页内联卡（`settings_page.dart`），版本号经内嵌 node 实探；PRD 原列的独立 P5 由该卡承载 |
| 全平台 | 窄屏 <700dp 自适应（底部 NavigationBar） | ✅ PASS | phase-42（ISSUE-042）OPPO 360dp 四页真机无裁切；宽屏 NavigationRail 平板 PASS；phase-76（ISSUE-063）顶栏重排后手机竖/横屏 + PiPoG 复验无重叠（v1.1.1）；**phase-81（v1.1.5）手机 360dp 全页体检 16 档位（竖 8 + 横 8）越界 = 0**，`/` 命令条无裁切 |
| 全平台 | **平板四栏宽屏（≥1101dp）** | ✅ **PASS（2026-09-27 phase-77，ISSUE-064）** | 小米平板横屏 1280dp：rail 76 + 会话 272 + 聊天 636 + 引擎面板 296 四栏并置，逐页无裁切/重叠；长模型名 chip 省略不推挤、统计条保留「上次自检」、设置数值行不碰撞；**双 flavor（PiPoC/PiPoG）均复验**。该路径是 phase-76 唯一未连机项，本轮补齐。**手机 360dp 侧（phase-81）**：手机永不渲染 `wide`（`_EnginePaneState`/rail 版本位不可达），故四栏本体不变；但共享代码里手机能命中的 **T2 菜单锚点 / T5 旋转保留输入 / T1 按钮 overflow** 三项已逐条复验 PASS，并抓到同族新缺陷 **ISSUE-067**（旋转丢引擎页回执，已修） |

## 3. 工程质量

| 项 | 结果 | 证据 |
|----|------|------|
| `dart analyze` 零错误零警告（含 strict-casts/inference/raw-types） | ✅ **2026-09-28 phase-81 复验 PASS**；**phase-84 合并态再复验 PASS** | 本机 Flutter SDK `F:\flutter-sdk`（Dart 3.13.4）执行 → `No issues found!`（`_scratch/ph/ph60_dart_analyze.txt`）。**平板侧 phase-84（合并态含两会话改动）**：Lead 独立复跑 `dart analyze` → exit 0（`_scratch/tb81/backlog.md:14`） |
| 纯逻辑测试全绿 | ✅ **2026-09-28 phase-81 复验 PASS**；**phase-84 合并态 19/19 PASS** | `tools/run-logic-tests.ps1` → **19/19 全部通过**，退出码 0（phase-81 手机侧为 18/18，`_scratch/ph/ph62_logic_tests.txt`；**13→19 的新增用例来自 F2 错误映射修复**：新文件 `app/test/logic/friendly_error_test.dart` + `app/test/logic/error_attribution_test.dart` 扩写；平板侧合并态复跑见 `_scratch/tb81/backlog.md:14`） |
| 平板/宽屏专有缺陷 | ✅ **已修（2026-09-27 phase-77，ISSUE-064）** | 6 修 + 1 文案：rail 版本号陈旧（v1.1.0→v1.1.2，版本位只在 tablet/wide 渲染）、聊天「更多」菜单按整窗定位压住引擎面板、平板旋转丢 ChatPage 状态（附件/流式/输入）、引擎面板按钮长回执 RenderFlex overflow、自检失败仍落盘造成假「上次自检 ✓」、面板长路径静默裁切、装包对话框仍列已死的 `npm:`。**手机 360dp 复验（phase-81）**：可命中的 T2/T1/T5 三项 PASS（见 §2 四栏行），不可命中的项不经手机验证。**phase-84 平板侧新增同族缺陷 F1**：失败自检被 SP 旧成功回执覆盖（v1.1.5 真机复现 → v1.1.6/118 三档复验 PASS），见 `ISSUE-070` |
| 手机端专有缺陷（旋转跨密度重建） | ✅ **已修（2026-09-28 phase-81，ISSUE-067）** | 旋转后引擎页「上次自检」回执丢失、转回不恢复：`_loadReceipt()` 只给全局 `ValueNotifier` 赋值，而 `ValueNotifier` **赋同一个值不通知** → 重建出的新 VM 拿不到回执；修法 4 行（补 `_onReceipt()`），v1.1.5/117 竖→横→竖三档复验 PASS（`_scratch/ph/ph80/ph81/ph82_fixcheck_*`）。**phase-84 平板侧复验 + 判别面重定位**：平板 `tablet`↔`wide` 是同构 `Row`（`main.dart:157-172`）⇒ `_EnginePageState` **不重建**，故「三档回执都在」属**平凡通过**；平板旋转里唯一新建的引擎 VM 是 wide 右列 `EnginePane`（`ui/engine_page.dart:980-981`），其回执在（`_scratch/tb81/evidence/r6_chat_wide_v115.xml` 面板区 x≥2498）⇒ phase-81 补丁在平板上确实生效（代码级证明 `_scratch/tb81/static/static-issue067.md`）。同族的**读侧反向覆盖**另立 `ISSUE-070` |
| 错误映射（缺凭证/模型下架/网络类） | ✅ **代码已修 + 19/19 单测；真机分项** | F2b 缺 key 大小写无关（**真机不可验证**：设备 3 家凭证齐全，构造缺 key 需删用户凭证）、F2c `410/下架` 落兜底（**真机未命中该分支**）、F2d 网络类 hero 与气泡文案不一致（**task-15 真机 PASS**：断网自检 hero = `自检失败：网络不可达或超时 → …（原始错误：Connection error.）`，气泡未回归）、F2d-2 `unknown model` 预防性措辞（**真机无对应场景**，task-10 出厂默认模型场景不报错）→ `ISSUE-071` |
| 引擎资产守护 | ✅ **2026-09-28 phase-81 复验 PASS** | `dart run tools/check-engine-libs.dart` → 扫描 22 个 ELF，文件名/SONAME/DT_NEEDED 自洽（`_scratch/ph/ph63_engine_libs.txt`） |
| EngineService 去 God Object | ✅ PASS | phase-11 拆出 SessionManager / SettingsManager |
| 前台 Service 保活（切后台不中断引擎） | ✅ PASS（真机回归） | specialUse 静默通知 channel=`pipocket_engine_channel`；返回键退后台 pi 存活已在两 ROM 复验（phase-29/ISSUE-030） |
| 后台保活（OEM 省电策略） | ⚠️ 需用户加白（App 引导） | ColorOS 未加白时切后台 26 秒被系统 `o-stop`（前台 Service 无效）；phase-49（ISSUE-050）加白后后台存活 ≈30min、`am force-stop` 后重开 App 自动恢复引擎 PASS |
| 崩溃自愈（指数退避 1/2/4s，上限 3 次） | ✅ **真机 PASS（2026-09-28 phase-84，私有 debug 验证包）** | release 仍无 `run-as`（不可直接验）；本轮用私有副本 `com.pipocket.pipoc.tbverify`（debug，仅私有副本改 `applicationIdSuffix`，**未进仓库**）以 `run-as … kill -9 <pi pid>` 实测：`已自愈 1 次` → `2 次` → 第 3 次后 `引擎异常（已自愈 3 次）`（**上限 honored**），SIGKILL 记为 `异常退出 code=-9`，手动停止后 25s 内未自动重启（`_userStopped` 守卫）；`restart_policy` 纯函数 10 断言兜底仍在（ISSUE-031/041；证据 `_scratch/tb81/evidence3/TASK8_REPORT.md` §1） |
| 诊断包 key 脱敏 | ✅ PASS（**口径限定，见 F4**） | phase-33（ISSUE-034）三层脱敏，真机包内 grep 不到 key 原文。⚠️ **F4 口径澄清（2026-09-29 phase-86，用户拍板）**：本行 PASS **只指「导出脱敏 / 泄漏扫描 0」**，**不是**「错误行落盘」；ISSUE-034 里「错误行落盘」的验收口径已**收窄为「引擎 start/exit + `[ext-ui]` 事件落盘且导出脱敏」**，**prompt 级错误行落盘实测未达成**，另立新项跟踪（`ISSUE-073` 第一部分，见 §5 与 §6 O16） |
| **已交付 APK 与 HEAD 一致性** | ⚠️ **对账停在 2026-09-23（见说明）** | 当时对账 PASS：APK mtime 09-22 20:24 早于 phase-48 commit 20:59，反查产物 `libapp.so` 内含 phase-48 文案、`assetVersion=3`。**该行已过期**：当前交付 v1.1.5/117 + `assetVersion 5`，**v1.1.0~v1.1.5 五轮都没有重做「APK ↔ HEAD mtime」对账**；phase-81 只做了 `apksigner verify`（同签名 `450abf95…10b556`）+ `install -r` 后 `dumpsys package` 版本确认 + 产物 sha256 落库 → 记为方法学缺口（见 `progress.md` phase-81「已知文档漂移」）。**部分偿还（2026-09-28 phase-84 平板侧静态审计）**：已对 v1.1.5 双 flavor 补做 phase-48 那套「APK ↔ HEAD mtime 反查」——APK mtime 14:07/14:08 晚于最新源码 13:51，`app/lib` 中晚于 APK 的文件数 = **0**，HEAD commit 15:54 晚于 APK（方向正常）；并新增 **D4：设备实装 `base.apk` 与仓库产物 sha256 逐字节相同**（双 flavor）（`_scratch/tb81/static/static-artifacts.md`、`_scratch/tb81/evidence/D4_installed_vs_repo_sha256.txt`、`_scratch/tb81/summary.md` §4）。**仍未偿还**：v1.1.6/118 存在多套不同产物（见 §6 O1），v1.1.7/119 交付后须再对账一次 |
| README / docs/install.md | ✅ PASS | phase-13/16 收尾 |

## 4. 构建与安装记录

| 时间 | 动作 | 结果 |
|------|------|------|
| 09-20 03:46 | debug APK（phase-10 后） | ✅ 147.7MB，已装真机 |
| 09-20 14:38 | release APK v1.0.0（phase-12，签名） | ✅ apksigner 验签（SHA-256 `450abf95…10b556`），zipalign 通过 |
| 09-22（phase-42/44/45） | release 覆盖安装重打 | ✅ 54.8~55.0MB，同签名，凭证保留；OPPO + 小米平板双 ROM PASS |
| 09-22 20:24 | release APK（phase-48 交付版，已被 09-23 21:07 取代） | ✅ `releases/pipocket-v1.0.0-arm64-release.apk` 57,488,882 B；`.gitignore` 排除不入库 |
| 09-23 | APK ↔ HEAD 对账 | ✅ 见 §3 末行：已含 phase-48，**未重打**（phase-46 只删测试，phase-47/48 的文案改动已在包内） |
| 09-23 21:07 | release APK（phase-49 / ISSUE-050 重打） | ✅ 57,491,314 B；源文件 mtime 20:56~20:58 < 构建时间，无未入包改动；21:08 同签名覆盖安装 OPPO（凭证保留）；`assetVersion` 仍为 3，无需重装资产 |
| 09-24 00:06 | release APK（phase-50 / ISSUE-051 桥） | ✅ 57,493,030 B；新增 `TermuxBridgeReceiver` + FileProvider + RUN_COMMAND/REQUEST_INSTALL_PACKAGES 权限（aapt2 校验在包内）；小米平板覆盖安装（凭证/会话保留），已用于端到端验收 |
| 09-25 04:00/05:40 | release APK（v1.0.5 / 105，phase-65+66） | ✅ `releases/pipocket-v1.0.5-arm64-release.apk` 58,586,182 B；同签名 SHA-256 `450abf95…0b556`、zipalign/`apksigner` 通过、arm64-v8a；小米平板覆盖安装（凭证/默认模型/会话保留），用于 A/B/C/D 四项真机验收与 compact 复测 |
| 09-25 11:02 | release APK（v1.0.6 / 106，phase-67+68） | ✅ `releases/pipocket-v1.0.6-arm64-release.apk` 58,585,838 B；同签名、`apksigner` 通过；含 compact `success` 判定修复 + 设置页 HTTP 空闲超时。**真机已验证**（11:12 覆盖安装）：设置行渲染 + 选 30 秒后 `settings.json` 实测 `httpIdleTimeoutMs: 30000`；compact 对阈值内小会话正确回「会话太小，无需压缩（未调用模型）」（不再假回执） |
| 09-26 | **双风格重构**（phase-72~74） | ✅ 交付物改为**两个 App**：`com.pipocket.pipoc`（PiPoC）/ `com.pipocket.pipog`（PiPoG），单包 `com.pipocket.pipocket` 不再交付（同名覆盖升级不成立、数据不迁移） |
| 09-27 12:34 | release APK（v1.1.1 / 113，phase-76） | ✅ `releases/pipoc|pipog-v1.1.1-arm64-release.apk`（70,352,673 / 70,340,897 B）；同签名 `450abf95…10b556`；手机（OPPO）全页体检 + 三项 E2E PASS；**平板四栏当轮未连机**（phase-77 补齐） |
| 09-27 22:2x | release APK（v1.1.2 / 114，phase-77+78） | ✅ `releases/pipoc|pipog-v1.1.2-arm64-release.apk`（70,352,809 / 70,340,993 B）；`aapt2` 校验 `com.pipocket.pipoc|pipog` / 1.1.2 / 114 / minSdk 24 / targetSdk 36；`apksigner` 证书 SHA-256 `450abf95…10b556`；小米平板同签名覆盖安装（凭证/会话保留）后完成**四栏宽屏 + 竖屏全页 + 双 flavor + 核心链路**验收（含 ISSUE-064 六项修复真机复验） |
| 09-28 00:3x | release APK（v1.1.3 / 115，phase-79） | ✅ `releases/pipoc|pipog-v1.1.3-arm64-release.apk`；同签名、`aapt2` 校验包名/版本；含 **ISSUE-056 上屏回显修复**（v2 回归）+ 四栏面板徽章口径修正；平板同签名覆盖安装后逐项复验（扩展标题/状态/widget 上屏、取消路径、停引擎清空、跨 Tab 可达） |
| 09-28 01:2x | release APK（v1.1.4 / 116，phase-80） | ✅ `releases/pipoc|pipog-v1.1.4-arm64-release.apk`；同签名、`aapt2` 校验 `com.pipocket.pipoc|pipog` / 1.1.4 / 116；含 **A4 计数刷新**、**O10 装包目标回显**、**O2/D5 bash 可用 node**；平板真机复验：`pi remove/install` 后计数行在页面内 0↔1、确认框回显目标、bash 工具 `node -v` → `v26.4.0` |
| 09-28 14:1x | release APK（v1.1.5 / 117，phase-81；**已被 v1.1.10 / 122 取代**） | ✅ `releases/pipoc-v1.1.5-arm64-release.apk`（70,355,989 B，sha256 `F799C745…A1A49`）/ `pipog-v1.1.5-arm64-release.apk`（70,343,989 B，sha256 `85656A85…81EA`）；同签名 `450abf95…10b556`（与 v1.1.4/v1.1.1 一致）；含 **ISSUE-067 旋转丢引擎页回执修复**。手机 OPPO PMA110（360×792dp）同签名覆盖安装 113→116→117 全部 `install -r`（未 uninstall / 未 pm clear），会话 4 条与 `opencode-go` 凭证保留。⚠️ 构建必须先钉 `JAVA_HOME=C:\Program Files\Java\jdk-22`——PATH 上的 JDK 27 会打断 Gradle `jlink`，两个 flavor 构建全失败（与 `progress.md:592-594/700-704` 同源） |
| 09-29（phase-86 内） | release APK（v1.1.9 / 121，**中间产物，未交付**） | ⚠️ **从未交付**：只在测试机装过，产物已删除、**未入库**（`releases/` 内无 v1.1.9 文件），版本号升为 **1.1.10 / 122**，以免再现 phase-84 已消除的「同号不同内容」。**未留存字节数 / sha256** |
| 09-29 14:1x | **当时交付 APK**（v1.1.10 / 122，phase-86） | ✅ `releases/pipoc-v1.1.10-arm64-release.apk` **73,747,214 B**，sha256 `5925E93E36094017BFDB89505F6D497F0C9057129781BFFF70EAFFB457A4ECBA`（本轮独立复核一致）/ `releases/pipog-v1.1.10-arm64-release.apk` **73,735,398 B**，sha256 `E9A21F363DB66E70FEF264013F8904FED308DAA8AEF9C65D6FAA4BF011289EC8`（同）。**同签名 `450abf95a807d7e4d39fe6dc8dec8f37c60b7fe5402c2891c0df6c6f4310b556`（两包一致，与 v1.1.5 一致）** ⇒ 可覆盖升级、数据保留。`aapt2`：`com.pipocket.pipoc` / `com.pipocket.pipog`，**versionCode 122 / versionName 1.1.10**，minSdk 24 / targetSdk 36 / compileSdk 36，arm64-v8a。**体积构成（如实）**：v1.1.8 `70,357,349 B` → v1.1.10 `73,747,214 B`（**+3,389,865 B**，≈ 新增 npm 资产 3,389,735 B + 代码）；**原因 = O8 把内置 npm（11.19.0，含自带 node_modules）打进资产**（`npm.tgz` 3,389,735 B，与入库文件逐字节同尺寸，已确认在 APK 内 `assets/flutter_assets/assets/engine/npm.tgz`）。**构建口径（可复现）**：私有副本构建、不在仓库内（`F:\workspace\tb86-build`）；`JAVA_HOME=C:\Program Files\Java\jdk-22`；`GRADLE_USER_HOME=F:\workspace\.gradle-home-tb`；清 `HTTP(S)_PROXY`；`--no-pub`；命令 `flutter build apk --release --flavor pipoc\|pipog --target-platform=android-arm64 --no-pub`（耗时 pipoc 13.6s / pipog 51.5s，Gradle 缓存热；v1.1.10 一轮合计 113.5s）。**源码冻结校验**：构建前后对 9 个关键文件（`pubspec.yaml` / `pubspec.lock` / `app_version.dart` / `main.dart` / `ui/nav.dart` / `engine_service.dart` / `engine_setup.dart` / `session_manager.dart` / `assets/engine/engine_manifest.json`）比对 SHA-256 ⇒ **drift = 0**。**宿主机闸门**：`dart analyze app` → `No issues found!`（exit 0）；`tools/run-logic-tests.ps1` → **24/24 全部通过**（基线 19 → 24） |
| 09-29 14:2x | v1.1.10/122（平板）+ v1.1.9/121（手机）覆盖安装 | ✅ 平板 Xiaomi Pad 7S Pro（`02888C1205441540`，Android 16 / HyperOS，854×1280dp）`install -r --user 0` Success → **1.1.10 / 122**，`firstInstallTime` **2026-09-26 12:41:19 未变**（未 uninstall / 未 pm clear），凭证 **3 家**（opencode-go / deepseek / moonshotai-cn）保留、用户会话保留。手机 OPPO PMA110（`3B1647011PA00000`，ColorOS，792dp 横屏）：1.1.8/120 → **1.1.9/121**（同 phase 中间产物；**v1.1.10 未装到手机**），`firstInstallTime` **2026-09-26 14:27:43 未变**（subagent 执行）。**设备收尾**：平板测试会话已删（仅剩用户 1 条 13 条会话）、引擎已停、`/sdcard` 顶层 xml/png 0 残留、竖屏；手机已从 adb 掉线（终态 **1.1.9/121**） |
| 09-29（phase-86） | v1.1.10/122 真机验收摘要 | ✅ **资产升级链路（assetVersion 5→6 顺带触发，真实一次）**：新包首启出现「引擎资产已过期：设备已装 assetVersion 5、内嵌 assetVersion 6，停止引擎后点『重装引擎资产』，下次启动生效。」→ 点「重装引擎资产」→ 进度 `已解压 9808 个文件…` → 过期条消失 → 引擎可启动 ⇒ 同时验证 **ISSUE-032 版本防线**与 **ISSUE-073 D-C 的文案修复**（修复前此处把内嵌期望值误写成「设备 assetVersion」）。**O8**：诊断包 `settings.json` 含 `"npmCommand": ["/data/app/~~…/lib/arm64/libnode.so", "/data/user/0/com.pipocket.pipoc/files/npm/bin/npm-cli.js"]`（该注入只在入口文件存在时发生 ⇒ 同时证明 npm 资产已真机解压落盘），`npm:` 装/查/卸三项退出码均 0（详见 §6 O8）。**ISSUE-069**：手机 IME 态 rail 四项与 IME 矩形交集 0px、点击穿透 PASS（详见 §6 O14）。**ISSUE-075**：平板同会话 toast「已是当前会话」+ 草稿会话下切历史会话真的成功（详见 §6 O19）。**ISSUE-061 诊断面**：落盘命中，**stall 仍「不可判定」**（详见 §6 O12）。**回归**：平板 rail 显示 `v1.1.10`；四栏并置（rail `x=62..128` + 聊天统计条 `x=2072..2348` + 引擎面板 `x=2498..3165`）；同屏三处自检回执同为 `上次自检 1.7s ✓`（**ISSUE-072 / F3 不回归**）；平板 `logcat -d` **321,296 行**，`overflowed` / `RenderFlex` / `FlutterError` **0 命中** |

## 5. 已知限制（实话实说）

- **`pi install` 的四种来源，设备上目前只有两条活着**（**已更正：2026-09-29 phase-86 起 `npm:` 复活，v1.1.10/122；原「只有一条活着」保留为历史**）：
  | 来源 | 状态 | 证据 |
  |---|---|---|
  | `git:` / `https:` / `ssh:` | ❌ 不可用 | `spawn git EACCES`（ISSUE-047 真机三测）；补 git 判 NO-GO（ISSUE-048） |
  | `npm:` | ✅ **可用（2026-09-29 phase-86 真机实测 PASS，v1.1.10/122）**；**已更正**：原判「❌ 不可用（2026-09-23 真机实测）」保留为历史 | `pi install npm:lodash` → `[stderr] Error: spawn npm ENOENT`，退出码 1，耗时 0s。根因同 git：`pi` 的 `core/package-manager.js` 里 `getNpmCommand()` 默认返回裸 `{command:"npm"}`，而 `pi.tgz` 资产**不含 npm**、引擎沙盒 PATH 不含任何 App 目录（与 ISSUE-049 的 `node: command not found` 同源）。**现状（2026-09-29 phase-86，v1.1.10/122）**：O8 已把内置 npm **11.19.0**（含自带 node_modules，`npm.tgz` 3,389,735 B）打进资产，并在入口文件存在时注入 `npmCommand = [<nativeLibraryDir>/libnode.so, <files>/npm/bin/npm-cli.js]`（平板诊断包 `settings.json` 实测命中该注入）。真机端到端：`pi install npm:is-number` → `packages` 计数 **0 → 1 项**；`pi list` 原文含 `npm:is-number` 与 `…/pihome/npm/node_modules/is-number`（退出码 0）；`pi remove npm:is-number` → `removed 1 package, and audited 4 packages in 495ms / found 0 vulnerabilities`（退出码 0，耗时 1s）→ 回 **0 项** ⇒ **原 `spawn npm ENOENT` 已消除**。**前提**：需先装好引擎资产。见 `ISSUE-078` |
  | `./local/path`（含裸相对名） | ✅ **可用（2026-09-23 真机实测 PASS）** | `pi install pipocket-pkg-probe` → `Installed pipocket-pkg-probe`（退出码 0）；`pi list` 显示已注册进 `User packages`；`pi remove` 后回到 `No packages installed.`。**不需要 npm、不需要 git** |
  | 设置页 `skills/extensions/prompts/themes` 本地路径 | ✅ 可用 | archify 经 skills 路径加载，官方 showcase 9/9（ISSUE-049） |
- **因此 phase-48 的「只列 `npm:` 与 `./local/path`」文案仍偏乐观**：`npm:` 实际不可用。
  → ✅ **已修（2026-09-27 phase-77，ISSUE-064）**：装包对话框不再把 `npm:@foo/bar` 列为合法写法，
  只列 `./local/path`，并注明「npm: 不可用（引擎沙盒无 npm）」；真机对话框文案已复验。
  要让 `npm:` 真可用仍需按 §6 O8 把 npm JS 接入资产。
  → ✅ **已再次更正（2026-09-29 phase-86，v1.1.10/122）**：O8 落地后 **`npm:` 已恢复可用**，
  设置页输入框 hint 现为「`npm:包名 或 ./local/path`」、helper 注明「走 App 内置 npm，需先安装引擎资产」
  （`app/lib/settings_page.dart:414-415`，代码级核对）。phase-77 的「只列 `./local/path`」是
  当时（npm 不可用）的正确口径，保留为历史。**未验证**：v1.1.10 的对话框文案未做逐字真机断言。
- ✅ **装包后设置页 `packages（npm/git 包）` 计数不刷新 —— 已修（2026-09-28 phase-80，v1.1.4；ISSUE-066）**：
  平板实测坐实根因是「**CLI 操作后不重读 settings**」，不是读错键——`pi install` 成功后行仍写「0 项」，
  切一次 Tab（触发 `_reload`）立刻变「1 项」，`pi list` 同步可见；pi 侧确实会
  `settingsManager.setPackages(...)` 写 settings.json（`package-manager.js:636`）。
  修法：`_runCli` 跑完补一次 `_reload()`。真机复验：`pi remove` → 行**在页面内**变 0 项；
  `pi install`（本地包）→ 行**在页面内**变 1 项。
  **手机 360dp 复验（phase-81，v1.1.5）**：目标 `./probe/pipocket-pkg-probe`，确认后**第 1 次轮询（≤2s）**
  行即变 `1 项`、**全程没离开设置页**；`pi remove ./probe/pipocket-pkg-probe` → 回 `0 项`，
  `pi list` → `No packages installed.`（`_scratch/ph/ph37`/`ph44`/`ph45`）。
- ✅ **bash 工具环境里没有 `node` —— 已修（2026-09-28 phase-80，v1.1.4，ISSUE-049/D5）**：
  引擎 env 注入 `BASH_ENV=<support>/bash_env.sh` + `PIPOCKET_NODE_BIN=<nativeLibraryDir>/libnode.so`，
  脚本里用 shell **函数** `node()` 转发（不用 PATH 垫片脚本——App 私有目录文件会被 SELinux 拒 exec，ISSUE-048 教训）。
  真机复验：模型在 bash 工具里跑 `node -v` → **`v26.4.0`**（修复前是 `node: command not found`）。
  **手机 360dp 复验（phase-81，v1.1.5）**：**同一 bash 会话内连续两次** `node -v` 均为 `v26.4.0`
  （工具卡原始输出 `v26.4.0` / `SEP` / `v26.4.0` / `SEP` / `DONE`）——`bash_env.sh` 不用 `exec` 的设计成立；
  `which node` 无输出属**预期**（函数不在 PATH）。1 次 flash 级模型调用（`_scratch/ph/ph49`）。
  **已知边界（如实）**：只对 bash（含 source BASH_ENV 的嵌套 bash）生效；`sh -c node …` 或
  Python `subprocess` 直接 `execve("node")` 仍找不到。**已更正（2026-09-29 phase-86）**：本条此前写
  「`npm`/`npx` 仍不可用（O8 未做）」——O8 已于 **v1.1.10/122** 落地且 `npm:` 装包真机 PASS
  （见 §5 `npm:` 行、§6 O8），但其路径是 **pi 的 `npmCommand` 注入**、**不是 PATH 垫片**
  ⇒ bash 里的裸 `npm`/`npx` 是否可用 **未验证**。
- ✅ **D8「`kimi-k2.6` 不在可用模型列表 / 无法从 picker 切回」是可见性假象 —— 已更正
  （2026-09-28 phase-81 手机真机，v1.1.4/116 与 v1.1.5/117 均复现为「在列」）**：
  `get_available_models` 返回 **32 项、provider 计数 `{'opencode-go': 32}`**，`opencode-go/kimi-k2.6`
  按目录序是**第 13 行**，而手机竖屏 picker **单屏只显示 7 行** → 它在第 3 屏；上一轮（ISSUE-063:87-88）
  没滚到底就判成「不在列表」。本轮已**实际选中切回**（chip 变 `opencode-go · kimi-k2.6`、
  占位文案 `引擎已就绪：kimi-k2.6 · off`）。证据 `_scratch/ph/ph09b_d8_picker_screen01..14.xml`、
  `ph09b_d8_picker_screens.txt`（去重 32 行）、`ph09c`/`ph09d`。**局限（如实）**：release 无 `run-as`，
  拿不到该 RPC 的**原始 JSON 报文**；证据是 UI 逐屏 dump（该 UI 是返回项的忠实投影，
  `chat_page.dart:468-529`）+ 诊断包输入侧快照（`ph18_diagnostics_pipoc.txt`：`auth.json` 只有
  `opencode-go`）。**32 = 30 项内置 + 2 项设备侧追加**：T-D 解包 `pi.tgz` 独立复核内置目录**恰 30 项**且
  **不含** `gpt-6-luna` / `space-bunny-free`（这 2 项仍挂在同一个 `opencode-go/` provider 命名空间下）→
  推断为设备 `pihome/models.json` 的自定义模型，**未确证**（诊断包不列自定义模型 id）；T-D 另做一次全量
  重枚举，32 项与 T-A 清单 `Compare-Object` **差异为空**。**D8 结论只在有凭证的 flavor 上成立**
  （当前是 PiPoC；PiPoG 手机端引擎资产未装）。
- ⚠️ **未修：引擎未运行时聊天空态仍写「引擎已就绪」**（phone-docs 记入残余待办）：
  `chat_page.dart:1240-1244` 的空态文案与顶部横幅走两个不同条件（横幅看 `_svc.isRunning`，空态文案不判运行态）
  → PiPoG（引擎未运行）同屏出现「引擎未运行 · 点击前往引擎页启动」与「引擎已就绪：…」。
  属本轮之前就存在的通用文案问题（非手机专有），phase-81 未修（`_scratch/ph/ph90`）。
- ⚠️ **未修：设置页「移除」输入框 hint 与 pi 实际登记的键口径不一致**：hint 写「已安装包名」
  （`settings_page.dart:458-462`），而 pi 把包装在**规范化路径**下（`pi list` 原文
  `../../../../../../storage/emulated/0/pi agent/workspace/probe/pipocket-pkg-probe`）→
  `pi remove <裸包名>` 报 `[stderr] No matching package`，须用同一条 target 串。**不是 App 缺陷**，
  但建议 hint 改成「已安装包路径（见 `pi list`）」（phase-81 手机实测，`_scratch/ph/ph43`/`ph44`）。
- ✅ **已修（2026-09-29 phase-85，v1.1.8/120）—— 曾「未修」：聊天页统计条是独立的 SharedPreferences 读方（F3，仅平板/宽屏可见）**：
  `chat_page.dart:592-600` 只在 `initState`（`:238`）读一次 `engine.lastSelfTestSec`、且**不订阅**引擎页的共享 notifier；
  平板实测：自检**失败**后统计条仍显旧的 `上次自检 2.8s ✓`，自检**成功**（新值 1.9s）后统计条**仍停在 2.8s 不刷新**。
  展示面仅在非手机（`chat_page.dart:1290` `selfTestText: isPhone ? null : _selfTestText`）。
  **已更正（2026-09-29 本轮核对）**：phase-85 已由 tb-fix task-25 落成补丁（统计条改为订阅共享 `engineSelfTestReceipt` +
  32 字符截断），并在 v1.1.8/120 平板真机逐条 PASS（与 §6 O15 一致）—— 上文「本轮只登记、未修」是当时的正确口径，
  保留为历史 → `ISSUE-072`（原始证据 `_scratch/tb81/evidence2/f12_*.xml`、`f21_*.xml`、`TASK6_REPORT.md` §6(a)）。
- ⚠️ **ISSUE-034「错误行落盘」实测未达成（F4）—— ✅ 口径已拍板（2026-09-29 phase-86）**：失败后导出的诊断包引擎日志段最后一行只是引擎启动，
  **没有任何本次失败行**（`_scratch/tb81/evidence2/T6_diagnostics_after_fail.txt` L8/L127；第一轮同形
  `_scratch/tb81/evidence/D1_selftest_failure_rootcause.txt` §2）。⇒ 需拍板：**改验收口径**（ISSUE-034 的 PASS 只指「脱敏/导出」）
  还是**扩展日志**（让 prompt 级失败落盘）→ `ISSUE-073` 第一部分。
  ⇒ ✅ **拍板结果（2026-09-29 phase-86，用户）**：**收窄验收口径** —— ISSUE-034 的 PASS **只指「引擎 start/exit + `[ext-ui]` 事件落盘且导出脱敏」**；
  **prompt 级错误行落盘实测未达成**（**不写成 PASS**），另立新项跟踪（`ISSUE-073` 第一部分）；
  「扩展日志」分支**未拍板、未做**。（手机侧 phase-83 同结论见 §6 O16。）
- ⚠️ **出厂默认模型 `deepseek/deepseek-v4-flash` 在官方 deepseek 目录中不存在（F5，已定性无功能影响）**：
  `assets/engine/settings.json:2-3`；官方目录只有 `deepseek-flash`/`deepseek-v4-pro`；`settings_page.dart:696` 的 hint 仍在教用户填这个 id；
  `engine_setup.dart:196` 是 **write-if-missing** ⇒ 仅影响**全新安装**。**task-10 真机结论：新建会话被解析为 `deepseek · deepseek-v4-pro`，
  发消息正常回复 `OK`、无任何错误卡** ⇒ **无功能影响，只剩「设置页显示值 ≠ 实际生效模型」的观感不一致**（建议改出厂默认值或设置页回显）
  → `ISSUE-074`。**与手机侧 ISSUE-068（`kimi-k2.6` 存在但已被供应商 410 下架）不是同一件事，不要合并。**
- ⚠️ **未定性：会话 chip 可显示「picker 已不提供的模型 id」（ISSUE-068 同族嫌疑）**：
  平板 v1.1.7/119 逐屏滚到底实测模型 **picker 全量 37 项**（`deepseek` 2 + `moonshotai-cn` 4 + `opencode-go` 31，**无过滤/截断**），
  其中**没有** `opencode-go/deepseek-v4.1-flash`；但同轮**会话 chip 逐字显示 `opencode-go · deepseek-v4.1-flash`**
  ⇒ App **能持有并显示选择器已不再提供的 id**（与 ISSUE-068「内置默认模型过期」同族嫌疑）。
  `[未验证]`：**「资产目录里是否仍有该 id」不能由 picker 反推**（本轮只证明了「选择器选不到」）；
  也未确认 chip 的来源是「目录」还是「会话/偏好里记住的 last-used id」。
  证据 `_scratch/tb81/evidence5/K3_RETRY_AND_BC_REPORT.md` (c)、`c_picker_scan_0..4.xml`、`c_chip_now.xml`。
  **更正留档**：先前「picker 只列 11 项」是**没滚到底**的取证偏差（与 phase-81 的 D8 同款），**不立 issue**。
- ⚠️ **真机验证协议（教训，非缺陷）**：
  **① 每次操作前先核 `mCurrentFocusedWindow`**（2026-09-29 phase-85 新增，**首条**）：App 不在前台时 tap 会打到桌面/启动器，
  产生**假读数**（本轮 phase-85 两次落到 `com.miui.home`，出现过一次「删除会话 bounds 为空」的假读数；task-26 A 亦记录同因）。
  处置 = 确认前台是 `com.pipocket.pipoc`，否则 `input keyevent 224` + `wm dismiss-keyguard` + `am start` 拉回前台后再操作。
  **② 长等待前必须先把 `screen_off_timeout` 调长并保持亮屏**：
  `screen_off_timeout=300000` 下多次长等待（等 compact / 等结算）会让设备**真的休眠**
  （`mWakefulness=Asleep`、`mCurrentFocus=com.android.systemui`、`uiautomator dump` 报 `could not get idle state`）
  ⇒ **tap 全部落空、在飞请求被 `terminated`**（task-16 与 task-20 均被坑）。处置 = `input keyevent 224` + `wm dismiss-keyguard`
  唤醒并临时把超时提到 1800000；**收尾必须还原 300000**（两轮均已还原）。⇒ 判定「长等待失败」前**先排除休眠干扰**。
  **补充（2026-09-29 复核）**：该假设判定为 **部分成立** —— 三次 compact abort 的休眠成因**已被证伪**，只有 ① 那次 `terminated` 仍「高度可疑、未验证」（判据见 §6 O12）。
- **后台保活依赖用户加白**：ColorOS 实测未加白时切后台约 26 秒被系统 `o-stop`（前台 Service 不豁免）；
  引擎页「后台保活」卡引导一键加白（ISSUE-050）。其他 ROM 的省电策略未逐家实测。
- **多会话并行不支持**（pi 单 runtime）；**OAuth 订阅类登录无法 App 内完成**（PRD §6），仅展示凭证状态。
- **远程桥接（ISSUE-001~005）** 已降级为可选迭代，未实现。
- 侧载分发，非 Play 上架（不为上架改 SAF）。

## 6. 未闭环清单（本轮核查后，按性价比排序）

| # | 事项 | 性质 | 依据 |
|---|------|------|------|
| O11 | ~~compact 效果不可观测~~ | ✅ **已修（phase-66/67）但真机回执证据撤回**：`上下文 —` 占位与超时 180s→10min 有效；**"`~1626 → ~1626` 回执"实为假成功**（pi 返回 `Nothing to compact`，旧代码不检查 `success`），phase-67 已修正为显示真实错误。**真正的成功回执仍未取得**：phase-74 曾判「未复现 stall」，但 **phase-77 在 v1.1.2 平板上复现**（见 O12），故阻塞措辞修正为「仍未取得真数字回执，且 stall 已在平板复现」。**收益不可证**，不列为卖点 | phase-66/67，`ISSUE-060.md` |
| O12 | compact 大会话无响应根因 | ✅ **根因定性完成（phase-67，ISSUE-061）**：本地 mock 复现证明 pi 流程 697ms 无挂点；stall 在 provider 摘要请求（不吐数据/不结束），pi 每次等 `httpIdleTimeoutMs=300s`、重试 3 次 → 最坏 ≈20 分钟才报 `Summarization failed: terminated`。真机 opencode-go 上 `deepseek-v4.1-flash` 与 `qwen3.8-flash` 都复现（非模型特异）。**缓解已落地（phase-68）**：`httpIdleTimeoutMs` 接入设置页「网络」组（5 分钟默认/30s/1m/2m/禁用，重启引擎生效），可把 20 分钟级空等缩到 30s 级。**进度**：v1.0.6 真机验证已完成（phase-69）；Phase 4 诊断版 APK **已撤销**（stall 无法按需复制，phase-74 拍板不需要）。**phase-77 平板复测**：对 11 条 / 5% 的小会话发起 compact，`压缩中…` 正常且**确已计费**（$0.03→$0.04），但**结果回执 6 分钟未到**（45 轮轮询无果），App 与其余 RPC 全程正常 → **stall 在 v1.1.2 平板 + opencode-go 可复现**，非手机独有。**仍缺**：跨供应商对照（需用户录 deepseek 官方 key；设备当前只有 `opencode-go`），因此「真数字回执」依旧取不到。**手机侧 compact 从未验证**（OPPO 360dp 无任何记录；phase-81 未做——成本 1 次模型调用且可能 stall 6 分钟，列为手机侧残余待办）。**phase-84 平板侧补充**：task-7 K3 跨供应商对照（deepseek 官方通道、超时临时降 30s）因 App **主动短路**（回执 `会话太小，无需压缩（未调用模型）`）**未构成有效对照 ⇒ 不可判定**；超时已还原为默认 5 分钟并重启引擎；**task-16 / task-20 两轮大会话重测**：压缩在 **3–5 秒内被客户端中止（abort）共 3 次**（hero `已中止` / `原始错误：Request was aborted` 或 `terminated`；费用 $0.05→$0.06），**既非 stall 也非成功**；`logcat -t 600`（602 行）与诊断包（152 行）**均无该次 abort 的 App 侧痕迹** ⇒ **跨供应商对照维持「不可判定」**，**不得**写成「stall 已解决」；进一步定性需 Phase-4 诊断版 APK（phase-74 已撤销）**未获批准，挂起**（`_scratch/tb81/evidence5/TASK16_REPORT.md` B-3、`K3_RETRY_AND_BC_REPORT.md` ①）。**手机侧 phase-83 对照（有效，与平板并列）**：手机完成了**有效**的跨供应商对照 —— D3 `opencode-go/deepseek-v4.1-flash` 压缩克隆会话 **12m46s 无回执**（`$0.11→$0.14`）；B9 `deepseek 官方 · deepseek-v4-pro` **6m50s 无回执**（`$0.11→$0.28`）⇒ **两个供应商都 stall 且都先扣费**（对照：平板 phase-84 的同类对照因 App 主动短路而**不可判定**，手机侧这条**有效**）⇒ **否证「stall 在 provider/网关侧」的单因定性**，指向 **App/引擎侧 compact 链路**。⚠️ **边界**：只证「6–13 分钟内**无回执**」，**未证**压缩最终是否完成/失败（release 无 `run-as`；ISSUE-060 有「假成功/无回执」前科）⇒ 措辞用「无回执」而非「失败」。证据 `_scratch/ph3_report.md` §①D3/B9、`_scratch/ph3_verify.md` §3/§4。**休眠假设复核（2026-09-29 task-22，零 token）**：判定 **部分成立** —— 三次 compact abort 的「休眠成因」**已被证伪**（abort 时 `screen_off_timeout` 均为 30 分钟、abort 只在最后输入后 3.2–5.2 秒、三次都落在"醒着"签名上、覆盖 abort 的 14 秒 logcat 电源/唤醒关键字 0 命中、唯一 `kill` 行属小米 `com.xiaomi.aicr` 且晚于 abort 3.0 秒）；**仅 ① 那次 `terminated` 仍「高度可疑、未验证」**（在飞请求 >5 分钟、跨过 5 分钟息屏点）；反例：屏睡 157 秒且无在飞请求 ⇒ 无 abort（休眠非充分条件）。详见 `_scratch/tb81/evidence5/SLEEP_HYPOTHESIS_REVIEW.md`。**phase-86 诊断面真机 PASS（2026-09-29）**：用**只在私有副本、未进仓库**的诊断版（强制开帧）跑一次真实 compact，落盘 `[diag →] … type=compact` / `[diag ←] … type=compaction_start` / `… compaction_end` / `… type=response elapsedMs=10` ⇒ **诊断埋点本身可用**；**但 stall 与跨供应商对照仍「不可判定」**（大会话复现未做）——**不得**据此写成「stall 已解决」 | ISSUE-061 |
| O8 | 把 npm 真接上 | ✅ **已实现并真机 PASS（2026-09-29 phase-86，v1.1.10/122）**，见 `ISSUE-078` —— 内置 npm **11.19.0**（含自带 node_modules，`npm.tgz` 3,389,735 B）入资产，入口文件存在时注入 `npmCommand`；平板真机端到端：诊断包 `settings.json` 命中该注入、`pi install npm:is-number` 使 `packages` **0 → 1 项**、`pi list` 见 `npm:is-number`（退出码 0）、`pi remove npm:is-number` → `removed 1 package, and audited 4 packages in 495ms / found 0 vulnerabilities`（退出码 0，耗时 1s）→ 回 **0 项** ⇒ **原 `spawn npm ENOENT` 已消除**。代价（如实）：APK 由 v1.1.8 `70,357,349 B` 增至 v1.1.10 `73,747,214 B`（**+3,389,865 B**）。**历史推导（保留，已由真机证实；原文如下）**：未验证：`npmCommand = [<nativeLibraryDir>/libnode.so, <npm-cli.js 绝对路径>]` 理论上等价 `node npm-cli.js install <spec>`（`libnode.so` 是唯一确定可 exec 的东西）；代价是 npm 的 JS 包约 5MB 入资产 + bump `assetVersion`。**必须先真机实测**（ISSUE-048 的教训） | 2026-09-23 源码分析；2026-09-29 phase-86 真机（`ISSUE-078`） |
| O9 | ~~`pi install ./local/path` 真机验成~~ | ✅ **已关闭（2026-09-23 真机 PASS）**：包放进引擎 cwd 后用**裸相对名**输入即成功（`Installed` + `pi list` 有记录 + `pi remove` 可撤）。绕开输入法污染的办法见 `progress.md`：**别以 `/` 开头**，搜狗英文联想会把 `/` 补成它学过的路径 | 2026-09-23 实测 |
| O10 | ~~装包对话框对输入法污染无防护~~ | ✅ **已修（2026-09-28 phase-80，v1.1.4；ISSUE-066）**：`_cliInstall()` 在跑 CLI 前新增「确认安装目标」对话框，把**最终 target 原样回显**（`将对 pi 执行：install <target>`）再执行；真机复验对话框与文案均正确。**手机 360dp 复验（phase-81）**：标题/正文/按钮完整可见，正文 `install ./probe/pipocket-pkg-probe` 与输入**逐字符相等**（脚本比对 True），点「取消」后 packages 行仍 0 项、CLI 面板无执行痕迹（`_scratch/ph/ph35`/`ph36`）。原先的风险是框只显示尾部、粘贴/输入法联想灌进来的内容用户看不见 | 2026-09-23 |
| O7 | 无障碍 TalkBack 全面覆盖、SAF 单目录授权 | 主动降级为可选 | 二期小项 / ISSUE-029 阶段 3 |
| O6 | ~~崩溃自愈 kill 模拟真机回归~~ | ✅ **已关闭（2026-09-28 phase-84，私有 debug 验证包）**：release 仍无 `run-as`；本轮用**只在私有副本**加 `applicationIdSuffix=".tbverify"` 的 debug 包实测 kill -9 → `已自愈 1/2/3 次` 后放弃（上限 honored）+ 手动停止后不自动重启（`_userStopped` 守卫）；验证后已卸载该包、release 未动（`_scratch/tb81/evidence3/TASK8_REPORT.md` §1） | ISSUE-031/041 |
| O5 | ~~图片附件的模型描述实测~~ | ✅ **已（平板）关闭（2026-09-27 phase-78，平板真机）**；**手机侧已实测 PASS（2026-09-28 phase-82 图片描述 + phase-83 D5 附件 chip 旋转变体，见 §2 附件行）** | 造了一张**可判定探针图**（1200×800，含随机码 `VISION9197` + 蓝三角/黄方块/红圆 + 中英文短语），推入 Downloads → App ＋ → MIUI「安全访问」多选对话框（勾选 → 确定）→ chip `vision_probe.png · 32KB` → 模型 `deepseek-v4-flash-vision-exp` **三项图形与方位全对**，追问逐字母回 `V-I-S-I-O-N-9-1-9-7` 正确。**该随机码从未以文本形式进过任何会话**，故可排除「照抄历史文本」的假象（ISSUE-056 时代踩过类似误判）。两点如实记录：① 首次回答把码读成 `VISION917`（少一位），要求「逐字母」后才全对——属模型读被缩放图精度，非通道缺陷；② **不重新附图、仅追问时模型仍能看图**，说明图片随会话历史保留。证据 `_scratch/vision_probe.png`、`_scratch/o5.png`。**2026-09-29 phase-85 复核（task-28 初测 → task-30 更正）**：task-28 在**文本模型** `deepseek · deepseek-v4-pro` 下得到「看不到图」，一度按 **FAIL** 登记；task-30 换 **`opencode-go/deepseek-v4-flash-vision-exp`**（手机 picker **39 项中唯一带 `vision` 的 id**）复测 **PASS**：逐字母 `Z – Q – 7 – hyphen – M – A – R – B – L – E – hyphen – 4 – 4 – 1 – 9`、三图形**颜色+位置+朝向全对**（蓝圆左上 / 红方右上 / 绿三角下中朝上）、连「底部说明行被右边缘裁切」都对 ⇒ **task-28 的 FAIL 更正为「文字模型无视觉能力所致」**，「App 未真正发出图片字节」这一升级分支**被排除**。⚠️ **口径（别混写）**：**平板 phase-78 的 O5 PASS 用的也是视觉模型**（`deepseek-v4-flash-vision-exp`），但**设备/场次/探针图均不同**（平板 `VISION9197` 探针图；手机本次 `ZQ7-MARBLE-4419` 重建图）⇒ 两处结论**分别标注**，不是同一次验证。证据 `_scratch/ph-takeover/A-O5-vision-evidence.md`、`A-o5-vision-reply.png`、`A-model-ids.txt` | ISSUE-028 余项 |
| O4 | ~~fork/compact/steer 与 steering/followUp 即时生效的在线回归~~ | ✅ **已关闭（2026-09-25 phase-64，小米平板 v1.0.4，deepseek-v4.1-flash · 思考 max）**：**steer** = 让模型跑 `sleep 40` 的 bash 工具调用，中途发消息选 steer → 工具跑完打印 `SLEPT-40-DONE`，**同一次轮次内**下一次模型调用直接改口答我 steer 的内容；**followUp** = 同样造 `sleep 30` 窗口选 followUp → 本轮把 `SLEPT-30-DONE` 答完才把追问作为新一轮投递，且接住了上一轮"斯大林格勒第一"的上下文；**fork** = 用户气泡尾部「从此处分叉」→ 确认框（"将以「Run exactly…」为起点创建新分支，当前分支保留"）→ 新分支 17 条/$0.0287，原分支 25 条/$0.0382 仍在，会话列表两条并列；**compact** = 菜单「立即压缩上下文」→ 对话框（可填自定义指令）→ 回执「压缩完成」，计费一次，压缩后仍能答对压缩前的排名历史（摘要生效）。compact 的两处**效果不可观测**缺陷另立 ISSUE-060（已在 phase-66 修复并复测，结论见 O11） | ISSUE-012/013/060 |
| O3 | ~~`ISSUE-017-D` 长时间稳定性~~ | ✅ **已关闭（2026-09-23，phase-49）**：O3 首轮实测抓到 ColorOS `o-stop` 26 秒杀进程 → ISSUE-050 修复后真机复测（加白后后台 ≈30min 存活 + force-stop 自动恢复 PASS）；分场景长测（息屏/断网 30m）用户拍板跳过 | §1、ISSUE-050 |
| O2 | ~~ISSUE-049「bash 无 node」`BASH_ENV` 注入~~ | ✅ **已实施且真机实测通过（2026-09-28 phase-80，v1.1.4；phase-81 手机 360dp 复验）**：`BASH_ENV` + `PIPOCKET_NODE_BIN` 注入引擎 env，脚本用 shell 函数（规避 SELinux 拒 exec 私有目录文件）；模型在 bash 工具里 `node -v` → `v26.4.0`。**手机复验**：**同一 bash 会话内连续两次** `node -v` 均 `v26.4.0`（平板未验过的边界）。边界：仅 bash 生效，`sh -c`/直接 execve 与 npm/npx 仍不可用 | `ISSUE-049.md` |
| O1 | 重打 release APK 追平 HEAD | ✅ **已结案（2026-10-10，B9；v1.1.10 构建副本仍在盘上）**：逐文件 mtime 反查补做通过 —— ① v1.1.10 构建副本（`F:\workspace\tb86-build`）**180 文件无任何晚于构建时刻的改动**；② 构建产物与 `releases/` **逐字节一致**（pipoc `5925E93E…` / pipog `E9A21F36…`）；③ F-020 在**文件级**复核（构建副本 `engine_setup.dart` 为旧写法、修正 `9539fde` 移入方法体）；④ 产物内 `assetVersion 6 / pi 0.87.1` 与时代口径一致。边界：Dart AOT 无法逐文件映射回源码（**不声称反编译级对账**）。报告 `releases/RECON-v1.1.10.md` + 清单 `_scratch/b9-recon-2026-10-10/`。**历史（保留）**：⚠️ **部分偿还（2026-09-28 phase-84 平板侧）**：§3 的对账此前停在 2026-09-23（assetVersion 3）；本轮**已补做 v1.1.5 双 flavor 的「APK ↔ HEAD mtime 反查」并通过**（APK 14:07/14:08 > 最新源码 13:51；`app/lib` 晚于 APK 的文件数 = 0；HEAD commit 15:54 晚于 APK 方向正常）+ **设备实装 base.apk ≡ 仓库产物 sha256 逐字节相同**（D4）。**仍未偿还**：v1.1.6/118 存在**三套不同产物**（手机侧 `b25076a7…` / 平板私有副本 `9C47BBB8…` / 含 F2d 验证包 `CE7629F6…`），v1.1.7/119 交付后须再对账一次 | 2026-09-23；phase-81 复核；phase-84 部分偿还（`_scratch/tb81/summary.md` §4、`_scratch/ph3c_report.md:60-71`）；**phase-86（2026-09-29，v1.1.10/122）补充**：已做 **源码冻结校验**（构建前后 9 个关键文件 SHA-256 比对，**drift = 0**）与 **产物 sha256 vs 仓库落地文件逐字节一致**（本文件独立复核 `5925E93E…4AECBA` / `E9A21F36…1289EC8`）；**但完整的「APK ↔ HEAD mtime 全量对账」仍未做**（未重做 phase-48 / phase-84 那套逐文件 mtime 反查） |
| O13 | 手机默认 chip 模型被 **opencode-go 网关**下架（新建，2026-09-28 phase-82 发现 / phase-83 B10 闭环） | ✅ **已修 PASS（根因随 ISSUE-079 换代消除；2026-10-10 v1.2.7/196 真机收尾：空会话首条实跑 `A1CHECKOK`、无 410）** —— 原「🆕 **未修**」为历史（`ISSUE-068`）：手机空会话 chip 停在 `opencode-go · kimi-k2.6`，首条消息吃 `410 {"type":"ModelDeprecated","message":"Model kimi-k2.6 has been deprecated. Use kimi-k2.7-code instead."}`（$0.00 不计费）。**最终归因**：**同一 id 在 `moonshotai-cn` 通道正常回 `OK`**（无 401/410）⇒ 410 是 **opencode-go 网关侧下架该 id**，**不是模型被弃用、不是全局**；真因是随包资产（assetVersion 5 / pi 0.87.1）`dist/core/model-resolver.js` 的内置默认表 **过期**（`defaultModelPerProvider['opencode-go']='kimi-k2.6'`，`:10,40`），而**资产目录 30 项里含 `kimi-k2.7-code`**（手机 picker 第 3 屏可见可选 ⇒ 可零 token 自救）。候选处置（未拍板）：资产侧更新内置默认表 + bump assetVersion（并整表复核）/ App 侧对 `ModelDeprecated` 友好归因 + 一键切 / 设置页区分「默认模型 vs 实际生效模型」 | `ISSUE-068`；`_scratch/ph2/p4_08_reply.xml`、`_scratch/ph2/p1_00_home.xml`、`_scratch/ph3/b10_04_chip.xml`、`b10_07_reply2.png`、`_scratch/ph/ph09b_d8_picker_screens.txt`（screen 3）、`pipocket/app/assets/engine/pi.tgz` 内 `model-resolver.js:40` + `opencode-go.json`（30 项） |
| O14 | 手机横屏键盘弹起时左 rail 下半部被 IME 覆盖（新建，2026-09-28 phase-82 观察） | ✅ **已修并真机 PASS（2026-09-29 phase-86，手机，观测版本 v1.1.9/121，`ISSUE-069`）**：键盘弹起（`mInputShown=true`，IME 顶边 577px）下 rail 四项 bounds = 引擎 `[232,164][312,260]`／会话 `[232,268][312,365]`／聊天 `[232,373][312,469]`／设置 `[232,477][312,573]`，**与 IME 矩形交集全为 0px**（修复前基线：会话/聊天/设置 各被覆盖 176px = 44dp，合计 132dp = 导航栈 68.0%）；**点击穿透 PASS**（键盘态点「设置」`(272,525)` 真的切页）。回归：无键盘横屏四项与基线逐字相同（`[232,388]…`/`[232,988]…`）；竖屏仍走底部 NavigationBar（四项 `x=0..1440, y=2876..3104`，无 rail）；`logcat` 11,332 行，`overflowed`/`RenderFlex`/`FlutterError` **0 命中**。⚠️ **代价（如实）**：IME 态点击目标约 **24dp×20dp**（低于 Material 48dp 建议）——**已拍板：接受并关闭（C2，2026-10-10）**。**历史（2026-09-28 phase-82 观察，保留）**：🆕 待拍板是否算缺陷、未定性、未修 —— 横屏 792dp 起键盘后 IME 顶边 y=577，rail 的 `会话 [232,588][312,764]` / `聊天 [232,788][312,964]` / `设置 [232,988][312,1164]` 落在 IME 区内（`引擎 [232,388][312,564]` 仍在键盘上方）；像素级复核键盘铺满全宽、rail 下部被覆盖。**机制线索（不下定性）**：`main.dart:187` 关全局 IME 缩放、`chat_page.dart:1278-1282` 由聊天页自己消费 `viewInsets`、`ui/nav.dart:41-61` 的 `PiRail` 不消费。键盘态主路径是输入框，是否需可达 rail 属产品判断；phase-83 另有竖屏底部 Tab 被键盘覆盖的**顺手观察**（未按判据取证） | `ISSUE-069`；`_scratch/ph2_report.md` §①P2 尾注、`_scratch/ph2v/v_ime_l.xml`/`.png`、`_scratch/ph3_report.md` §⑤.3 |
| O15 | 聊天页统计条独立 SP 读方（失败显旧 `✓`、成功后也不刷新）—— F3 | ✅ **已修并真机 PASS（2026-09-29 phase-85，v1.1.8/120）**：tb-fix task-25 落地（`app/lib/chat_page.dart` **+38/−4**，冻结 sha256 `E1E744CB…F252`；改为订阅共享 `engineSelfTestReceipt` + 冷启动**仅进程内无回执时**用 SP 播种（与 F1 守卫同规则）+ 统计条 **32 字符截断** + `_selfTest()` 同源写入）。tb-dev task-26 B **七条判据全 PASS**：①断网失败统计条 `自检失败：网络不可达或超时 → 检查网络；若用了自定义 Base…`（**旧 `5.6s ✓` 不再出现**；截断=32 字）②联网成功 hero 与统计条**同为** `上次自检 1.7s ✓`（**`IDENTICAL = True`**）③四栏同屏三处同值（直接反证旧反例）④旋转不回退 ⑤冷启动仍读 SP ⑥**溢出回归**：`logcat` **283,828 行 / 0 命中**、右边界竖 2086<2136、横 2327<3200。**未验证**：手机档（统计条主动隐藏）未在 v1.1.8 复测；`_selfTest()`（debug 入口）同源只做静态核对。修复前 **v1.1.7/119 仍复现**（同屏统计条 `1.9s ✓` vs 引擎面板 `5.6s ✓`） | `ISSUE-072`；`_scratch/tb81/f3-verify/TASK26B_REPORT.md`、`_scratch/tb81/f3/F3.patch`；`evidence2/f12_*`、`f21_*`、`evidence5/TASK19_REPORT.md` §4 |
| O16 | ISSUE-034「错误行落盘」实测未达成 —— F4 | ✅ **口径已拍板（2026-09-29 phase-86，用户）**：**收窄验收口径** —— ISSUE-034 的 PASS **只指「引擎 start/exit + `[ext-ui]` 事件落盘且导出脱敏」**；**prompt 级错误行落盘实测未达成**（**不写成 PASS**），另立新项跟踪（`ISSUE-073` 第一部分）；「扩展日志」分支**未拍板、未做**。（原文「⚠️ 待拍板：改验收口径（PASS 只指脱敏/导出）or 扩展日志（prompt 级失败落盘）」保留为历史。）**手机侧 phase-83 同结论**：离线两次真实失败（21:48 聊天 `网络连接失败或超时`、21:52 自检 `自检失败：请求失败。`）在诊断包内**无任何错误行**（8 类错误串 0 命中，包内日志末条仍是 `21:35:49 引擎启动`）；同包 key 脱敏 **PASS**（65 个长 token 全为 UUID）⇒ **RPC 层 `success:false` 不落盘**，与平板 F4 一致 | `ISSUE-073` 第一部分；`_scratch/tb81/evidence2/T6_diagnostics_after_fail.txt` L8/L127；`_scratch/ph3_report.md` §①D2(c) |
| O17 | 出厂默认模型 `deepseek/deepseek-v4-flash` 不在官方目录中 —— F5 | ✅ **已修（2026-10-06 提交 `d01afaa`「不设默认模型、留空」；2026-10-10 v1.2.7/196 真机收尾：空会话首条实跑 `A1CHECKOK`、无 410）**：出厂 `settings.json` 删默认对 + 老设备一次性迁移 + 设置页空态文案 | `ISSUE-074`；`_scratch/tb81/evidence3/TASK10_REPORT.md` |
| O18 | ISSUE-058 修 2「运行态资产过期提示条」构造不出 —— D-C | ✅ **已修 PASS（2026-09-29 phase-86，代码级 + 契约测试）** —— 修复：`refreshAssetsStaleness()` 只刷 stale 标记 + marker 实际版本，`reconcile()` 首行调用 ⇒「引擎运行中 + 资产过期」**可共存**；release 上无法构造（无 `run-as`）⇒ 判据降级为 `asset_staleness_test`（21 断言；变异验证：删调用应 FAIL）。原构造记录（未复现）：`svc.assetsNeedsUpdate` 只在 App 初始化算一次（`engine_service.dart:98-104`），回前台对账不重算；且冷启动过期时引擎起不来 ⇒「引擎运行中」与「提示条」无法共存 | `ISSUE-073` 第二部分；`_scratch/tb81/evidence3/TASK8_REPORT.md` §3 |
| O19 | 引擎运行中单击会话行**无反应且无任何提示**（静默 no-op）—— F6 | ✅ **已修并真机 PASS（2026-09-29 phase-86，平板，v1.1.10/122，`ISSUE-075`）**：同会话点击 → toast「已是当前会话」；**草稿会话下点历史会话行 → 切换真的成功**，且新增 toast「已切换到：say a few phrases of greetings in 100 languages in world」。**历史（修复前，保留）**：⚠️ **未修**（v1.1.6/118 与 v1.1.7/119 均复现）：引擎运行 + 草稿会话为当前时点历史会话行，+1/+2/+3s 三次 dump **逐字节相同**、仍停在列表、**无 snackbar**。代码线索：`sessions_page.dart:368` 同会话静默 `return`；`SessionManager.switchSession`（`session_manager.dart:123-128`）**不校验 `r['success']`**，而 `EngineService.rpc`（`engine_service.dart:438-440/476-488`）对 `success:false` **不抛异常** ⇒ 失败即静默 no-op | `ISSUE-075`；`_scratch/tb81/evidence5/K3_RETRY_AND_BC_REPORT.md` (b)、`b_click_1..3.xml`、`evidence5/TASK16_REPORT.md` B-3c；2026-09-29 phase-86 真机复验 PASS |

**明确不做**：Flutter 层抠包体、为上架改 SAF、引入第三方插件、多会话并行。

## 7. 设备端安卓开发（ISSUE-051 / phase-50）

在安卓设备上用 PiPocket 的 AI 写 Java App，构建与安装全在设备内完成（Termux 工具链），
**不需要电脑、不需要 Gradle**。真机：小米平板 25053RP5CC（Android 16 / HyperOS）。

| # | 验收项 | 结果 | 证据 |
|---|--------|------|------|
| 1 | Termux 工具链（openjdk-17/21、aapt、aapt2、d8、ecj、dx、apksigner、zipalign） | ✅ | 47 个 .deb 本地安装（PC 代下绕开设备 DNS）；`apt` 已配 FlClash 代理 |
| 2 | 设备端构建流水线（aapt → javac → d8 → zipalign → apksigner） | ✅ | `~/hello` 与 `MyApp` 均 `last_exit=0`，`apksigner verify` v2+v3 |
| 3 | 桥接（AI 触发 Termux） | ✅ | `am` CLI 被系统拒（invalid source）；改为广播接收器 + 原生 startForegroundService，`bridge.log: OK fgs` |
| 4 | 安装桥（content:// + 系统安装器） | ✅ | `bridge.log: OK install`，`com.miui.packageinstaller` 拉起，`com.example.myapp` 装机 |
| 5 | **端到端：AI 建 App → 构建 → 安装 → 运行** | ✅ | AI 写的界面 `Hello AI from PiPocket` 运行截图 `_scratch/tab_ai_e2e.png`；日志 `_scratch/tab_ai_bridge.log`、`_scratch/tab_ai_build.log` |
| 6 | 项目级 skill 自动加载（`.pi/skills/android-dev`） | ✅ | pi 0.85.1 源码确认只查 cwd 的 `.pi/skills`；工作区设为 `/sdcard/AndroidDev` 后 AI 按 skill 执行 |

**已知限制（如实，phase-50 时点）**：仅 Java + 框架 API（无 androidx/AAR、无 Kotlin、无 Gradle）；
Java 不能用 lambda（stub `android.jar` 无 `LambdaMetafactory`）；Termux 需保持运行
（MIUI 不允许外部冷启动）；安装需用户点确认；设备上读不到别的 App 的 logcat。
详见 `issues/ISSUE-051.md` 与 `ondevice-android/README.md`。
（**Kotlin 与 Java lambda 限制已于 phase-51 解除，见 §8**。）

## 8. 设备端 Kotlin（ISSUE-052 / phase-51，档 1）

目标：无 Gradle 流水线支持 Kotlin + 编译换 API 36 android.jar（不引入 Gradle/androidx）。

| # | 验收项 | 结果 | 证据 |
|---|--------|------|------|
| 1 | Kotlin 2.4.20 安装（离线 `.deb`，apt 代理未开） | ✅ | `kotlinc -version` → `kotlinc-jvm 2.4.20 (JRE 21.0.12)` |
| 2 | API 36 android.jar + core-lambda-stubs 部署 | ✅ | `/sdcard/AndroidDev/.tools/`（26.5MB + 16.7KB） |
| 3 | Kotlin 工程构建（`template-kotlin`） | ✅ | `last_exit=0`，APK 672,147 B，`apksigner verify` v2+v3 |
| 4 | Java 回归（`template` + LambdaProbe 含 lambda） | ✅ | `last_exit=0`，APK 12,691 B（与 phase-50 一致） |
| 5 | 装机运行 | ✅ | `adb install` Success → 界面 `KOTLIN · ON-DEVICE · BUILD`（lambda 运行正确），截图 `_scratch/tab_kt_e2e.png` |
| 6 | 桥路径（PiPocket AI 触发构建 + 安装） | ✅ | pi 建 `KotlinDemo` → `bridge.log: OK fgs` → `last_exit=0`（APK 672,147 B）→ `OK install`；装机界面 `来自 PiPocket 的 Kotlin`（`_scratch/tab_kt_bridge_e2e.png`） |

**当前限制（如实）**：仅 Java/Kotlin + 框架 API（无 androidx/AAR、无 Gradle）；混编只支持
Kotlin 调用 Java；Kotlin 构建 30~120s；Termux 需保持运行；安装需用户点确认。
详见 `issues/ISSUE-052.md` 与 `ondevice-android/README.md`。

## 9. 设备端 Gradle/AGP 探针（ISSUE-053 / phase-52，档 3）

目标：验证 Gradle + AGP 能否在平板上构建标准工程（androidx + Kotlin）。

| # | 验收项 | 结果 | 证据 |
|---|--------|------|------|
| 1 | gradle 9.7.1 + aidl 安装（直连 apt） | ✅ | `gradle --version`；aidl 16.0.0.4 |
| 2 | 伪 SDK 被 AGP 识别 | ✅ | platform 36 + build-tools 36.0.0 校验通过（补 `build.prop`/`aapt`/`aidl`/`lib`） |
| 3 | Java + androidx appcompat 构建 | ✅ | `BUILD SUCCESSFUL`（10s），APK 3,220,222 B |
| 4 | Kotlin（AGP 9 内置）+ androidx 构建 | ✅ | `compileDebugKotlin` 执行，`BUILD SUCCESSFUL`（15s），APK 3,221,563 B |
| 5 | 离线校验 | ✅ | `aapt dump badging`：`com.example.probe`，compileSdk 36，label `AGP Probe` |
| 6 | 装机运行 | ✅ | 界面 `AGP + Kotlin + androidx + on-device`（androidx 主题 + Kotlin lambda），`_scratch/tab_agp_kt_probe.png` |

**关键配方**：`android.aapt2FromMavenOverride` 指 Termux aapt2（AGP 自带 aapt2 是 x86_64）；
AGP 9 内置 Kotlin，**不要**加 `org.jetbrains.kotlin.android` 插件。
**未验证**：Compose、AIDL 实际使用、NDK、多模块、release 签名。详见 `issues/ISSUE-053.md`。

## 10. 设备端 Gradle 产品化（ISSUE-054 / phase-53，档 3 落地）

| # | 验收项 | 结果 | 证据 |
|---|--------|------|------|
| 1 | `setup-gradle-sdk.sh --force` 一键组装伪 SDK | ✅ | platform 36 + build-tools 36.0.0 + licenses 齐全（`SDK ready`） |
| 2 | `gradle-build.sh` 模板工程构建 | ✅ | `BUILD SUCCESSFUL in 22s`，APK 3,220,906 B，`last_exit=0` |
| 3 | 回环自检（VPN 阻断场景） | ✅ | FlClash 开启时提前 exit 4 + 处理指引（实测） |
| 4 | 桥路径（PiPocket 触发 /sdcard Gradle 工程） | ✅ | pi 建 `GradleDemo` → `BUILD SUCCESSFUL in 17s` → `OK install` → 界面 `来自 PiPocket 的 Gradle`（`_scratch/tab_gradle_bridge_e2e.png`）；`/sdcard`→`~/gradle-work` 暂存路径验证通过 |

**已知限制**：Gradle 构建要求 127.0.0.1 回环可用（VPN 需放行 Termux）；首次构建下载依赖 1~2 分钟；
Compose/NDK/多模块/release 签名未验证。轻量路线不受 VPN 影响。详见 `issues/ISSUE-054.md`。

## 11. 设备端 Jetpack Compose 探针（ISSUE-055 / phase-54）

| # | 验收项 | 结果 | 证据 |
|---|--------|------|------|
| 1 | Compose 工程构建（AGP 内置 Kotlin 2.2.10 + compose 插件 2.2.10 + UI 1.11.4） | ✅ | `BUILD SUCCESSFUL in 1m 1s`，APK 10,762,822 B |
| 2 | 装机运行 | ✅ | 界面 `Compose on device!` / `AGP 9 + Kotlin 2.2 + Compose 1.11`（`_scratch/tab_compose_probe.png`） |
| 3 | 产品化 `template-compose` | ✅ | 模板真机构建 `BUILD SUCCESSFUL in 19s`（APK 10,762,810 B）；skill/README/AGENTS 已更新部署 |
| 4 | 桥路径（pi 用 template-compose 建工程） | ✅ | pi 建 `ComposeDemo`（计数器）→ `BUILD SUCCESSFUL in 18s` → `OK install` → 装机运行；点按 3 次计数到 3（`_scratch/tab_compose_bridge_e2e.png`、`_scratch/tab_compose_counter3.png`） |

**关键配方**：compose 插件版本必须 = AGP 内置 Kotlin 版本（2.2.10）；compileSdk 36 只能用
Compose UI ≤1.11.x（1.12+ 需 37）；无需 appcompat（系统主题即可）。**产品化待拍板**。
详见 `issues/ISSUE-055.md`。

## 12. v1.1.11 主题体系验收（UI-Design-Gemini 22 套主题 / phase-87，2026-10-08）

> 交付件：`releases/pipoc|pipog-v1.1.11-arm64-release.apk`（哈希/体积/构建口径见 `releases/VERSIONS-v1.1.11.md`）。

| # | 验收项 | 结果 | 证据 |
|---|--------|------|------|
| 1 | 宿主机闸门 | ✅ | `dart analyze app` → **No issues found!**；`tools/run-logic-tests.ps1` → **26/26 全部通过**（新增 `theme_specs_test`，26 断言：22 套唯一性/色值/对比度/亮度一致/默认映射/旧键迁移） |
| 2 | 双 flavor 构建 + 版本/签名 | ✅ | `aapt2 dump badging`：两包 **versionCode=123 / versionName=1.1.11**；`apksigner`：`450abf95…10b556`（与历史同证书，同签名覆盖保留数据）；pipoc 75,261,202 B / pipog 75,249,322 B |
| 3 | **22 套主题逐套真机检验（A11）** | ✅（平板） | 逐套切换 + 截图 22 张（`_scratch/theme-verify-2026-10-08/a11_*.png`）；3 张「主题签名板」拼图 + 1 张 22 宫格总览**逐张复核**：身份与编号逐一对上、无溢出/错位；官方 22 PiPoG 深色 **DARK** 生效 |
| 4 | 页面结构改版（主索引 §2） | ✅ | 聊天页两行标头（模型/思考 chips + 指标并入第 2 行）、输入框上方统计条移除（`PiUsageStatsBar` 删除）；引擎栏主题签名板（真实数据）；真机截图可见 |
| 5 | 字体资产 | ✅ | 11 族 OFL 字体入库（`app/assets/fonts/`，许可 `OFL-*.txt`）；真机抽检 04 Space Grotesk / 12 Newsreader / 13 Cinzel / 16 Righteous / 19 IBM Plex Mono 生效；中文走 Noto fallback 链 |
| 6 | 运行时可切换与迁移 | ✅ | 选择器 22 套分组网格 + 官方双亮度；旧 `theme.style` 迁移（warm→21 / cool→22）；重启后持久化（平板实测） |
| 7 | 未覆盖（如实） | ⚠️ | **手机侧（OPPO PMA110）按用户要求延后复验**（本轮仅平板）；逐主题**像素级还原不承诺**（按令牌级 + 签名特效验收，残余 TODO A11）；**MCP UI 未含**（阻塞 ISSUE-079，TODO A12） |

## 13. v1.1.12 引擎换代与 MCP UI 验收（ISSUE-079 + ISSUE-080 / phase-88，2026-10-08）

> 交付件：`releases/pipoc|pipog-v1.1.12-arm64-release.apk`（哈希/体积/资产三件套见 `releases/VERSIONS-v1.1.12.md`）。

| # | 验收项 | 结果 | 证据 |
|---|--------|------|------|
| 1 | 引擎资产换代（0.87.1→1.0.4，assetVersion 6→7） | ✅ | `pi.tgz` 9,224,210 B sha256 `b031b801…36c8b`；解包 5,780 文件 / 45,162,991 B；`engine_manifest.json` = `{"assetVersion":7,"piVersion":"1.0.4"}` |
| 2 | 本地 RPC 冒烟（无凭证探针） | ✅ | get_state / get_commands / get_available_models / thinking_levels / session_stats / entries / fork_messages / new_session / set_* 全返回合法 response；`switch_session.sessionPath`=成功；`set_model{provider,modelId}` 参数解析正确 |
| 3 | App 侧适配（字段漂移 + 新语义） | ✅ | `percentFromStats()`（1.0.4 移除 `contextUsage`）；`_handledNoRun()`（`disposition=handled` 不死等 `agent_settled`）；`models-store.json` 改 write-if-missing + 种子 `{}` |
| 4 | 真机换装链路（平板） | ✅ | 横幅「设备 6 / 内嵌 7」→「重装引擎资产」（进度「已解压 N 文件」）→ 横幅消失；**关于卡实时 `pi 1.0.4`**（内嵌 node 跑 `pi --version`） |
| 5 | 1.0.4 真机功能回归 | ✅（部分） | prompt 往返 `ok104on104`；**bash 工具卡**（`echo hello-pocket-99` → ✓ + 输出回执）；流式渲染；会话列表/新建/切换路径可用 |
| 6 | MCP UI 首版（ISSUE-080） | ✅（首版） | 设置「MCP 服务器」组 + 页面；`pi mcp list --json` 退出码 0；**UI 新增** `demo-ui`（卡片显示 codemode/全局/failed + 原始错误）；**UI 删除** → 空列表无残留；项目级 `.pi/mcp.json` 只读 |
| 7 | 闸门 | ✅ | `dart analyze` 0 问题；`tools/run-logic-tests.ps1` **27/27**（新增 `mcp_config_test`）；双 flavor 构建 + 覆盖 `releases/` |
| 8 | 未覆盖（如实） | ⚠️ | 手机侧延后；compact 回执 / 图片附件 / codemode 未在 1.0.4 复测；MCP 的 HTTP 新增与 OAuth 复制未真机验、进程级启停未接（TODO B11/B12） |

## 14. v1.1.13 设计稿组件级对齐第一期（phase-89，2026-10-08）

> 交付件：`releases/pipoc|pipog-v1.1.13-arm64-release.apk`（见 `releases/VERSIONS-v1.1.13.md`）。
> 起因：用户指出「当前 UI 与设计方案对比存在大量错误问题」——**如实认定为本方此前的范围收缩疏漏**：
> 只做了令牌级 + 背景/纹理特效，未做 `00-MASTER-INDEX` §2 要求的**组件级形态**。

| # | 验收项（对照设计稿） | 结果 | 证据 |
|---|--------|------|------|
| 1 | 聊天顶栏两行（§2.1）：会话名 + 路径 + `👥 智能体团队 (N)` + 复制 + ⋮ / chips + `上下文 x% · $y · n 条` | ✅ | 平板与手机真机截图（`_scratch/design-gap-2026-10-08/`、`_scratch/phone-2026-10-08/04_header.png`）；团队弹层三真实角色 |
| 2 | 工具卡（§2.1）：`[MCP] server · tool` 可读名 + `耗时 ✓` 徽标 + 折叠结果摘要 | ✅ | 平板真机 `bash · {…} · 0.0s ✓` + 摘要行（`06_card.png`） |
| 3 | 引擎栏（§2.1/§2.2）：MCP 活跃节点角标 + 四大动作键 | ✅ | 已加载卡片新增 `MCP 活跃节点 ×N`（配置数快读 + 活跃数惰性探测）；动作键齐备 |
| 4 | MCP 三页（`mcp_hub`/`mcp_drawer`/`mcp_oauth`） | ✅（部分） | hub 卡片 + 「＋ 添加 Server」+ 状态徽标、drawer 底部抽屉 + 「保存并重启引擎生效」、oauth 弹窗（设备码 + 复制 + 原生 `openUrl` 打开浏览器，失败降级）；**真实 OAuth 端点未验** |
| 5 | 设置页两级树（§2.3）：手机竖屏同样左导航 + 右卡片；分组「MCP 协议生态」 | ✅ | 手机真机截图（左导航 128dp + 右卡片 + 顶部签名模块） |
| 6 | 主题签名组件层：18 形态 × 22 主题（Win95 标题栏 / VU 表头 / 便当模块 / 巨型排印 / 硬投影 / 磷光 / Hero / 章节 / KPI / 矩阵 / 贴纸…） | ✅（3 形态实测） | 平板真机 01 便当 / 17 Win95 / 20 VU（`sig_combo.png`）；其余同一代码路径 |
| 7 | 闸门 | ✅ | `dart analyze` 0；逻辑测试 27/27；双 flavor 构建 + 覆盖 `releases/`（versionCode 125） |
| 8 | 未覆盖（如实） | ⚠️ | `00-MASTER-INDEX` §3 的 **220 张渲染图未逐张比对**；其余 15 形态未逐套截图；OAuth 真实端点；手机端 MCP 页「CLI 未返回置灰」已加双层超时护栏待复验（TODO A13） |

## 15. v1.1.15 设计稿组件级对齐第二期（phase-90，2026-10-08）

> 交付件：`releases/pipoc|pipog-v1.1.15-arm64-release.apk`（见 `releases/VERSIONS-v1.1.15.md`）。
> 方法：`UI-Design-Gemini/renders/` 共 **10 类视口 × 22 套 = 220 张**，本轮以 **bento 全套 10/10** 为基准逐张比对后整改。

| # | 验收项（对照渲染图） | 结果 | 证据 |
|---|--------|------|------|
| 1 | 引擎页首屏 = 该主题签名 KPI 条（三个视口都有：`tablet_wide_engine` / `tablet_portrait` / `phone_portrait_engine`） | ✅ | 平板 `10_crop.png`（pi 1.0.4/assetVersion 7、工具 ×8、会话 4、MCP ×0）；手机 `11_crop.png`（PiPoC CHAPTER 01） |
| 2 | 会话右栏「风格特色组件」= 签名条（替代与运行时卡重复的主题身份板） | ✅ | 平板 `11_pane.png`（签名条位于工作区卡与「连通性自检」按钮之间） |
| 3 | 平板四栏第 2 行指标 = 带标签胶囊 `上下文 0% / $0.00 / 0 条`（手机竖屏保持纯文本） | ✅ | 平板 `v114_combo.png` 中段；手机 `04_header.png` |
| 4 | 工具卡徽标 `执行成功 · 0.0s ✓`（平板）/ `1.7s ✓`（手机）；MCP 卡加 `入参:` 行 | ✅ | 平板 `11_card.png` |
| 5 | 会话栏右上角「＋ 新建」文字按钮 + `工作区 · <cwd>` 分组 | ✅ | 平板 `v114_combo.png` 上段 |
| 6 | 签名模块支持「标题 / 大值 / 副行」三行结构（**v1.1.15 时点实测副行 = `assetVersion 7`**、`内置工具集`） | ✅ | 同上（副行可见） |
| 7 | 缺陷修复：签名条 `stretch` 撞无界高度 ⇒ release 整页空白 | ✅ | 修复前 `09_engine_page.png`（空白）→ 修复后 `10_crop.png`（正常）；已写 `LESSONS.md` L24 + TROUBLESHOOTING Runbook |
| 8 | 缺陷修复：手机 MCP 页按钮置灰（根因=手机资产仍 assetVersion 5） | ✅ | 手机重装资产（5 → 内嵌 7，`17_crop.png`）后「添加 Server」菜单可弹出（`21_crop.png`） |
| 9 | 闸门 | ✅ | `dart analyze` 0；逻辑测试 27/27；双 flavor 构建 + 覆盖 `releases/`（versionCode 127；v1.1.14 产物已删除） |
| 10 | 未覆盖（如实） | ⚠️ | 其余 21 套风格的 210 张渲染图未逐张比对（同结构 + 各自签名形态）；18 形态实测 4 种；OAuth 真实端点未验（TODO A13） |

## 16. v1.1.16 手机侧全量回归收尾（phase-91，2026-10-08）

> 交付件：`releases/pipoc|pipog-v1.1.16-arm64-release.apk`（见 `releases/VERSIONS-v1.1.16.md`）。
> 背景：v1.1.15 修掉「手机资产仍是 assetVersion 5」后，手机端才具备完整回归条件（此前 MCP 页按钮置灰即由此而来）。

| # | 验收项 | 结果 | 证据 |
|---|--------|------|------|
| 1 | 手机引擎启动 | ✅ | `_scratch/phone-2026-10-08/22_crop.png`（按钮变「停止引擎」、pi 1.0.4 / assetVersion 7 / 上下文 0%） |
| 2 | 手机完整工具调用 | ✅ | `25_crop.png`：用户气泡 + 工具卡 + `phone-ok` 回执 + 助手回复 |
| 3 | 手机工具卡窄屏写法 | ✅ | `33_crop.png`：`bash · {…}` + `0.0s ✓` + 结果摘要（对齐 `*_phone_portrait_chat.png`） |
| 4 | 手机 MCP UI 新增（失败态如实） | ✅ | `26/27/28` 抽屉填写 → `30_crop.png`：`phone-demo` 卡片 + 「连接失败」徽标 + 原始 60s 超时错误 |
| 5 | 手机 MCP UI 删除 | ✅ | `31_crop.png` 确认框 → `32_crop.png` 空列表（设备无残留） |
| 6 | 多风格结构抽样（13 / 17） | ✅ | `_scratch/design-gap-2026-10-08/styles_4pane.png`：四栏结构与 bento 基准一致，差异仅在主题 chrome |
| 7 | 闸门 | ✅ | `dart analyze` 0；逻辑测试 27/27；双 flavor 构建 + 覆盖 `releases/`（versionCode 128）；两机均安装 |
| 8 | 未覆盖（如实） | ⚠️ | 220 张渲染图仅走查 bento 10/10 + 13/17 抽样；18 形态实测 4 种；OAuth 真实端点未验（TODO A13） |

## 17. v1.1.16 补验：18 种主题签名形态逐套真机扫描（phase-92，2026-10-08）

> 目的：把 `ui/theme_signature.dart` 的 18 种形态逐套真机渲染确认（此前仅 4 种）。**无代码改动**，纯验证。
> 设备：手机 `3B1647011PA00000`（主）+ 平板 `02888C1205441540`；版本 v1.1.16 / 128。
> 证据：`_scratch/signature-sweep/`（含 README 汇总表）+ `_scratch/design-gap-2026-10-08/sig_combo.png`。

| # | 验收项 | 结果 | 证据 |
|---|--------|------|------|
| 1 | 18 种签名形态真机全部可见且形态正确 | ✅ **18/18** | `phone_sweep.png`（02/10/13/14/22）、`phone_sweep_1.png`（02/03/04/05/06）、`phone_sweep_2.png`（07/08/09/11/16）、`sig_combo.png`（01/17/20）、`restore_phone_crop.png`（21） |
| 2 | 自定义绘制/非 `_tile` 的形态单独确认 | ✅ | `hero`（渐变 Hero 卡）/`kpi`（GROW 决策标签）/`dense`（等宽矩阵）/`mono`（绿点行）/`win95`（标题栏）/`vu`（表头 painter） |
| 3 | 真机数据仍为真实运行态 | ✅ | 各截图中 `pi 1.0.4`、`工具 ×8`、`MCP ×0`、`会话 6` 与引擎页一致（无编造遥测） |
| 4 | 装置状态恢复 | ✅ | 手机恢复 21 PiPoC（`restore_phone_crop.png`）；**平板恢复 21 PiPoC**（`t_theme_check_crop.png`：引擎页 `CHAPTER 01 · RUNTIME` 条 + 暖白配色）；两机坐标已重新标定（见 `_scratch/signature-sweep/README.md`） |
| 5 | 未覆盖（如实） | ⚠️ | 220 张渲染图仍只走查 bento 全套 + 13/17 四栏抽样；OAuth 真实端点未验（TODO A13 第三期） |

## 18. v1.1.18 用户实测四类 UI 问题修复（phase-93，2026-10-08）

> 用户带批注截图（基于 v1.1.12，仅用于指明问题区域）反馈四类问题 + 一项表头要求。
> 交付件：`releases/pipoc|pipog-v1.1.18-arm64-release.apk`；证据目录 `_scratch/ui-fix-2026-10-08/`。

| # | 反馈 | 处理 | 真机验证 |
|---|------|------|----------|
| 1 | **红圈**：底部「停止引擎」被平板导航条彻底挡住、拖不到底 | 根因 = `SafeArea(bottom:false)` 且无 `viewPadding.bottom` 补偿；改为**背景铺满、内容让位** | ✅ `04_pane_bottom.png`（四按钮全在导航条上方）、`02_bottom_s.png`（引擎页底）、设置页底同样可达 |
| 2 | **黄圈**：当前对话缺少设计稿同款突出显示 | 会话改**卡片**；当前项 = 软强调底 + 强调描边 + **左侧 5px 强调条** + 加粗标题 + 卡片内工作区行（对照 `render_sessions.png`） | ✅ `05_crop.png`（`hi` 当前会话）、`07_crop.png` |
| 3 | **绿圈**：聊天页该区域「完全错误」 | 对照 `render_enginepane.png`：运行时 / 已加载(`MCP 节点 ×N`) / 工作区 / **签名条** / 四按钮；v1.1.12 的身份板已于 v1.1.15 删除 | ✅ `01_chat_s.png` + `04_pane_bottom.png` |
| 4 | **表头**：引擎页与设置页应有主题化数据表头 | 引擎页 v1.1.15 已有；设置页签名条放开到**所有宽度** | ✅ `08_top_s.png`（平板设置页顶 = 章节条 + 会话 5）、`06_top_s.png`（手机/平板） |
| 5 | **紫圈**：图标「未按当前主题深色处理」 | 顶栏图标走 `PiIconButton → PiTokens.text2`（主题感知）；浅色/深色实测均可读 ⇒ **未复现**，回问用户（TODO A14） | ⚠️ `09_header.png`（PiPoG 深色可读）、`06_top_s.png`（PiPoC 浅色可读） |
| 6 | 闸门 | — | ✅ `dart analyze` 0；逻辑测试 27/27；双 flavor 构建 + 覆盖 `releases/`（versionCode 130）；两机安装 |

## 19. v1.1.20 PiPoC 方案像素级对齐（phase-94，2026-10-08）

> 用户要求「像素级复刻」，以 PiPoC（21）为样例逐处批注；对照 `renders/pipoc_*.png` 整改。
> 交付件：`releases/pipoc|pipog-v1.1.20-arm64-release.apk`。

| # | 批注项 | 处理 | 对照渲染图 | 结果 |
|---|--------|------|-----------|------|
| 1 | 设置页顶部「完全不对」 | 顶部改为**遥测三格条**（`PiPoC 遥测` + `3 智能体活跃` + RPC 延迟/APP 内存/MCP 生态） | `pipoc_tablet_portrait.png` | OK `_scratch/pixel-2026-10-08/03_top.png` |
| 2 | 引擎页顶部「完全不对」 | 同上（引擎页首屏遥测条） | `pipoc_tablet_wide_engine.png` | OK `cmp_engine.png` |
| 3 | 引擎页芯片「背景色完全不对」 | 计数芯片浅底；`MCP 服务 ×N` 强调实底（0 不渲染）；`信任已开启` 移入卡片标题行 | 同上 | OK `cmp_engine.png` |
| 4 | 聊天右栏「每行右对齐、不要换行」 | 运行时行单行 + 值右对齐 | `pipoc_tablet_wide_4pane.png` | OK `compare_chat.png` |
| 5 | 聊天右栏签名槽「完全不对」 | 改遥测条 | 同上 | OK 同上 |
| 6 | 输入区「没贴紧底部」 | 底边距 14→4；回底入口移到输入框上方 | 同上 | OK 同上 |
| 7 | 首行图标「图案/背景都不对」 | 团队胶囊 + 强调色方块徽标；复制图标改双页图形 | 同上 | OK 同上 |
| 8 | rail 图标「压根不对」 | 图标装入圆角方块（选中=主题浅底方块+主题色） | 同上 | OK 同上 |
| 9 | 导航项 | `MCP 协议生态` 加 `NEW` 徽标 + `(1.0.4)` 副行 | `pipoc_tablet_portrait.png` | OK |
| 10 | 数据真实性 | 遥测值为**真实测量**（RPC 往返 / 进程 RSS / MCP 数），**不复刻渲染图演示值**（D20） | `VERSIONS-v1.1.20.md` §3 | 注意：与稿中演示值不同（有意） |

## 20. F2 工具暴露管理（ISSUE-082，phase-119，2026-10-09，v1.2.1 / 190）

> 范围 = MCP **4 级** `exposure`（第五级 `model-only` 真机拒绝）+ 服务器级/工具级 `toolExposure`，
> 读写均**直读/直写** `<pihome>/mcp.json`（归口 `SettingsManager`）。交付件 `releases/pipocket-v1.2.1-arm64-release.apk`。

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 纯函数保留其他字段 | 逻辑测试（command/args/env/headers/description/timeout/其他服务器/顶层键） | ✅ |
| 2 | 写回语义对齐 pi | `codemode` 写非覆盖项 ⇒ 删键；别名归一；缩进保留 | ✅ |
| 3 | 失败闭合 | 未知服务器 / 非法值（含 `model-only`）/ 坏 JSON ⇒ 抛错不落盘 | ✅ |
| 4 | 真机写入生效 | 抽屉改 `deferred` + 覆盖 `special_tool=hidden` ⇒ 卡片 `deferred · 工具级覆盖 ×1` | ✅ `_scratch/f2-verify-2026-10-09/j_card.png` |
| 5 | **pi 自身回读** | `pi mcp list --json`：`"exposure": "deferred"` + `"errors": []` | ✅ `k_diag.png` |
| 6 | 持久 | 引擎重启 + 页面重载后重开抽屉，覆盖仍在；保存按钮 disabled | ✅ `l_sheet2.png` / `ui20.xml` |
| 7 | 设备还原 | 删除探针服务器 ⇒ 回到「未配置 MCP 服务器」 | ✅ `m_clean.png` |
| 8 | 闸门 | analyze 0 / 逻辑测试 28-28 文件 / 单包构建 / 装机 / 非白比 ≫0 | ✅ |
| — | **未验证（不计 PASS）** | `toolExposure` 的**生效**暴露（无可用 MCP 端点）；通配式真机匹配；手机侧装机 | ⚠️ |

## 21. F3 会话命令面补齐（ISSUE-083，phase-120，2026-10-09，v1.2.2 / 191）

> 范围 = 本地命令 `/import <会话文件.jsonl>`（导入并切换）与 `/tree`（会话树只读概览），两条均**零模型调用**。
> 交付件 `releases/pipocket-v1.2.2-arm64-release.apk`。

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | `/tree` 真实载荷 | 空会话：条目 2 / 端点 1 / 分叉点 0 / 当前分支 2 | ✅ `_scratch/f3-verify-2026-10-09/a_tree_empty.png` |
| 2 | `/import` 成功 | 标题=首条消息、头 `3 条`、`$0.00`、回执含会话 id 与落位路径 | ✅ `d_import.png` |
| 3 | `/tree` 有分支 | 含分叉 fixture：条目 4 / 端点 2 / 分叉点 1 / 当前分支 3 / 旁支 1 | ✅ `e_tree_fork.png` |
| 4 | 失败闭合 | 文件不存在 ⇒ `✘ 导入失败：文件不存在：…` | ✅ `f_import_fail.png` |
| 5 | 跨工作区导入 | 头部路径 → `…/0/Download`；回执「工作区：…（已同步）」 | ✅ `h2_cross_ws.png` |
| 6 | 列表可见性 | 导入会话置顶且标为当前 | ✅ `g_sessions.png` |
| 7 | 闸门 | analyze 0 / 逻辑测试 29-29 文件 / 单包构建 / 装机 / 非白 ≫0 | ✅ |
| 8 | 设备还原 | 探针会话删除（页面命中 0）+ fixture 删除 + 工作区切回 | ✅ `i_clean.png` |
| — | **未验证（不计 PASS）** | 重名 `-2` 真机分支、相对路径分支、超大会话 `/tree` 耗时、手机侧装机；TUI 就地切分支不可达（设计限制） | ⚠️ |

## 22. F4 资源管理 UI（ISSUE-084，phase-121，2026-10-09，v1.2.4 / 193）

> 范围 = 设置页「扩展与技能」组新增**只读**资源页：技能 / 提示模板 / 主题的清单 + 原文查看 + 空态指引。
> 交付件 `releases/pipocket-v1.2.4-arm64-release.apk`（v1.2.3/192 为中间构建，已删）。

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 清单与 pi 命令表逐条对应 | skills 1 / prompts 1 / themes 1（名称/来源/描述/路径） | ✅ `_scratch/f4-verify-2026-10-09/b_resources_clean.png` |
| 2 | 原文可读 | 技能抽屉显示 SKILL.md 逐字内容（frontmatter + 正文） | ✅ `c_skill_source.png` |
| 3 | 空态指引 | 三节各给目录与命名规则；主题节标注「未经验证」 | ✅ `e_empty.png` |
| 4 | 假路径缺陷修复 | 主题条目按**实际目录**给路径；未传 dir ⇒ 显示「未给出路径」 | ✅ 对照 `a_resources.png`（v1.2.3 假路径） |
| 5 | 闸门 | analyze 0 / 逻辑测试 30-30 文件 / 单包构建 / 装机 / 非白 ≫0 | ✅ |
| 6 | 设备还原 | 三个路径列表回 0 项、`/sdcard` 样例删除 | ✅ `c3/c5/c7` |
| — | **未验证（不计 PASS）** | themes 生效性（UNKNOWN）、`enableSkillCommands` 门控、项目级目录、写入能力（F4b）、手机侧装机 | ⚠️ |

## 23. F5 输出侧图片渲染（ISSUE-085，phase-122，2026-10-09，v1.2.5 / 194）

> 范围 = 工具结果 / 消息内容里的 image 块渲染（分类器、图像生成、虚拟模型在 pi 侧分别属 codemode 沙箱与扩展 API，
> App 侧不可直接做，只消费结果）。交付件 `releases/pipocket-v1.2.5-arm64-release.apk`。

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 真实图片块取证（零成本） | 假 key + 本地 mock ⇒ pi 真调 `read` 读 PNG ⇒ 会话第 7 条 entry 含 `image/png` 块（base64 2,236 字符） | ✅ `_scratch/f5-verify-2026-10-09/session_raw.jsonl` |
| 2 | A/B：修复前 | v1.2.4 导入同一会话 ⇒ 工具卡只有 `Read image file [image/png]` 文本 | ✅ `a_before_v124.png` |
| 3 | A/B：修复后 | v1.2.5 导入同一会话 ⇒ **图片渲染** + caption `图片 · image/png · 约 1.6 KB` | ✅ `b_after_v125.png` |
| 4 | 放大交互 | 点图 ⇒ 弹窗（InteractiveViewer）+ caption | ✅ `c_zoom.png` |
| 5 | 纯层语义 | 图片块解析两条路径；`contentText` 语义不回归（回显去重） | ✅ 单测 16 断言 |
| 6 | 闸门 | analyze 0 / 逻辑测试 30-30 / 单包构建 / 产物双次哈希+zip 校验 / 装机 / 非白 ≫0 | ✅ |
| 7 | 设备还原 | 探针会话删除、fixture 删除、工作区切回、mock kill | ✅ |
| — | **未验证（不计 PASS）** | codemode 内 `generateImages()/classify()` 端到端（需真实图像凭证 ⇒ 计费）、大图解码性能、虚拟模型条目显示、手机侧装机、实时路径真机 | ⚠️ |

## 24. F6 Pi Packages 选型 + 安全评估（ISSUE-086，phase-123，2026-10-09，v1.2.6 / 195）

> 范围 = 生态包**选型清单与判据**（结论：本批不预装任何第三方包）+ **安全评估**（回源 pi 1.0.4 安装/加载机制）
> + 唯一代码改动：安装确认框**安全提示**。交付件 `releases/pipocket-v1.2.6-arm64-release.apk`。

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 安全提示可见 | 确认框逐字含四行（安装即代码 / npm 脚本会执行 / 能读写私有目录含凭证 / 无签名与来源校验） | ✅ `_scratch/f6-verify-2026-10-09/a_install_warning.png` |
| 2 | 知情式按钮 | 按钮为「我已了解，安装」 | ✅ 同上（uiautomator `ui3.xml`） |
| 3 | 未执行安装 | 点「取消」退出；`packages` 仍 0 项；无残留 node 进程 | ✅ `ui6.xml` |
| 4 | 选型落地 | 五判据逐条结论写入 RESEARCH R17 + ISSUE-086 §3；结论=不预装 | ✅ |
| 5 | 闸门 | analyze 0 / 逻辑测试 30-30 / 单包构建 / 产物双次哈希+zip / 装机 / 非白 0.9997 | ✅ |
| — | **未验证（不计 PASS）** | 待评三项可用性（U14）、未做真实安装/卸载演练、手机侧装机 | ⚠️ |

## 25. A5 会话类 RPC 成功位校验（ISSUE-075 同族，phase-124，2026-10-10，v1.2.7 / 196）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 五处补校验 | `exportHtml`/`forkPoints`/`forkFrom`/`cloneSession`/`renameCurrent` 均走 `_ensureRpcOk`，且**先校验后副作用** | ✅ 契约断言 19 条 |
| 2 | 失败可见（真机） | 停引擎后「克隆」⇒「克隆失败：引擎未运行」；「导出 HTML」⇒「导出失败：引擎未运行」 | ✅ `_scratch/a5-verify-2026-10-10/` |
| 3 | 闸门 | analyze 0 / 逻辑测试 30-30 / 单包构建 / 产物双次哈希 + zip / 装机 1.2.7 | ✅ |
| 4 | 引擎恢复 | 验证后引擎复检为运行中（按钮显示「停止引擎」） | ✅ |
| — | **未验证（不计 PASS）** | 「引擎运行中 pi 回 `success:false`」真机样本未构造；`cancelled:true` 未区分 | ⚠️ |

## 26. A1 空会话首条实跑（ISSUE-068 收尾，phase-124，2026-10-10，v1.2.7 / 196）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 出厂不留默认模型 | 设置页「默认供应商 / 模型」=「（未设置 · 由引擎按可用凭证自动选择）」 | ✅ `_scratch/a1-verify-2026-10-10/ui2.xml` |
| 2 | 空会话首条不 410 | 空会话（0 条）首条消息 ⇒ 回复 `A1CHECKOK`，无错误卡 | ✅ `a1_run.png`（非白 0.9991） |
| 3 | 根因消除（回源） | 随包资产 `dist/core/model-resolver.js:40` = `"opencode-go": "kimi-k3"` | ✅ |
| 4 | 成本受限 | **1 次**真实调用，会话列表 `<$0.01` | ✅ |
| — | **未验证（不计 PASS）** | `kimi-k3` 在该网关实际可用性（未配该供应商凭证）；A1 候选处置 ② 仍未拍板 | ⚠️ |


## 27. ISSUE-087 工具卡失败态徽标（phase-125，2026-10-10，v1.2.8 / 197）

> 发现方式：A12/B11 MCP 探针顺带挖出（`isError:true` 的回执顶着绿色「执行成功」）。同批完成 A12 残余/B11 的引擎级验证。

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 失败分支存在且顺序正确 | `_badge()` 读 `widget.isError`，失败分支在成功字面量**之前**，用 `t.errBg`/`t.errText`，文案含「执行失败」 | ✅ 11 条契约断言 |
| 2 | 页面接线 | `chat_page.dart` 传 `isError: b.isError` | ✅ 契约断言 |
| 3 | 真机 A/B | 同一 hidden 会话：v1.2.7「执行成功 ✓」⇒ v1.2.8「**执行失败 ✗**」 | ✅ `_scratch/a12-mcp-probe-2026-10-10/b_*.png` / `c_*.png` |
| 4 | 无回归 | direct 会话在 v1.2.8 仍「执行成功 ✓」 | ✅ `d_after_v128_direct_ok.png` |
| 5 | 闸门 | analyze 0 / 逻辑测试 **31/31** / 单包构建 / 产物双次哈希 + zip / 装机 1.2.8 | ✅ |
| 6 | MCP 启停语义（同批） | `direct` ⇒ list+call；`hidden` ⇒ 仅 initialize、调用 `not found` | ✅ 引擎日志 + 会话文件 |
| 7 | 入参条（同批） | 真实 MCP 名渲染 `[MCP] mcpmock · echo_text` + `入参: {…}` | ✅ `a_mcp_card_direct.png` |
| — | **未验证（不计 PASS）** | 其它失败形态（bash 非零退出等）未逐例取样；折叠摘要行未加错误色（未拍板）；HTTP 新增/OAuth 复制无端点未验 | ⚠️ |


## 28. ISSUE-088 带附图消息重复气泡 + B12 图片附件真机（phase-126，2026-10-10，v1.2.9 / 198）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 根因定位 | 回显去重为精确比对；pi 追加 `[Image: …]` 导致失配 | ✅ 代码 + 引擎注记原文 |
| 2 | 修复正确性 | `_matchPendingEcho` 精确优先；仅 `[Image: …]` 追加段前匹配；2 条负例不被误吞 | ✅ 7 条纯逻辑断言 |
| 3 | 真机 A/B | v1.2.8 两条气泡 ⇒ v1.2.9 一条气泡 | ✅ `_scratch/paid-round-2026-10-10/` |
| 4 | B12 图片附件 | 附图 → 视觉模型回复**图内文字**（两轮均只存在于图内） | ✅ `a_vision_reply.png` / `c_after_v129_reply.png` |
| 5 | 图像输入限制吻合 | pi 注记 1335×2000 ↔ 目录 max 2000×2000 | ✅ |
| 6 | F5 图像生成判定 | 35 模型 `type` 全为 `chat` ⇒ 无 `image`/`classifier` 模型 ⇒ 能力阻塞（非预算） | ✅ `rpc_models3.jsonl` |
| 7 | 闸门 | analyze 0 / 31-31 / 单包构建 / 产物双次哈希 + zip / 装机 1.2.9 | ✅ |
| — | **未验证（不计 PASS）** | A3（>20k 会话 stall，预估 $0.02–0.1，未做）；回复正文字号偏小未判定；手机侧 A11 停在中途 | ⚠️ |


## 29. B15 compact 诊断开关 + A3 收尾（phase-127，2026-10-10，v1.2.10 / 199）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 开关可见可用 | 设置→压缩与重试 有「compact 诊断帧（diagCompactFrames）」；真机可开、离开再回仍为开 | ✅ `_scratch/a3-diag-2026-10-10/` |
| 2 | 写盘口径正确 | 写 `engine_args.json` **顶层键**、关删除、不塞 `args`；引擎侧仍以 `== true` 为准 | ✅ 13 条契约断言 |
| 3 | 诊断帧真的落盘 | 引擎日志出现 `[diag →] type=compact` + `[diag ←] compaction_start/end` | ✅ 真机截图 |
| 4 | A3 端到端时间差 | 请求→首帧 **12.68 ms**；请求→完成 **7,206 ms（7.2 s）**（~30.6k tokens 手动压缩） | ✅ |
| 5 | stall 判定 | 本轮**未复现**（压缩成功完成并产出摘要）；上一轮「≥11 分钟无回执」因无帧不能作为证据 | ✅ 如实标注 |
| 6 | 过时文案 | 「批次3后排期」已删，改为「已可附图/文件 + 上限 2000×2000/4.5 MB」 | ✅ |
| 7 | 闸门 | analyze 0 / 逻辑测试 **32/32** / 单包构建 / 产物双次哈希 + zip / 装机 1.2.10 | ✅ |
| 8 | 设备还原 | 诊断开关 OFF、**自动压缩复原 ON**、引擎重启生效、探针会话与临时文件删除 | ✅ |
| — | **未验证（不计 PASS）** | 跨供应商对照与 abort 样本未做；诊断帧未落 RPC response（无 `elapsedMs`）；首次导入不刷新根因未定位 | ⚠️ |


## 30. ISSUE-089 脱敏漏口 + A3 跨供应商/中止样本（phase-128，2026-10-10，v1.2.11 / 200）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 三类真实标识被打码 | `ak-fcqugx…`／`org-038d…`／`wrk_01M2…` 均不出现；只留前缀形态 | ✅ 单测 11 断言 |
| 2 | 不误伤正常文本 | `compaction_start`／`user-agent`／`key-value pairs ok` 原样 | ✅ 3 条负例 |
| 3 | 真机诊断包无泄露 | 导出包 36,574 字节：三处标识全 False、打码形态全 True | ✅ |
| 4 | 跨供应商对照 | deepseek 成功 7,206 ms；kimi 807 ms 429；qwen 1,039 ms 429 | ✅ 诊断帧截图 |
| 5 | 客户端中止有痕 | `aborted:true` + `Compaction cancelled` + `elapsedMs=7078` + 引擎退出 code=143 | ✅ |
| 6 | 闸门 | analyze 0 / 32-32 / 单包构建 / 产物双次哈希 + zip / 装机 1.2.11 | ✅ |
| 7 | 设备还原 | 诊断帧 OFF、自动压缩 ON、探针会话与 107 个临时文件删除 | ✅ |
| — | **未验证（不计 PASS）** | `AKIA…`/`AIza…` 等无分隔符标识未覆盖；App 侧压缩期间无停止按钮（用户中止路径不可达） | ⚠️ |


## 31. ISSUE-090 会话统计状态条 + 面板（phase-129，2026-10-10，v1.2.12 / 201）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 与提示同行 | 状态条 `[933,2036][1513,2086]` 与提示 `[1533,2041][2398,2081]` 同行（dump 实测） | ✅ |
| 2 | 状态条格式 | `N 轮 · M 步 · K tok/s` + `X tok · 缓存命中 Y%`（缺项 `—`） | ✅ 真机两种会话 |
| 3 | 面板两段内容 | 会话统计（6 项）+ Token 用量（6–7 项）与截图一致 | ✅ 截图 |
| 4 | 口径正确 | 需求截图两处算术恒等式独立成立；缓存命中率公式回源 TUI | ✅ 36 断言 |
| 5 | 缺数据不猜 | 历史/导入会话时延类全 `—`，并有面板说明 | ✅ |
| 6 | 闸门 | analyze 0 / 逻辑测试 **33/33** / 单包构建 / 产物双次哈希 + zip / 装机 1.2.12 | ✅ |
| — | **未验证（不计 PASS）** | 「步」口径是否与 pi TUI 完全一致；`tool_execution_start` 配对率；手机窄屏截图 | ⚠️ |


## 32. ISSUE-090 收口 + A10 横屏补测（phase-130，2026-10-10，v1.2.13 / 202）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 手机也显示副串 | `compact` 时显示短副串 `1.6M tok · 95.2%`（省标签不省数值） | ✅ 纯逻辑断言 + 代码 |
| 2 | 「步」口径明确 | 面板标签「轮次 · 步数（模型推进）」 | ✅ |
| 3 | A10 横屏几何 | 视口 2014 px；折叠内层 280 px ⇒ **13.9%**；展开可见 424 px ⇒ **21.1%**（内容口径 47.2%） | ✅ dump 实测 |
| 4 | A10 横屏回顶 | 卡外起点回顶 ⇒ 4 锚点精确回到顶态（1050/1545），**两次复现** | ✅（折叠态） |
| 5 | 闸门 | analyze 0 / 33-33 / 单包构建 / 产物双次哈希 + zip / 装机 1.2.13 | ✅ |
| — | **未验证（不计 PASS）** | A10 **展开态**行为判据（本轮展开动作未生效）；Test A（起点在卡内 ⇒ 外层零位移）两次起点在卡外；「步」与 pi TUI 逐字对齐（其标签不在随包资产内） | ⚠️ |


## 33. A6 立项：ISSUE-091 prompt 级失败不落盘（phase-131，2026-10-10，v1.2.13 / 202，无代码改动）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 新 issue 含三要素 | ISSUE-091 有「做什么 / 验收标准 / 被什么阻塞」三段 | ✅ |
| 2 | 如实标「实测未达成」 | 明确写出 ISSUE-034「错误行落盘」验收**至今未达成** | ✅ |
| 3 | 登记非自检类失败 | 三类真实样本逐一对照引擎日志（429 / 诊断面开启后 / App 侧 RPC） | ✅ 本次会话实测 |
| 4 | 新边界 | 指出诊断面**只覆盖 compact/abort** ⇒ 对话级失败无取证路径 | ✅ |
| 5 | 不改代码 | 本批无 `app/lib` 改动（用户 2026-09-29 结论优先） | ✅ 0 文件 |
| — | **未验证（不计 PASS）** | 工具级失败是否落引擎日志（未做日志对照）；流式中断未取样；扩诊断帧类型后的日志量未评估 | ⚠️ |


## 34. A10 补齐两个空白格（phase-132，2026-10-10，v1.2.13 / 202，无代码改动）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 展开内层真实高度 | 到底态卡完整可见时实测 **950 px = 380 dp**（此前为推导） | ✅ |
| 2 | Test A：起点在卡内 ⇒ 外层零位移 | 起点取卡内 bounds，回顶方向 ×2 ⇒ 外层锚点与到底态**全同** | ✅ |
| 3 | Test B：展开态可正常回顶 | 卡外起点 ×10 ⇒ 锚点精确回到顶态（1050/1545），**第三次复现** | ✅ |
| 4 | 方法学回写 | 「展开态跨重启保留」+ 形态判据改用**卡高度**（标记文本 `收起日志` 不是可靠判据） | ✅ |
| — | **未验证（不计 PASS）** | 该位置**内层已无滚动空间** ⇒ 「内层真的滚了」的同帧证据在横屏未复现（竖屏有） | ⚠️ |


## 35. A12 残余：HTTP MCP 通道 + OAuth 登录（phase-133，2026-10-10，v1.2.13 / 202，无代码改动）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | HTTP 通道走完协议 | host 日志依次出现 initialize / notifications/initialized / tools/list / tools/call | ✅ |
| 2 | 真实回执 | 会话文件含 `MCPHTTP:A12PROBE` + `"isError":false` | ✅ |
| 3 | HTTP 的 hidden 语义 | 只 initialize + DELETE；会话文件 `not found` + `"isError":true` | ✅ |
| 4 | OAuth 发现与授权 URL | 401 → RFC 9728 → RFC 8414 → DCR → PKCE(S256)+state+resource 授权 URL | ✅ |
| 5 | 配置形状 | `pi mcp add --url` 落盘为 `{url, exposure}`（无 `type`） | ✅ |
| — | **未验证（不计 PASS）** | App UI「登录」点击（需写用户 `mcp.json`）；OAuth 成功态（token 后调用）；实时链路 | ⚠️ |


## 36. A11 手机侧 22 套主题复核（phase-134，2026-10-10，v1.2.13 / 202，无代码改动）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 22 套逐套应用 + 截图 | 01–22 各一张 `theme-NN.png`，坐标 dump 现算（找不到瓦片即 FAIL） | ✅ 22/22 |
| 2 | 无空白页 | 非白比全部 ≥ 8%（实测 16.0%–100%） | ✅ |
| 3 | 主题确实换色 | 互异主色签名 ≥ 12（4×4 分块量化） | ✅ 21 个 |
| 4 | 编号↔名称一致 | 22/22（瓦片 desc 全表 + 13 套应用后字段直接证据） | ✅ |
| 5 | 暗色主题正确 | 09/14/17/18/20 非白 100%，均值色与主题名相符；09、17 目视无溢出错位 | ✅ |
| 6 | 用户主题还原 | 还原为 **21 = PiPoC 暖白典雅** 并复检 | ✅ |
| — | **未做（不计 PASS）** | 拼图/22 宫格总览；「令牌 vs 渲染」差异清单；9 套应用后字段未同屏（身份为构造性证据） | ⚠️ |


## 37. 平板端全量交付闭环（phase-131，2026-10-10，v1.2.14 / 203）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | A19 残余 · 18 aurora | 有定性结论（缺陷 or 表现差异）且不改码时有依据 | ✅ 表现差异（motif/glow 强度），需新机制才可逼近稿 |
| 2 | A19 残余 · 19/20 页头底 | 3 框/横带中位重取 → 定性 | ✅ 19 = `PiMotif.hazard` 斜纹带（chrome 差异）；20 Δ6 公差内 |
| 3 | A19 残余 · 22 暗变体 | 稿 ↔ 机逐元素 Δ 表 | ✅ rail/pane/页头/输入/引擎栏页头 Δ0；3 处不符已修（见 #4） |
| 4 | 三处「实底强调块」按稿 | 稿侧扫描 + 真机改前/改后 Δ | ✅ 引擎栏徽标 19/20/21/22 = Δ0/Δ3/Δ0/Δ2；模型键 22 Δ0；胶囊 22 Δ0；工具卡徽标 Δ0 |
| 5 | 无回归 | 非 pipog 主题三值等价 + 抽检 3 套 Δ0–7 | ✅ 19 Δ0 / 21 Δ0 / 20 Δ1–7 |
| 6 | 主题选择器标定 | 22 卡坐标 + 分段控件坐标可复现 | ✅ `tools/r2_themes.py` |
| 7 | 功能面零成本回归 | `/tree`、`/import`（含跨工作区）、工具卡 + 入参条、**F5 图片渲染（目视）**、失败态、统计条、会话菜单、删除、MCP hub、B15 开关读写、资源页 | ✅ 各项有真机证据（`_scratch/tablet-closeout-2026-10-10/README.md` §4） |
| 8 | 整页非白比 | 横/竖各主要页面 > 0 | ✅ 24/24（最小 0.0732） |
| 9 | 闸门 | analyze 0 + 逻辑测试全绿 + 单包构建 + 产物三处同哈希 + 装机 | ✅ 33/33；`55278AE7…BA75` |
| 10 | 设备还原 | 探针会话/文件清零、工作区与主题回原、开关回默认、自动旋转恢复 | ✅ |
| — | **未验证（不计 PASS）** | MCP「新增/删除 Server」UI 本轮未重跑；引擎栏工作区卡刷新（ISSUE-092，待拍板）；导出 HTML 回执文本未捕获；重命名/克隆/分叉只验菜单项；04/15 徽标套内专色残差；18 glow 机制；22 亮变体无稿 | ⚠️ |


## 38. ISSUE-092 修复：切换会话即同步工作区（phase-132，2026-10-10，v1.2.15 / 204）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 切会话同步工作区 | 目标会话头行 cwd ≠ 当前工作区 ⇒ 写 `WorkspaceManager.setCurrentPath` + `EngineService.cwdOverride` + `_enteredPath` | ✅ 源码契约 + 真机 |
| 2 | 同屏一致（修复判据） | 聊天页头（`cwdOverride`）与引擎栏「工作区」卡（`currentPath`）尾两段逐字相同 | ✅ `op18` 四阶段 PASS（含「工作区=Download 时切到 default 组会话 ⇒ 两处同变 default」） |
| 3 | `/cd` 与 `/import` 不回归 | `/cd` 双向一致；`/import` 回执仍带「（已同步）」 | ✅ `op18` ①②④；源码契约断言 `curBefore` |
| 4 | 同值不抖 | 纯函数 `workspaceToSync` 对 null/空/同值返回 null（不写、不刷） | ✅ 9 条纯函数断言 |
| 5 | 卡片刷新接线 | 引擎页订阅/退订 `sessionChanged`；`refreshWorkspace()` 重取；`refresh()` 复用 | ✅ 契约断言 |
| 6 | 闸门 | analyze 0 + 逻辑测试 34/34 + 单包构建 + 装机 + 产物三处同哈希 | ✅ `383DBD30…0F84` |
| — | **未验证（不计 PASS）** | 引擎**进程实际 cwd** 的独立回读（缺零成本只读命令）；`renameSession` 跨工作区瞬时双切样本；手机侧装机 | ⚠️ |


## 39. 批次 A：真实付费 API 真机验证（phase-133，2026-10-10，v1.2.15 / 204，无代码改动）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 真实对话 E2E | 真 provider（非 mock/导入）逐字回复 + 真实统计条数值 | ✅ `PA1OK`；`1 轮 · 1 步 · 9 tok/s · 1.8k tok · 86.6%` |
| 2 | 真实工具调用 E2E | 真实 bash 工具卡 + 入参条 + accent 徽标 + 输出哨兵 | ✅ `echo PA2TOOLOK` → `PA2TOOLOK`；`2 轮 · 3 步 · 5.5k tok · 89.3%` |
| 3 | 视觉输入贯通 | 回复**只存在于图内**的串 | ✅ `PA3VISIONOK`（vision 模型下）；文本模型下**未送达**（见 #4） |
| 4 | 附件能力校验 | 文本模型附图应有提示/阻断 | ⚠️ **未做**（现状静默降级）⇒ 立项 **ISSUE-093**（待拍板） |
| 5 | A3 端到端时间差 | 请求→首帧 / 请求→完成 + 是否 stall | ✅ 30.6k **10.6 ms / 4,482 ms**；≈63k **10.5 ms / 4,702 ms**；均 `success:true`，**未复现 stall** |
| 6 | 花费控制 | ≤ 用户批准上限 | ✅ 实际 ≈$0.02（上限 $0.10） |
| 7 | 设备还原 | 探针会话/夹具清理、诊断开关回默认 | ✅ |
| — | **残余（不计 PASS）** | stall 原始触发条件未定位（v1.2.9 观测不可复现）；跨供应商对照仅 429 失败样本；ISSUE-093 未修 | ⚠️ |


## 40. ISSUE-093 修复 + 批次 B 真实失败态/中止（phase-134，2026-10-10，v1.2.16 / 205）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 文本模型附图应提示 | 弹窗含「当前模型不支持图像输入」+ 一键切换项 | ✅ `shots/pb1_01_dialog.png` |
| 2 | 取消不添加 | 取消后待发送附件为空 | ✅ |
| 3 | 一键切换生效且不丢附件 | 模型键变为支持图像者 + 附件芯片仍在 | ✅ `deepseek-flash` + `pa3pic.png · 5KB` |
| 4 | 切换后真能读图（不回归） | 回复**只存在于图内**的串 | ✅ `PA3VISIONOK`（1 次真实调用 ≈$0.001） |
| 5 | 文案如实 | 不支持分支不再写「已作为视觉输入」 | ✅ 纯函数断言 + 契约测试 |
| 6 | 真实 provider 失败归因 | 错误卡给可执行动作、非兜底 | ✅ `⚠ 402 · 余额不足` + 「前往供应商设置 →」（未计费） |
| 7 | 真实中止 | 标题/正文可读且不落兜底 | ⚠️ 标题 `⚠ 已中止` ✓ / **正文仍 `请求失败。`** ⇒ **未达成**（登记待拍板） |
| 8 | 闸门 | analyze 0 + 测试全绿 + 单包构建 + 装机 | ✅ 35/35；`E177810C…B613` |
| — | **未验证（不计 PASS）** | `httpIdleTimeoutMs` 超时样本；中止后正文的「已中断」标记；目录取不到时的提示策略 | ⚠️ |


## 41. B4 修复 + 批次 C 端到端（phase-135，2026-10-10，v1.2.17 / 206）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 中止类正文不落兜底 | 错误卡正文可执行、无 `请求失败。` | ✅ 「已按你的要求中止…」+ 明细 `Request was aborted` |
| 2 | 中止关键词族 | aborted/cancelled/canceled/terminated/已中止/已取消 | ✅ 16 条断言（含顺序回归） |
| 3 | codemode 端到端 | 模型发起 codemode → **脚本内调 bash** → 输出哨兵 | ✅ 入参 `tools.bash({command:"echo CODEOK"})` → `CODEOK` |
| 4 | tool_search 端到端 | 工具卡执行 + 真实回执 | ✅「No matching tools found…」 |
| 5 | 开关可开可还原 | 开关快照前后一致 + 引擎重启 | ✅ `[T,T,T,T,T,F,F,F,T,T]` → 还原 `[T,T,T,T,T,F,F,F,F,F]` |
| 6 | 闸门 | analyze 0 + 测试全绿 + 单包构建 + 装机 | ✅ 35/35；`919C07A0…2C7B` |
| — | **未验证（不计 PASS）** | `httpIdleTimeoutMs` 超时样本；steer/followUp 抽样；中止正文「已中断」标记 | ⚠️ |


## 42. ISSUE-094 修复：冷启动导出（phase-136，2026-10-10，v1.2.18 / 207）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 冷启动直点导出不再报 App 侧 Bad state | 错误语义变为引擎侧 | ✅ `Nothing to export yet…` |
| 2 | 冷启动 → 有消息 → 不切会话导出 | 收到 `已导出 …html` | ✅ `shots/pe2_01_exported.png` |
| 3 | 零额外 RPC 优先 | 聊天页用已有 `get_state` 回执 | ✅ `applyState(data)` |
| 4 | 闸门 | analyze 0 + 测试全绿 + 单包构建 + 装机 | ✅ 36/36；`C5B049E8…DDD5` |
| — | **未验证** | 会话列表「当前会话」高亮的像素级确认；聊天页 ⋮ 菜单导出回执 | ⚠️ |

## 43. ISSUE-095 修复：重命名可见化（phase-137，2026-10-10，v1.2.19 / 208）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 列表显示会话名 | 已命名会话的卡片标题 = 名字 | ✅ `PD-RENAMED3 今天 13:27 · 3 条 · <$0.01` |
| 2 | 聊天页顶栏显示会话名 | 顶栏文本 = 名字 | ✅ `PD-RENAMED3` |
| 3 | 与 pi 同口径 | 取**最后一条**非空 `session_info`；坏行/截断不炸 | ✅ 14 条纯函数断言 |
| 4 | 只读尾部（不整份读） | 头部 60 行扫不到才读尾部 16KB | ✅ 代码契约 |
| 5 | 闸门 | analyze 0 + 测试全绿 + 单包构建 + 装机 | ✅ 37/37；`A2788CD5…4DC9` |
| — | **未验证** | ⋮ 菜单改名的当场回读；「按首条消息搜索已命名会话」缺失的取舍；克隆/分叉结果 | ⚠️ |


## 44. A9 会话列表按工作区过滤（phase-138，2026-10-10，v1.2.20 / 209）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 默认行为不变 | 关时**同一 List 实例**、列表条数不变 | ✅ 纯函数断言 + 真机 7 条 |
| 2 | 打开只留当前工作区 | 条数减少且只剩一个组头 | ✅ `当前工作区 6/7`、1 组头 |
| 3 | 关回恢复 | 条数恢复原值 | ✅ 7 条 |
| 4 | 持久化 | 开 → 重启 App 仍为开 | ✅ |
| 5 | 当前工作区未知 | 不过滤（保守） | ✅ 纯函数断言（设备未构造） |
| 6 | 既有七项会话操作不受影响 | 列表/继续/新建/删除/重命名/分叉/克隆/导出 | ✅ 本轮仍可长按菜单与删除（清理由此完成） |
| 7 | 闸门 | analyze 0 + 测试全绿 + 单包构建 + 装机 | ✅ 38/38；`5A351C90…CCB5` |
| — | **残余** | 组头不连续（mtime 排序 + 相邻分组，与本次改动无关）；搜索∧过滤语义未确认 | ⚠️ |


## 45. A9 余项 + B16 诊断面扩类型（phase-139，2026-10-10，v1.2.22 / 211）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 组头连续化 | 交错 mtime 的异工作区会话 ⇒ 组头不再 A/B/A | ✅ 7 卡 / 2 组头 |
| 2 | 组头连续化不丢条目 | 条目数不变、簇内仍最新在前 | ✅ 25 条断言（含 6 条排序） |
| 3 | 过滤空态三分支 | 无命中+过滤 / 仅无命中 / 仅过滤 | ✅ 真机命中 `当前工作区下没有匹配「DLONLY」的会话。` |
| 4 | 空态一键出口可用 | 点「显示全部工作区」⇒ 开关回 `全部工作区` | ✅（先按 §5.3 法收键盘再点） |
| 5 | B16 失败帧落盘 | 真机含对话级失败的诊断包含 `success:false` 或 `message_end` 失败帧 | ✅ 4 条 `message_end`（`stopReason:error` + `errorMessage`） |
| 6 | B16 不噪音化正常对话 | 正常回合不新增 `[diag]` 行 | ✅ 新包 429 行，`[diag]` 仅 +4 |
| 7 | 脱敏不变 | 导出行内 token 已掩码 | ✅ `org-***` / `ak-fcqu***` |
| 8 | 判据字段位置（首轮踩坑固化） | 纯函数 `messageEndFailed` 断言「顶层 stopReason 不算」 | ✅ 19 条契约/纯函数断言 |
| 9 | 闸门 | analyze 0 + 测试全绿 + 单包构建 + 装机 | ✅ 39/39；`E3FE19AD…37D7` |
| — | **过程登记** | v1.2.21（同日中间版）：A9 同内容 + B16 门控错误（一层字段之差）⇒ 真机零出帧 | ⚠️ 已如实登记于 `VERSIONS-v1.2.22.md` §1 |


## 46. B5 / B6 / B14 设备级取证 + ISSUE-096/097（phase-140，2026-10-10，v1.2.23 / 212 → v1.2.24 / 213）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | B5 marker 写入时机 | 引擎启动 ⇒ `files/engine_active` 存在且为 ISO 时间戳 | ✅ `2026-10-10T14:52:38.848338` |
| 2 | B5 用户停止清标记 | 点「停止引擎」⇒ marker 不存在 | ✅ |
| 3 | B5 冷启动自动拉起 | 杀引擎 + force-stop + 重开（未点启动）⇒ 引擎自动回来 | ✅ 新 pid 7102 |
| 4 | B6 被系统杀自愈 | `kill -9` ⇒ 退避后自动重启且计数 +1、marker 保留 | ✅ +8s 新 pid、`已自愈 1 次` |
| 5 | B14 引擎可启动 | 无 npm 入口时引擎仍能起 | ✅ pid 7806 |
| 6 | B14 无 npmCommand 注入 | 删 npm + 重启前后 settings.json **逐字节相同** | ✅ sha `049ab90f…` 两份一致 |
| 7 | ISSUE-096 | 陈旧 `npmCommand` 在入口缺失时被清 | ✅ 路径 → None |
| 8 | ISSUE-097 | npm 目录缺失 ⇒ 启动自愈重建 + 重新注入 | ✅ 路径恢复 |
| 9 | 数据保全 | 试验包/官方包 `install -r` 后用户会话仍在 | ✅ `sessions/` 5 个文件 |
| 10 | 闸门 | analyze 0 + 测试全绿 + 单包构建 + 三处哈希 + 装机 | ✅ 40/40；`AF5A6C4F…DC2A` |
| — | **未验证** | B14 原始形态（漏打 npm.tgz 的**新装机**，需清数据）；自愈解压对冷启动耗时的影响 | ⚠️ |


## 47. A13 按稿补绘（18 极光发光 + 04/15 徽标专色）（phase-141，2026-10-10，v1.2.28 / 217）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 04 徽标专色 | 稿 `#FFDC33` + 黑字；真机目视/取样亮黄 | ✅ |
| 2 | 15 徽标专色 | 稿 `#5D6C30` + 白字；真机 π logo Δ≤10 | ✅ `#606838`（Δ≈9） |
| 3 | 其余 19 套不回归 | 非 aurora/04/15 主题 `brandBg==accent` | ✅ 契约 15 条 + A/B diff |
| 4 | 18 卡面发光存在 | 贴边增量 > 0 且与稿同量级 | ✅ `(+9,+20,+27)` vs 稿 `(−14,+36,+25)` |
| 5 | 18 主键发光存在 | 绿主导增量 | ✅ `(+32,+110,+40)` |
| 6 | 18 危险键不发光 | 稿实测无外晕 ⇒ 实现也不加 | ✅（未加） |
| 7 | 选中卡也发光 | aurora 下选中卡不置空阴影 | ✅ `glowCards` 契约 |
| 8 | **绝对色 Δ≤10** | 贴边像素对稿 | ⚠️ **不可达**（背景 mesh vs 平色，Δ≈38）⇒ 改用增量向量；是否改画布待拍板 |
| 9 | 闸门 | analyze 0 + 测试全绿 + 单包构建 + 装机 | ✅ 41/41；`9C6F03AD…14FB` |


## 48. A7 全补（可点节点语义）（phase-142，2026-10-10，v1.2.29 / 218）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 无标签可点节点归零 | 4 页复扫 = 0（口径：text/content-desc/**hint** 任一即算可朗读） | ✅ 0/79 |
| 2 | 「＋」附件键（原完全无标签） | 有 `Semantics(label:, button:)` | ✅ 契约断言 |
| 3 | 会话过滤开关 | 有标签「只看当前工作区」 | ✅ |
| 4 | 设置页开关 | `PiSwitch.semanticLabel` 传设置名（2 处调用点） | ✅ |
| 5 | 带 hint 的输入框不双读 | composer / 搜索框**不加** label | ✅ 契约断言 |
| 6 | 未传标签时行为不变 | `if (semanticLabel == null) return btn;` | ✅ |
| 7 | 无视觉回归 | 仅语义层改动（未动装饰） | ✅ |
| 8 | 闸门 | analyze 0 + 测试全绿 + 单包构建 + 装机 | ✅ 42/42；`8AAA9701…22A7` |
| — | **未验证** | TalkBack 端到端朗读（本机无 TalkBack）；焦点顺序设计 | ⚠️ 已登记 |


## 49. A8 换实现（SAF 导入进 App 专属工作区）（phase-143，2026-10-10，v1.2.30 / 219）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 免「所有文件访问」可用 | 在 `appops --uid MANAGE_EXTERNAL_STORAGE deny` 下完成导入 | ✅ |
| 2 | 入口存在且语义明示 | 未授权横幅有入口 + 弹窗列「一次性拷贝/不同步/整目录替换/上限」 | ✅ |
| 3 | SAF 选目录可用 | 拉起 DocumentsUI、可选 `Download/saf-import-test` | ✅ |
| 4 | 递归拷贝正确 | `{a.txt,b.txt,sub/c.txt}` 存在、内容逐字一致、大小一致 | ✅ |
| 5 | 工作区切换 | 回前台后工作区 = 导入路径并自动种会话 | ✅ |
| 6 | 取消语义 | force-stop 选择器 ⇒ 不建目录、不切工作区 | ✅ |
| 7 | 零新依赖 | 未引入 `androidx.documentfile`（用 `DocumentsContract`） | ✅ 契约断言 |
| 8 | 上限保护 | `IMPORT_MAX_FILES = 5000`（UI 文案一致） | ✅ |
| 9 | 现场恢复 | 权限复原 + 工作区切回 + 测试物清理 + 引擎/旋转复核 | ✅ |
| 10 | 闸门 | analyze 0 + 测试全绿 + 单包构建 + 装机（平板/手机） | ✅ 43/43；`6A39C829…35EC` |
| — | **残余** | 大目录无进度条；导入目录不进「最近」；手机侧未复跑 E2E | ⚠️ 已登记 |


## 50. A13 按稿补绘第二批（三套遥测条）+ 设备侧色彩空间更正（phase-144，2026-10-10，v1.2.31 / 220）

| # | 验收项 | 判据（两侧都 P3→sRGB） | 结果 |
|---|--------|------------------------|------|
| 1 | bento hero 对稿 | 元素 Δ≤10 | ✅ **Δ0.0**（原 Δ33 为管线伪值） |
| 2 | neubrutalism 三格对稿 | 三格 Δ≤10 | ✅ **0.0 / 0.0 / 4.0** |
| 3 | skeuomorphic 条带对稿 | 主色族 Δ≤10 | ✅ **0.0 / 0.0 / 5.7 / 9.8** |
| 4 | 契约测试 | 新常量 + 旧直读值已移除 | ✅ 11 条（日志 44/44） |
| 5 | 覆盖率（更正口径） | 三布局覆盖率提升 | ✅ skeuo 74/47/51 → **96/100/97**；neo 88/83/87 → **100/96/95** |
| 6 | 更正追溯 | §25/§26 旧结论标「作废」+ L54 | ✅ |
| 7 | 闸门 | analyze 0 + 测试全绿 + 单包构建 + 三处哈希 + 装机 | ✅ `668C6D57…DFE2` |
| — | 残余 | **bento 三布局仍 88/74/88**（engine 缺 `#0050D8` 9%）⇒ 疑为设计里第二处蓝色块 | ⚠️ 已登记 |


## 51. A8 残余：导入进度反馈（phase-145，2026-10-10，v1.2.32 / 221）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 原生回推进度 | 每 25 文件 `invokeMethod("importProgress")`，UI 线程 | ✅ 契约 4 条 |
| 2 | Dart 收发接线 | `onImportProgress` + 幂等处理器 + 读 `copied` | ✅ 契约 4 条 |
| 3 | UI 进度弹窗 | 不可点掉 + 「已拷贝 N 个文件」+ 上限提示 | ✅ 契约 4 条 |
| 4 | 清理与解绑 | 结束 `ticker.cancel()` + 回调置 null | ✅ 契约 2 条 |
| 5 | 「最近」含导入目录 | 浏览器页 dump 出现导入目录 chip | ✅ **实测满足**（先前登记有误） |
| 6 | 闸门 + App 回归 | analyze 0 / 45/45 / 装机 / 引擎与 5 条会话正常 | ✅ `55B43DFA…D006E` |
| — | **未取证** | 进度弹窗真机截图（SAF 残留态导致三次未到「允许」） | ⚠️ 已登记 + 下一步 |


## 52. A8 进度反馈（最终版）与选择器起点实验证伪（phase-146，2026-10-10，v1.2.33 / 222）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 原生回推 + Dart 收发 + 弹窗 | 契约断言（16 条） | ✅ |
| 2 | 选择器起点 extra 回退 | 实际调用已移除 + 源码留痕 + 断言防复活 | ✅ |
| 3 | 闸门 | analyze 0 / 45/45 / 单包构建 / 双读 + zip + 镜像一致 / 装机 | ✅ `7DAA0148…A1BD` |
| 4 | App 回归 | v1.2.33 / 引擎运行中 / 5 条会话 / 静置引擎页 / `accel=1` | ✅ |
| 5 | 「最近」含导入目录 | 浏览器页 dump | ✅（§28.2） |
| — | **进度弹窗真机截图** | 需人工触发（本机 DocumentsUI 不可节点自动化） | ⚠️ **未取证，不声称 PASS** |


## 53. A13 色彩管线复核更正（稿直读）+ skeuomorphic VU 表盘按稿（phase-147，2026-10-10，v1.2.34 / 223 → v1.2.35 / 224）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 管线口径 | 稿（无 ICC）直读 + 真机 `screencap` P3→sRGB；判编码先查 ICC + 规格 hex 逐字节对照 | ✅ 三条控制实验一致（bento hero / neubrutalism 三格 / skeuo 面板） |
| 2 | 六处误值回退 | bento accent `#1E56D0`、neubrutalism `#FFDE59`/`#5CE1E6`/`#FF66C4`、04 `#FFDE59`、15 `#606C38`、aurora `#00F5A0` | ✅ `theme_fidelity_test` + `theme_repaint_test` |
| 3 | skeuo VU 按稿 | 表盘 `#F7F3E8` + 指针 `spec.error`(`#D01414`) + 刻度/小字 `#3A2312` | ✅ 契约 + 真机 `#F7F3E8` 命中 26,179 px |
| 4 | 元素级 Δ（真机 P3→sRGB vs 稿直读） | ≤10 | ✅ 2.8 / 3.7·2.2·3.6 / 3.7 / 4.0 / 5.0 / 对照 5.7 |
| 5 | 剖面一致性 | skeuo 顶/中/底对稿 Δ≤10 | ✅ ≈1 / 5 / 3（旧版中带 ≈30） |
| 6 | 覆盖率（正确口径） | 3 布局 × 22 套；中位、最低、<90% 计数 | ✅ **中位 100% / 最低 86% / 无 <90% 主题**（原「候选收敛」作废） |
| 7 | 闸门 | analyze 0 / 45/45 / 单包构建 / 双读 + zip + 镜像一致 / 三处同哈希 | ✅ `118D02C9…CF9D6FD`（72,330,606 B） |
| 8 | 中间构建登记 | v1.2.34 非交付物、产物被覆盖 | ✅ `VERSIONS-v1.2.34.md` |
| — | **残余** | aurora 卡面晕=增量近似；bento 日志块维持规格（改 `codeBg` 需拍板）；手机侧未复装 | ⚠️ 已登记（TODO A13） |


## 54. A13 bento 日志块按稿 + A3 压缩停止键（phase-148，2026-10-10，v1.2.36 / 225）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | bento codeBg/codeHead 按稿 | 稿 `bento_tablet_wide_engine.png` 直读值 | ✅ `#1E56D0` / `#1C4FC0`（契约 + 注释依据） |
| 2 | 设备色命中 | 日志卡众数（真机 P3→sRGB）对稿 Δ≤10 | ✅ `#1C54D0`，Δ2.8 |
| 3 | 压缩期间停止键可见 | dump 出现 `content-desc=停止压缩` | ✅ t=2.3s（box 2285,1899,2375,1989） |
| 4 | 点停止真取消 | 回执 =「已取消压缩（上下文未改动）」+ 停止键复位 | ✅ 零计费（黑洞代理） |
| 5 | 取消/失败文案纯函数 | `compactFailureText` 三分支 | ✅ 4 断言 |
| 6 | 闸门 | analyze 0 / 46/46 / 单包构建 / 双读 + zip + 镜像一致 / 三处同哈希 | ✅ `7CA6D310…F57EB200` |
| 7 | 设备还原 | 代理/超时/主题/旋转/会话数 | ✅ 5 条会话、夹具已删 |
| — | **残余** | 真实 provider 压缩样本、「上下文未改动」字节级 diff、手机侧 | ⚠️ 已登记 |

## 55. 手机侧 TODO 收尾轮（phase-149，2026-10-11，v1.2.36 / 225，**无版本变更**）

| # | 验收项 | 判据 | 结果 |
|---|--------|------|------|
| 1 | 交付物一致性 | releases = 设备拉回 = 构建镜像 sha256 | ✅ `7CA6D310…F57EB200`（72,330,910 B） |
| 2 | A11 手机冒烟 | 5 页非白 >0 + about 卡版本串 | ✅ 0.1773–0.3483 / `PiPocket v1.2.36 (225)` |
| 3 | A13③ 手机 22×7 | 154 张 + `COMPARE.md` 154 行 | ✅ `_scratch/phone-closeout-2026-10-10/COMPARE.md` |
| 4 | 主题身份（正确管线） | 真机 sRGB 直读 vs 令牌（Δ≤10） | ✅ 22/22 canvas Δ0（17 vaporwave pane Δ4） |
| 5 | A17 hub 对稿 | 标题 / 右上按钮 | ✅ `MCP 服务器管理` / `添加 Server` |
| 6 | B7 手机失败态 | 判据①②③ PASS；④ 定性 | ✅ ④ = 横屏团队面板不渲染该行（6 dump + 5 次滚动）⇒ N/A 有证据 |
| 7 | B8 ISSUE-066 | helper 不含 `npm:@foo/bar` | ✅ 逐字原文（`b8.txt`） |
| 8 | B8 ISSUE-065 | 清除语义 / 停引擎清空 | ⚠️ **阻塞 → ISSUE-098**（pi 1.0.4 资产缺 jiti，扩展一加载引擎即崩溃） |
| 9 | A8 手机 SAF E2E | 入口条件 + 未授权态可构造性 | ⚠️ **明确放弃自动化**：入口仅未授权时渲染；`appops set`/`pm revoke` 均 `SecurityException`（ColorOS shell 无权）；人工路径保留 |
| 10 | §7 冒烟 | F1 / F3 / F4 / F5 / F6 + A9 / B16 | ✅（F2 由 22 套 sweep hub/drawer 取证；`/import` 同步、图片渲染、安全提示 4 条均逐字） |
| 11 | 设备还原 | 主题 / 工作区 / 扩展 / 代理 / 会话 / 旋转 | ✅ 21 PiPoC（canvas Δ0）/ `pi agent/workspace` / 扩展 0 / 代理空 / 探针会话与夹具已删 |
| — | **残余（UNKNOWN）** | 手机侧 B4 / 093 / 094 / 095 / 096 / 097 / A3 停止键未逐项重跑（代码共享 + 平板已验）；ISSUE-098 未修 | ⚠️ 已登记 |

> 证据总报告：`_scratch/phone-closeout-2026-10-10/README.md`（§1–§12 + 文件索引）；新立项 `ISSUE-098.md`。

## 56. ISSUE-098 修复轮（phase-150, 2026-10-11, **v1.2.37 / 226**）

| # | 判据 | 结果 |
|---|---|---|
| 1 | `dart analyze` | ✅ `No issues found!` |
| 2 | 逻辑测试 | ✅ **46/46**（`run-logic-tests.ps1`） |
| 3 | 构建（镜像目录、单包） | ✅ `√ Built …app-release.apk (69.4MB)` |
| 4 | 产物三处同哈希 | ✅ `23334D3ADE3CB43DF9B69145C975A67760C12A8FDFE850348C457B3CDF0FE231`（72,760,962 B）= 镜像 = `releases/` 副本（双读 + `zipfile.testzip()` = None）= 平板 `pm path` 拉回 `base.apk` |
| 5 | 与上一版不同哈希 | ✅ v1.2.36 `7CA6D310…F57EB200` ≠ v1.2.37 `23334D3A…0FE231` |
| 6 | 本机 A/B（同 pi 1.0.4 bundle） | ✅ 原样 ⇒ `Cannot find module 'jiti'`（require stack `jiti-static-loader-E6ANQD5T.js`，与手机端同哈希）；补 jiti ⇒ 扩展加载 `get_commands success=true` |
| 7 | 真机资产重装 | ✅ 平板：横幅「引擎资产已过期」消失、hero `引擎已停止`（marker = assetVersion 8） |
| 8 | **引擎可运行（核心判据）** | ✅ 登记 `uidemo2.ts` 后启动 ⇒ **`引擎运行中`、无崩溃/无自愈**、`扩展命令 ×3` |
| 9 | 扩展命令执行 | ✅ `/uidemo2`（零 token）⇒ 引擎卡 `标题：TITLE-MARKER-7788`；confirm 弹层（是/否）上屏 |
| 10 | 零计费核对 | ✅ 聊天页 `上下文 0% · $0.00 · 0 条` |
| 11 | 设备还原 | ✅ 登记 0 项 / 夹具目录删除 / composer 清空 / 引擎停止 / IME 恢复 |
| 12 | 团队协作前置 | ✅ 同一新资产直接加载 `pi-subagents@0.77.0`：`get_commands` 19 条（17 subagent），stderr 空 |

> 证据：`_scratch/pi-subagents-stage0-2026-10-11/`（`stage0*.txt` + `shots/`）、
> `_scratch/pi-subagents-recon-2026-10-11/`（`probe_rpc.out.txt`、`probe_doctor.out.txt`、`doctor_report.txt`、`pi104_jiti_experiment.md`）。
> 交付记录：`pipocket/releases/VERSIONS-v1.2.37.md`。**残余（UNKNOWN）**：手机侧 v1.2.37 待接入补装；
> ISSUE-065 的 `setStatus/setWidget` 卡片行未观测到（标题行正常）；「依赖清单 ↔ tgz 成员」对账脚本未落地。

## 57. 团队协作 L1 打通轮（phase-151, 2026-10-11, **v1.2.38 / 227**，assetVersion 9）

| # | 判据 | 结果 |
|---|---|---|
| 1 | 包安装（App 内 `pi install`） | ✅ `> pi install npm:pi-subagents` → `added 7 packages, audited 10 packages in 3s`、`pi list` = `User packages: npm:pi-subagents`（落 `<pihome>/npm/node_modules`，退出码 0） |
| 2 | 扩展加载 | ✅ 引擎 `运行中`、`扩展命令 ×21`、`技能 ×2` |
| 3 | 零成本命令执行 | ✅ `/subagents-doctor`：诊断包 `setStatus subagent-slash running…` → 同秒清除；`setWidget subagent-async`（pi 1.0.4 不把报告作为聊天消息回吐 ⇒ 报告文本不上屏，已登记） |
| 4 | 异步路径（预期不可用） | ✅ 证据：`[pi-subagents] async spawn failed: spawn node EACCES`（Android 无 `node`；D26 的 L3 不做项） |
| 5 | 前台路径（修复后） | ✅ 补 17 个运行期依赖（assetVersion 9）后：工具卡 **`subagent 执行成功`**（修复前 = `执行失败` + `Cannot find module 'chalk'`） |
| 6 | **子会话物证** | ✅ 会话列表：**`subagent-scout-5133c329-39d8-46f0-836e-e8dabf03bd74-1`（今天 08:39 · 11 条 · <$0.01）** |
| 7 | 委派结果 | ✅ 父会话原文「The scout agent reported the following MARKER strings:」+ `a.js: …ALPHA-4711` / `b.md: …BRAVO-5822` / `c.py: …CHARLIE-6933` |
| 8 | 成本可见 | ✅ `1 轮 · 2 步 · 7.4k tok · 缓存 94.6% · $0.01`（用户授权的唯一计费步骤） |
| 9 | 资产补齐的本地验证 | ✅ 6 个 dist 入口逐个 `import` 全 OK；`uidemo2`=1 命令、`pi-subagents`=19 命令（stderr 空） |
| 10 | 产物 | ✅ `E5570375…F845B1`（75,143,826 B）双读一致 + `testzip()` = None + 与 v1.2.37 不同；平板 1.2.38/227 |
| 11 | 闸门 | ✅ `dart analyze` 0；逻辑测试 **46/46**；`√ Built …app-release.apk (71.7MB)` |
| 12 | 设备还原 | ✅ 探针会话 7 个删除、`scout-fixture/` 删除、引擎运行中、IME 恢复 |

> 新增缺陷 **ISSUE-099**（资产依赖闭包漏项；已修）。交付记录 `pipocket/releases/VERSIONS-v1.2.38.md`；
> 证据 `_scratch/pi-subagents-stage1-2026-10-11/`（`install.txt`、`doctor.txt`、`scout.txt`、`v38_scout.txt`、`diag_v38.txt`、`shots/`）。
> **残余（UNKNOWN）**：手机侧 v1.2.38 待接入补装；`async:false` 依赖提示词显式要求（阶段 2 需固化为项目指令）；
> 扩展命令报告文本在 pi 1.0.4 RPC 下不上屏（L2 团队页需自建展示面）。

## 58. 团队协作阶段 2：移动端口径固化（phase-152, 2026-10-11, **无版本变更**；v1.2.38 / assetVersion 9）

| # | 判据 | 结果 |
|---|---|---|
| 1 | 设备侧杠杆可行性 | ✅ 机制回源：`async` 只能来自 **agent frontmatter**（`agents.js:1961`）或**调用方入参**；`agentOverrides` 解析器**不含 async**；扩展 config（`asyncByDefault`/`toolActivation`/spawn caps）落 **App 私有目录**不可写 ⇒ 唯一可行 = 工作区项目作用域文件 |
| 2 | 项目文件就位 | ✅ `<workspace>/.pi/agents/` 6 个 agent（builtin 原文 + `async: false`）、`AGENTS.md`（3011 B，含激活步骤与成本护栏）、`.pi/settings.json`（`thinking=false` + `modelScope …allow:["inherit"]`） |
| 3 | 配置合法性（零成本） | ✅ 首版 `modelScope` 形状错误被诊断包捕获（`invalid 'modelScope.agents.scout'; expected an object`）⇒ 按 `model-scope.js:130-137` 修正为 `{allow:[…]}`；重启后**新时间段无 stderr 报错** |
| 4 | **普通说法即委派**（核心） | ✅ 提示词`Use the scout agent to recon ./fx2 … Under 80 words.`（**未提 async**）⇒ 模型先激活再委派，工具卡 **`subagent 执行成功`** |
| 5 | 结果正确 | ✅ `one.txt → FX2-MARKER-ONE-1122`、`two.txt → FX2-MARKER-TWO-3344` |
| 6 | **成本受控** | ✅ `$0.01 · 1 轮 · 3 步 · 13.7k tok`；模型自调侦察工具 1 次。对照未固化失败轮：`$0.06 · 377.5k tok · 31 步`（跳过激活、自己做完侦察） |
| 7 | 设备还原 | ✅ 探针会话全删、`fx2/` 删除、工作区 = 用户文件 + 本轮交付文件、引擎 `运行中` |

> 证据：`_scratch/pi-subagents-stage2-2026-10-11/`（`README.md`、`verify.txt`、`settings_check.txt`、`diag_s2.txt`、`diag_s2b.txt`、`shots/40_stage2_result.png`、
> `project-files/`、`tools/gen_project_files.mjs`）。
> **残余（UNKNOWN）**：全局 spawn/fan-out 上限与 `toolActivation=eager` 无法从项目侧设置（私有 config）⇒ 依赖指令 + 成本护栏；
> 多样本依从性未做（判据 = 重复 3 次均出现 `subagent` 卡）；手机侧项目文件待补推。

## 59. 团队协作阶段 3：App 团队页（phase-153, 2026-10-11, **v1.2.41 / 230**；v1.2.39/228 与 v1.2.40/229 为中间构建）

| # | 判据 | 结果 |
|---|---|---|
| 1 | 数据面决策 | ✅ 采用 `subagent` 工具卡（`args`/`output`/`seconds`/状态位）；排除「RPC 不回吐的扩展文本」与「私有路径 run artifacts」 |
| 2 | 纯逻辑 + 测试（D10） | ✅ `app/lib/team_runs.dart`（不 import flutter）+ `team_runs_test.dart` 23 断言；`dart analyze` 0；逻辑测试 **47/47** |
| 3 | 团队页 · 委派运行 | ✅ 面板 `委派运行 · 成功 1` + 行 `scout / <任务摘要> / 成功`（截图 `51_team_sheet.png`） |
| 4 | 团队页 · 结果 | ✅ 点行弹窗 `scout 的结果`：完整子代理输出（含 `Run fan-out: 1/64 used` 与两条标记） |
| 5 | 团队页 · 成本 | ✅ 页脚 `本会话花费 $0.01 · 上下文 0%`（真实 `get_session_stats`） |
| 6 | 角色视图未回归 | ✅ 保留 3 条真实状态（模型 / 内置工具 ×10 / 上次自检 1.7s） |
| 7 | 真实委派（唯一计费步骤） | ✅ 工具卡 `subagent 执行成功`，入参 `{"agent":"scout","async":false}`，结果 `FX3-MARKER-ALPHA-7788`/`BETA-9900`，`$0.01 · 2 步 · 8.9k tok` |
| 8 | **停止（v1.2.41 修正后终验）** | ✅ 首形态（仅运行中行显示）真机**不可达**（`message_end` 先于 `tool_execution_end` 把 `runningTool` 归 false，`chat_reducer.dart:347-349`）⇒ 改判据为页面 `_streaming`：streaming 中开面板得 `本轮进行中` + 「停止本轮生成」可点 ⇒ 点击后 `停止后仍在 streaming = False`（工具卡转终态 `subagent 执行失败 ✗`） |
| 9 | 产物 | ✅ `66288FC7…CE30`（75,149,118 B）三处同哈希（镜像 = releases = 平板拉回）；`√ Built (71.7MB)`；平板 1.2.41/230 |
| 10 | 设备还原 | ✅ 探针会话全删（含子会话）、`fx3/fx4` 夹具删除、工作区 = 用户文件 + 阶段 2 交付文件、IME 恢复 |

> 证据：`_scratch/pi-subagents-stage3-2026-10-11/`（`README.md`、`verify.txt`、`stop4.txt`、`shots/50..60`）；交付记录 `pipocket/releases/VERSIONS-v1.2.41.md`。
> **残余（UNKNOWN）**：steer（前台同步运行下无意义；异步在 Android 不可用 = L3 不做项，面板已写明）；
> 中止后卡片显示「失败」而非「已中止」（pi 上报口径；要改需 reducer 按用户主动 abort 覆盖 —— 候选）；
> 跨会话/历史运行聚合与 per-run 子会话费用拆分未做；手机侧 v1.2.41 待补装。

## 60. 后台/异步子代理打通（phase-154, 2026-10-11, **v1.2.43 / 232**；v1.2.42/231 为中间构建）

| # | 判据 | 结果 |
|---|---|---|
| 1 | exec 边界（零成本探针，引擎进程内） | ✅ 直接 exec libnode.so `A-OK`；**符号链接 node→libnode.so 可 exec**（`B1/B2/B3-OK`、`node <script.js>` = `SCRIPT-OK`）；**私有目录拷贝 = `EACCES`**（SELinux 拦 `app_data_file`）；原失败形态 `spawn('node')` = `EACCES` |
| 2 | 宿主包/依赖 | ✅ `piPackageRoot = <support>/pi-apk`（App 自带）、peer 别名 **resolved=12 / missing=0**、`isAsyncAvailable()=true` ⇒ **无需装 96MB npm 包** |
| 3 | 零构建验证 | ✅ 临时扩展注入 PATH ⇒ 后台 scout + `bg_wait` 成功（`FX6-MARKER-BG-ONE-4141`/`TWO-5252`，$0.02） |
| 4 | App 侧固化 | ✅ `engine_service.dart`：`_ensureNodeShim`（符号链接，目标随 APK 升级自动刷新）+ 引擎/CLI env 注入 `PATH=<support>/bin:…` |
| 5 | 固化自证（零成本） | ✅ `/asynccheck`：`PATH[0]=<support>/bin`、垫片存在且目标 = 新 APK 的 libnode.so、`spawn('node')` → `NODE-VIA-PATH-OK` |
| 6 | 无脚手架真后台运行 | ✅ `subagent 执行成功` + `bg_wait 执行成功`；`FX7-MARKER-BG-ONE-7171`/`TWO-8282`；`$0.02 · 4 步` |
| 7 | 团队页「后台运行」区 | ✅ `后台运行 · 2 已完成 · 1 异常` + 行（短 id · mode / 状态 · 时长 / 任务）；点行看输出 |
| 8 | 运行中 + 停止/steer 可达（v1.2.43 修正后） | ✅ `后台运行 · 1 运行中 · 4 已完成`；`steer 按钮=True → steer 已发送`；`停止按钮=True → 停止已点击`（截图 `92/93`） |
| 9 | 状态判定修正 | ✅ 真机 bug：`process-terminal.json` 早期 `state:"unknown"` 曾被判「异常」⇒ 运行中行不可达；改为「日志有 Ended/Duration ⇒ 已完成；observed ⇒ 按 exitCode；其余 ⇒ 运行中」+ 25 断言 |
| 10 | 闸门/产物 | ✅ `dart analyze` 0；逻辑测试 **48/48**；`164BE51F…D34F`（75,162,794 B）双读 + testzip 通过；平板 1.2.43/232 |
| 11 | **停止效果（物证）** | ✅ 目标 `a670fb77`（任务 `sleep 300`）：面板顶部 `启动中`；点停止 @12:58:12 ⇒ **12.9s 结束**（自然 5m5s），`state=observed`、events 13→27 |
| 12 | **steer 送达（物证）** | ✅ 目标 `09e40f5e`：steer @13:00:16 发 `STEER-TEST-9173` ⇒ 该 run **子会话 transcript 命中 2 次**、`events.jsonl` 命中 3 次 |
| 13 | 僵尸 run 修正（v1.2.46） | ✅ `pending` ⇒ 启动中（>5min ⇒ 已失效）、`unknown` ⇒ 状态未知、仅「无 terminal 文件」算运行中；live 行置顶；停止/steer 只给 live 行（33 断言） |
| 14 | 后台长任务能力 | ✅ 两个 `sleep 120` 委派各跑满 **2m5s** 并正常收尾 |

## 61. 平板端 pi-subagents TODO 残余收尾（phase-155, 2026-10-11, **v1.2.47 / 236**）

| # | 判据 | 结果 |
|---|---|---|
| 1 | 陈旧标注 | ✅ `team_runs.dart`：`async（Android 不可用）` → `async（后台运行）`（单测覆盖 `team_runs_test`） |
| 2 | 僵尸 run 清理入口 | ✅ 真机：`清理按钮=1` → 确认弹层「清理这次运行？」→ 点击（只删 App 私有 cache 里该 run 目录） |
| 3 | per-run 费用拆分 | ✅ 真机：`后台运行 · 15 已完成 · 1 状态未知 · 合计 $0.37`；行内 `09e40f5e… $0.03`、`a670fb77… <$0.01`（读子会话 JSONL 的 `usage.cost.total`） |
| 4 | 跨会话历史委派 | ✅ 真机：`历史委派 · 跨会话（最近 9 次）`（读 `foreground-history.json`，宽松解析） |
| 5 | 子代理设置（写扩展 config） | ✅ 真机：开关 `checked false → true`（重开面板复核）；**引擎重启后诊断包无 `toolActivation/maxActiveAsyncRuns/invalid/Failed to load` 报错** |
| 6 | 后台完成主动通知 | ✅ **真机通过（v1.2.48，模型 `deepseek · deepseek-flash`）**：停止后台运行后 **+3s** 弹 `后台运行 b62663ae 已完成 · <$0.01 · 详情见「智能体团队」面板` |
| 7 | 「已中止」文案覆盖 | ✅ **收口：逻辑 ✅ / 真机「不可达（有证据）」** —— `chat_reducer_test` +4 断言通过（停止 ⇒ 后续 `isError` 终态改写为已中止；轮次边界清 flag；正常终态清残留）；真机 7 次尝试确证**中止路径可用**（屏上 `⚠ 已中止 / 已按你的要求中止…`，截图 `181/182/201`），但**灰「已中止」徽标不可达**：`chat_reducer.dart:553-573` 在失败/中止的 `message_end` 上先 `msgs.removeLast()` 再只放错误块 ⇒ 中止轮的部分内容（含那张卡）被丢弃；且工具卡**在流式期间不进语义树**（LESSONS L67） |
| 8 | 闸门/产物 | ✅ `dart analyze` 0；逻辑测试 **48/48**；`E30F11D9…9DA4`（75,169,594 B）v1.2.47 / `A9D5D07A…B7DD`（75,169,674 B）v1.2.48；平板 1.2.48/237 |
| 9 | async 标注可见性（v1.2.48） | ✅ 标注**前置**后真机可见：`scout / async（后台运行） · Run the bash command sleep 60 … / 成功` |

> 证据：`_scratch/pi-subagents-todo-2026-10-11/`（`verify.txt`、`verify2.txt`、`flash_probe.txt`、`diag_cfg.txt`、`shots/110..124`）；交付记录 `pipocket/releases/VERSIONS-v1.2.47.md`。
> **阻塞（UNKNOWN）**：`opencode-go · deepseek-v4-flash` 持续 **429**（3 次探活、$0.00）⇒ 第 6/7 项真机验收暂停；通知仅前台可见；手机侧待补装。

## 62. 模型选择固化 + 中止卡片保持现状（phase-156, 2026-10-11, **v1.2.49 / 238**）

| # | 判据 | 结果 |
|---|---|---|
| 1 | 根因回源 | ✅ `rpc-mode.js:371` 的 `session.setModel(model)` 未带 `{persist:true}`（`agent-session.js:1944-1952` 才有落盘分支）；pi 读 `settings.json` 的 `defaultProvider`/`defaultModel`（`settings-manager.js:99,506-523`） |
| 2 | 实现 | ✅ 新增纯逻辑 `model_default.dart`（补丁 + 标签）；`_pickModel` 成功后走 `SettingsManager.writeSettings` 合并写回；`_modelFallback` 复用标签函数 |
| 3 | 单测 | ✅ `model_default_test` **10 断言**（键名与 pi 一致 / 标签拼装 / 缺项兜底 / 浅层合并不覆盖其它键）；逻辑测试 **49/49** |
| 4 | 真机固化 | ✅ 起始 `deepseek · deepseek-v4-pro` → 选 `deepseek/deepseek-flash`（芯片+引擎行同步）→ **`am force-stop` + 重启** ⇒ 芯片仍 `deepseek · deepseek-flash`、引擎行 `引擎已就绪：deepseek-flash`（截图 `211`） |
| 5 | 中止卡片 | ✅ **保持现状（用户拍板）**：不改 reducer ⇒ 灰「已中止」徽标继续「不可达（有证据）」；`markRunningToolsAborted` 与 4 断言保留。决策 D29 |
| 6 | 闸门/产物 | ✅ `dart analyze` 0；`8DAD7FE5…FFAA`（75,170,262 B）；平板 1.2.49/238 |

> 证据：`_scratch/pi-subagents-async-2026-10-11/`（`probe_report.md`、`probe_report3.md`、`async_run.txt`、`final_verify.txt`、`stop_steer2.txt`、`diag_crash.txt`、`shots/70..93`）。
> 交付记录 `pipocket/releases/VERSIONS-v1.2.43.md`。
> **残余（UNKNOWN）**：停止/steer 的**效果**未按 runId 逐份取证（按钮可达 + 命令已发 = 已验证；下一轮查该 run 的
> `process-terminal.json`/日志是否在点击后提前收尾）；App 未做后台完成主动通知（靠 `bg_wait` 回收）；per-run 费用拆分未做；手机侧待补装。

## 63. 手机端 TODO 清空（phase-157, 2026-10-11, **手机补装 v1.2.49 / 238**）

| # | 判据 | 结果 |
|---|---|---|
| 1 | 手机补装 | ✅ OPPO PMA110 `3B1647011PA00000`：v1.2.36 / 225 → **v1.2.49 / 238**（覆盖安装）；设备 `pm path` 拉回 `base.apk` sha256 = `8DAD7FE5A3D994CC2F9B78A325F8BD7F94A41CB63FCDF8AD6F3490F0EA58FFAA` = `releases/` 一致 |
| 2 | 手机冒烟 | ✅ App 起、**引擎运行中**（前台 Service · 电池白名单 ✓ · 上次自检 1.8s ✓）、引擎页/聊天页正常上屏（`smoke.txt`、`shots/300..302`） |
| 3 | 身份线（手机） | ✅ 已由 A11 手机 22 套截图 + `IDENTITY-RECHECK.md`（22/22 canvas Δ0）收口；原「手机端仍待验证」条目已加「已结案」留痕 |
| 4 | B8 / ISSUE-066（helper 逐字断言） | ✅ PASS（v1.2.36）；本轮零设备复核：helper 文案与判据**仍一致**（`settings_page.dart:470`，无 UI 漂移） |
| 5 | **B8 / ISSUE-065**（清除语义 + 停引擎清空落点） | ✅ **PASS（手机真机，v1.2.49/238，零 token）**：写入 `/uidemo2` ⇒ 引擎卡 **`uidemo2: 这是 warn`**；再发 ⇒ **`uidemo2: 已请求清除 status/widget，结束`**；**停引擎后引擎卡残留 = `[]`**（原始日志 `_scratch/phone-closeout-2026-10-10/REPORT.txt`） |
| 5b | 引擎资产升级（v7 → v9） | ✅ 引擎页点「重装引擎资产」+ 强制重启 ⇒ **过期横幅消失**、`assetVersion 9` 生效；重装后卡片切到 `ready==true` 布局（露出三个独立按钮） |
| 5c | jiti 生效（ISSUE-098 手机侧） | ✅ 登记 `uidemo2.ts` ⇒ **扩展加载成功**（`扩展 ×1`、`扩展命令 ×3`、命令表含 `/uidemo2`）⇒ `Cannot find module 'jiti'` 不再复现（v9 资产含 23 个 jiti 成员，已回源核对） |
| 5d | 设备还原 | ✅ 撤登记（点行内垃圾桶）+ 删夹具 + 强制重启 ⇒ `扩展 ×0 / 扩展命令 ×2` 基线、引擎运行中、无过期横幅 |
| 6 | A17 底部导航 UNKNOWN | ✅ 结案（v1.1.35 用户决定**保留**；TODO 内加结案留痕） |
| 7 | C4 残余（进度弹窗截图） | ✅ 既定收口：人工 30 秒路径（弹窗不可自动化） |
| 8 | A8 手机侧导入 E2E | ✅ 结案：2026-10-11 判定「明确放弃自动化」（三重依据，人工路径保留） |
| 9 | 一键恢复脚本 | ✅ `_scratch/phone-todo-2026-10-11/tools/resume.py`：安全门（前台非本 App ⇒ 零输入退出，已实测两次）+ 保活 + 实时 box 点重装（3 个 y 偏移 × 长按；判据含 `失败:`）+ 重启校验 + 串跑 `b8b.py`/`b8_cleanup.py` |

> 证据：`_scratch/phone-todo-2026-10-11/`（`smoke.txt`、`reattach_assets.txt`、`resume.txt`、`shots/300..302`、`330`）。
> **本轮闭环（2026-10-11 16:10）**：第 5 项已 PASS（见上）；其余手机端条目**均已结清**。
> 执行纪律：AGENTS §5.3 ⑥（前台包名安全门）。

## 64. v1.2.50 → v1.4.3 的验收记录缺口（2026-10-28 登记，**未补写**）

> **登记原因（FACT）**：本文件正文章节止于 **§63 / phase-157（v1.2.49 / 238，2026-10-11）**。
> 其后的 **v1.2.50 / 239 → v1.4.3 / 252**（共 12 个交付版本、2026-10-11 → 2026-10-21）**没有**在本文件建立验收章节 —— 如实登记，**不补写、不虚构判据**。
>
> 这一段的验收证据**确实存在**，只是记在版本交付记录里，查证请去：

| 版本 | 验收内容位置 |
|---|---|
| v1.2.50 / 239 | `releases/VERSIONS-v1.2.50.md` |
| v1.3.0 / 240（引擎换代 pi 1.1.0） | `releases/VERSIONS-v1.3.0.md` §1/§4 + `_scratch/pi110-2026-10-11/` |
| v1.3.1 → v1.3.8 | `releases/VERSIONS-v1.3.x.md` + `_scratch/v138-2026-10-12/` |
| v1.4.0 / 249 | `releases/VERSIONS-v1.4.0.md` + `_scratch/pi130-2026-10-20/`、`_scratch/emu-2026-10-20/` |
| v1.4.1 / 250 | `releases/VERSIONS-v1.4.1.md` + `_scratch/release-2026-10-20/` |
| v1.4.2 / 251 | `releases/VERSIONS-v1.4.2.md` + `_scratch/saf-2026-10-20/` |
| v1.4.3 / 252 | `releases/VERSIONS-v1.4.3.md` §3.1–§3.3 + `_scratch/saf-2026-10-20/shots/130–141-*` |

> **口径**：本文件 §1–§63 仍是**有效历史结论**（判据成立的版本见各行标注）；
> 引用「当前版本是否验收通过」时，请以上表对应 `VERSIONS-v*.md` 为准，并注意 **AGENTS §5.5** 的「升版后回扫当前值」纪律。

## 65. v1.4.4 / 253：会话批量多选（2026-10-28/29，平板）

> 交付记录 `releases/VERSIONS-v1.4.4.md`；证据 `_scratch/batch-select-2026-10-28/`（README + shots + uiautomator XML）。

| # | 验收项 | 结果 | 证据 |
|---|---|---|---|
| 1 | 长按进入多选 + 勾选/取消 | ✅ PASS | 已选 1 → 2；卡片 `content-desc` 含「已选中」 |
| 2 | 全选/取消全选 | ✅ PASS | 全选 = 64（当前过滤下全部会话）；取消后「已选 0」，四项操作 `clickable=false` |
| 3 | 批量克隆 2 | ✅ PASS | 进度「正在克隆 2/2…」；toast「已克隆 2 个会话」；回原当前会话 |
| 4 | 批量重命名 2（加前缀） | ✅ PASS | 标题变 `probe…`；回原当前会话 |
| 5 | 批量导出 2（ZIP） | ✅ PASS | SAF 建议名 `.zip`；保存后 zip 含 2 个 HTML（380,522 / 366,994 B），`testzip=None`；从 Download 删除 |
| 6 | 批量删除 2 | ✅ PASS | 确认框列出两条；toast「已删除 2 个会话」；无 `probe` 残留 |
| 7 | 单选中「更多」菜单 | ✅ PASS | 继续 / 重命名 / 克隆 / 分叉 / 导出 HTML / 删除会话 6 项 |
| 8 | 整页（非四栏）布局 | ✅ PASS | 已选 1 + 全选/取消 + 底部操作条，无溢出 |
| 9 | 批量删除含当前会话 | ⚠️ UNKNOWN | 未实测；代码路径 = 删除后 `newSession()` 重新锚定 |
| 10 | 流式中途批量克隆/导出 | ⚠️ UNKNOWN | 未实测 |
| 11 | 手机端 | ⚠️ 未装 | 手机仍 v1.4.3 / 252 |
| 12 | 闸门 | ✅ PASS | analyze 0；逻辑 **56/56**；三处 APK 哈希一致（最终 `60c6f7c4…`）；零模型调用 |
| 13 | 批量重命名前缀带尾空格（最终重建复测） | ✅ PASS | 前缀 `probe ` → 标题 `probe Count from 1 to 300…`（空格保留）；首建后修复并重建，最终产物 77,876,582 B / `60c6f7c4…` |
