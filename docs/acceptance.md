# PiPocket 验收记录（PRD §8）

> 逐条 PASS/FAIL。真机：Xiaomi Pad 7S Pro（25053RP5CC，Android 16 / SDK 36，serial 02888C1205441540）
> 与 OPPO PMA110（3B1647011PA00000，Android 16 / ColorOS，360dp 手机）。
> 更新日期：**2026-09-28**，同步到 **phase-81**（phase-77~80 的共享改动**手机端逐项复验**：
> M1 顶栏 / M2 菜单锚点 / M3 旋转保留输入 / M4 overflow+logcat / M5 扩展上屏 ISSUE-065 / M6 A4 计数
> ISSUE-066 / M7 O10 装包回显 / M8 bash-node O2·D5 / M10 全页体检 16 档 0 越界 / M11 PiPoG 深色抽查。
> ⚠️ **档位口径**：M1~M4/M6~M8/M10/M11 含竖屏 360dp 证据；**M5 的手机卡实拍是横屏 792dp，竖屏 360dp
> 同卡未单独实拍**（夹具文案太短、省略号未触发）。
> **D8 更正**——`kimi-k2.6` 就在 `get_available_models` 里（32 项全 `opencode-go/*`，picker 单屏 7 行、
> 它是第 13 行），ISSUE-063:87-88 的「不在列表 / 切不回」是可见性假象；手机档新缺陷
> **ISSUE-067 旋转丢引擎页回执**已修并复验；交付 **v1.1.5 / 117**）。
> 本文件只记**验收结论**；逐 phase 的过程叙述与真机验收明细在 `docs/progress.md`。

## 1. 主线闸门（B1 纯本机架构，ISSUE-017~021）

| # | 验收项 | 结果 | 证据 |
|---|--------|------|------|
| ISSUE-017 A | ARM64 node 在真机跑通 | ✅ PASS | 闸门实测（phase-04） |
| ISSUE-017 B | pi 0.85.1 RPC 模式真机跑通 | ✅ PASS | 同上 |
| ISSUE-017 C | App 沙盒内 exec node 成功 | ✅ PASS | phase-05 |
| **ISSUE-017 D** | **长时间稳定性** | ⚠️ **部分验证 → 已关闭（2026-09-23，phase-49）** | O3 首轮实测抓到真问题：ColorOS 切后台 26 秒 `o-stop` 杀进程（前台 Service 无效）→ ISSUE-050 三层加固 + 加白后后台存活 ≈30min、force-stop 自动恢复 PASS；**分场景长测（息屏/断网）用户拍板跳过**。见 §6 O3 |
| ISSUE-018 | 引擎资产入 APK + 首启落盘 + 通信实测 | ✅ PASS | phase-08；后续 ISSUE-032 加了 `assetVersion` 版本判定，当前资产 = **5（pi 0.87.1）** |
| ISSUE-019 | 引擎服务化 + 聊天页 E2E（流式/统计/停止） | ✅ PASS | phase-09 |
| ISSUE-020 | key 录入 → 写私有目录 auth.json + 供应商状态 | ✅ PASS | phase-09/10；供应商目录已扩到 **38 家**（phase-13 + ISSUE-024 补 moonshotai；phase-81 复核 `app/lib/providers.dart` 共 38 条 `ProviderSpec`） |
| ISSUE-021 | 内置 bash 工具链工具调用闭环 | ⚠️ **结论修正：见 ISSUE-044** | phase-10 当时判 PASS **是误判**——`libiconv.so` 错命名使 bash 一直链接失败，且工具卡实时输出从不上屏，两个 bug 互相掩盖。phase-44 真机修复并 E2E 复验（工具卡显示真实 `bash-link-fixed-99`），另加 `tools/check-engine-libs.dart` 守护 |

## 2. 页面验收（PRD §2）

| 页面 | 验收项 | 结果 | 备注 |
|------|--------|------|------|
| P1 引擎页 | 引擎状态卡 / key 一次性录入（不回显）/ 工作目录选择 | ✅ PASS | 远程桥接已移除（B1 拍板）；工作目录经 `switch_session` 实现（cwd 无法由 RPC 直设） |
| P1 引擎页 | 状态文案随引擎启停如实翻转 | ✅ PASS | phase-45（ISSUE-045）平板真机双向复验 |
| P1 引擎页 | 扩展加载可见性 + 扩展 `setTitle/setStatus/setWidget` 上屏 | ✅ **PASS（2026-09-28 phase-79 平板 + phase-81 手机；手机实拍为横屏 792dp）** | 平板（phase-79）：登记 `fixtures/uidemo2.ts` → 重启引擎 → `/uidemo2`（零 token）→ 卡片实拍「标题：TITLE-MARKER-7788 / 状态 uidemo2：K1-状态-已写入 / W1-line-1 / W1-line-2」；跨 Tab 可达 + 取消路径 + 停引擎清空落点均 PASS。**手机（phase-81，v1.1.5/117，横屏 792dp 实拍）**：同一夹具在手机引擎页复拍四行逐行命中，`set_editor_text` 命中 `EDITOR-MARKER-8899`、notify 三色各一张（`_scratch/ph/ph31`/`ph32`/`ph33`）。⚠️ **该手机证据是横屏 792dp；竖屏 360dp 同卡未单独实拍**（夹具文案太短，省略号字面触发未取证）。**顺带修掉 v2 重写丢失的上屏回显**（v1.1.0~v1.1.2 只落 bridge 不上屏，issue 正文曾记「上屏成立」）→ `ISSUE-065.md`。**未验证**：窄屏省略号的字面触发、手机侧清除语义/停引擎清空落点（只有平板证据） |
| P2 会话列表 | 真数据列表 / 继续 / 新建 / 搜索 | ✅ PASS | 搜索为 phase-36（ISSUE-040） |
| P2 会话列表 | 删除 / 重命名 / 导出 HTML / 克隆 / 分叉 | ✅ PASS | phase-16（ISSUE-012）全量实现（`session_manager.dart`）；**fork 在线回归已 PASS**（§6 O4，phase-64）；手机端长按菜单 + 导出 HTML 回执 phase-76 复验 PASS |
| P3 聊天页 | 流式渲染 / 发送 / 停止 / 模型与思考双 chip / 用量费用条 | ✅ PASS | phase-09/10，打字机与平滑跟随由 phase-30（ISSUE-025）补强；顶栏长模型名重排（ISSUE-063）后手机竖/横屏 phase-76 复验 PASS，**phase-81 手机 360dp 再用 43 字符模型名复验 M1 PASS**（竖屏 chip 240dp 内省略、与思考 chip 间距 7.0dp；横屏 chip 收 863px 不重叠） |
| P3 聊天页 | 工具调用折叠卡显示实时输出 | ✅ PASS | **phase-44 才是真 PASS**（见 §1 ISSUE-021 修正）；按 `toolCallId` 精确回填 |
| P3 聊天页 | steer/followUp 询问、立即压缩、长按分叉 | ✅ PASS（compact 收益不可证） | 在线回归 phase-64 PASS（§6 O4）；**手机端 steer 弹窗/投递 phase-76 复验 PASS**（并修掉 v2 发送入口丢失，ISSUE-063）；compact 回执具体数字与上下文占位为 phase-66（ISSUE-060），**压缩收益不可证**见 §6 O11。**⚠️ 手机端 compact 从未验证**（phase-81 未做，见 §6 O12 末） |
| P3 聊天页 | 附件：文本内联 + 图片 base64 + PDF/Office 明确拒绝 | ✅ **全通道 PASS（三面均有真机证据；手机侧只验了文本面）** | phase-35（ISSUE-028）真机端到端 PASS；**手机 SAF → 文本内联 → 模型 phase-76 复验 PASS**；**图片的模型描述 phase-78 平板实测 PASS**（小米平板：SAF 选 1200×800 探针图 → chip `vision_probe.png · 32KB` → `deepseek-v4-flash-vision-exp` 正确报出「蓝三角（左上）/ 黄方块（居中）/ 红圆（右下）」与逐字母 `V-I-S-I-O-N-9-1-9-7`；见 §6 O5）。**手机侧图片附件仍未实测**（phase-81 只验了 M3 的文本口径，附件 chip 旋转变体也未做） |
| P3 聊天页 | 本地命令 `/cd /pwd /ws /help` | ✅ PASS | phase-28（ISSUE-029 阶段 2） |
| P3 聊天页 | 复制最后回复 / 连通性自检 | ✅ PASS | phase-35（ISSUE-037/039），自检 0.9s 回复 OK |
| P4 设置页 | PRD §5 全部 42 项映射（12 分组，无空白项） | ✅ PASS | phase-15（ISSUE-013）+ `engine_args.json` 启动参数机制，真机验证 |
| P4 设置页 | 扩展与技能安装面板文案如实 | ✅ **PASS（2026-09-27 phase-77 修复；phase-81 手机 360dp 复验）** | 2026-09-23 实测：`pi install ./local/path` → `Installed`（退出码 0）；`pi install npm:lodash` → **`spawn npm ENOENT`**（退出码 1）。phase-77（ISSUE-064 C1）起对话框**只列 `./local/path`**、并注明 `npm:` 不可用。**手机 360dp（phase-81）**：装包确认框文案完整、target 原样回显、可取消（M7，`_scratch/ph/ph35`）。**未验证**：手机侧未做「helper 中不再出现 `npm:@foo/bar`」的逐字断言。要让 `npm:` 真可用仍需按 §6 O8 接入 |
| 「关于」 | 版权说明 / 真实 pi 版本 | ✅ PASS | 设置页内联卡（`settings_page.dart`），版本号经内嵌 node 实探；PRD 原列的独立 P5 由该卡承载 |
| 全平台 | 窄屏 <700dp 自适应（底部 NavigationBar） | ✅ PASS | phase-42（ISSUE-042）OPPO 360dp 四页真机无裁切；宽屏 NavigationRail 平板 PASS；phase-76（ISSUE-063）顶栏重排后手机竖/横屏 + PiPoG 复验无重叠（v1.1.1）；**phase-81（v1.1.5）手机 360dp 全页体检 16 档位（竖 8 + 横 8）越界 = 0**，`/` 命令条无裁切 |
| 全平台 | **平板四栏宽屏（≥1101dp）** | ✅ **PASS（2026-09-27 phase-77，ISSUE-064）** | 小米平板横屏 1280dp：rail 76 + 会话 272 + 聊天 636 + 引擎面板 296 四栏并置，逐页无裁切/重叠；长模型名 chip 省略不推挤、统计条保留「上次自检」、设置数值行不碰撞；**双 flavor（PiPoC/PiPoG）均复验**。该路径是 phase-76 唯一未连机项，本轮补齐。**手机 360dp 侧（phase-81）**：手机永不渲染 `wide`（`_EnginePaneState`/rail 版本位不可达），故四栏本体不变；但共享代码里手机能命中的 **T2 菜单锚点 / T5 旋转保留输入 / T1 按钮 overflow** 三项已逐条复验 PASS，并抓到同族新缺陷 **ISSUE-067**（旋转丢引擎页回执，已修） |

## 3. 工程质量

| 项 | 结果 | 证据 |
|----|------|------|
| `dart analyze` 零错误零警告（含 strict-casts/inference/raw-types） | ✅ **2026-09-28 phase-81 复验 PASS** | 本机 Flutter SDK `F:\flutter-sdk`（Dart 3.13.4）执行 → `No issues found!`（`_scratch/ph/ph60_dart_analyze.txt`） |
| 纯逻辑测试全绿 | ✅ **2026-09-28 phase-81 复验 PASS** | `tools/run-logic-tests.ps1` → **18/18 全部通过**，退出码 0（`_scratch/ph/ph62_logic_tests.txt`） |
| 平板/宽屏专有缺陷 | ✅ **已修（2026-09-27 phase-77，ISSUE-064）** | 6 修 + 1 文案：rail 版本号陈旧（v1.1.0→v1.1.2，版本位只在 tablet/wide 渲染）、聊天「更多」菜单按整窗定位压住引擎面板、平板旋转丢 ChatPage 状态（附件/流式/输入）、引擎面板按钮长回执 RenderFlex overflow、自检失败仍落盘造成假「上次自检 ✓」、面板长路径静默裁切、装包对话框仍列已死的 `npm:`。**手机 360dp 复验（phase-81）**：可命中的 T2/T1/T5 三项 PASS（见 §2 四栏行），不可命中的项不经手机验证 |
| 手机端专有缺陷（旋转跨密度重建） | ✅ **已修（2026-09-28 phase-81，ISSUE-067）** | 旋转后引擎页「上次自检」回执丢失、转回不恢复：`_loadReceipt()` 只给全局 `ValueNotifier` 赋值，而 `ValueNotifier` **赋同一个值不通知** → 重建出的新 VM 拿不到回执；修法 4 行（补 `_onReceipt()`），v1.1.5/117 竖→横→竖三档复验 PASS（`_scratch/ph/ph80/ph81/ph82_fixcheck_*`） |
| 引擎资产守护 | ✅ **2026-09-28 phase-81 复验 PASS** | `dart run tools/check-engine-libs.dart` → 扫描 22 个 ELF，文件名/SONAME/DT_NEEDED 自洽（`_scratch/ph/ph63_engine_libs.txt`） |
| EngineService 去 God Object | ✅ PASS | phase-11 拆出 SessionManager / SettingsManager |
| 前台 Service 保活（切后台不中断引擎） | ✅ PASS（真机回归） | specialUse 静默通知 channel=`pipocket_engine_channel`；返回键退后台 pi 存活已在两 ROM 复验（phase-29/ISSUE-030） |
| 后台保活（OEM 省电策略） | ⚠️ 需用户加白（App 引导） | ColorOS 未加白时切后台 26 秒被系统 `o-stop`（前台 Service 无效）；phase-49（ISSUE-050）加白后后台存活 ≈30min、`am force-stop` 后重开 App 自动恢复引擎 PASS |
| 崩溃自愈（指数退避 1/2/4s，上限 3 次） | ⚠️ 逻辑 PASS / 真机不可验 | release 无 run-as、未 root，kill 模拟被拒；`restart_policy` 纯函数 10 断言兜底（ISSUE-031/041） |
| 诊断包 key 脱敏 | ✅ PASS | phase-33（ISSUE-034）三层脱敏，真机包内 grep 不到 key 原文 |
| **已交付 APK 与 HEAD 一致性** | ⚠️ **对账停在 2026-09-23（见说明）** | 当时对账 PASS：APK mtime 09-22 20:24 早于 phase-48 commit 20:59，反查产物 `libapp.so` 内含 phase-48 文案、`assetVersion=3`。**该行已过期**：当前交付 v1.1.5/117 + `assetVersion 5`，**v1.1.0~v1.1.5 五轮都没有重做「APK ↔ HEAD mtime」对账**；phase-81 只做了 `apksigner verify`（同签名 `450abf95…10b556`）+ `install -r` 后 `dumpsys package` 版本确认 + 产物 sha256 落库 → 记为方法学缺口（见 `progress.md` phase-81「已知文档漂移」） |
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
| 09-28 14:1x | **当前交付 APK**（v1.1.5 / 117，phase-81） | ✅ `releases/pipoc-v1.1.5-arm64-release.apk`（70,355,989 B，sha256 `F799C745…A1A49`）/ `pipog-v1.1.5-arm64-release.apk`（70,343,989 B，sha256 `85656A85…81EA`）；同签名 `450abf95…10b556`（与 v1.1.4/v1.1.1 一致）；含 **ISSUE-067 旋转丢引擎页回执修复**。手机 OPPO PMA110（360×792dp）同签名覆盖安装 113→116→117 全部 `install -r`（未 uninstall / 未 pm clear），会话 4 条与 `opencode-go` 凭证保留。⚠️ 构建必须先钉 `JAVA_HOME=C:\Program Files\Java\jdk-22`——PATH 上的 JDK 27 会打断 Gradle `jlink`，两个 flavor 构建全失败（与 `progress.md:592-594/700-704` 同源） |

## 5. 已知限制（实话实说）

- **`pi install` 的四种来源，设备上目前只有一条活着**：
  | 来源 | 状态 | 证据 |
  |---|---|---|
  | `git:` / `https:` / `ssh:` | ❌ 不可用 | `spawn git EACCES`（ISSUE-047 真机三测）；补 git 判 NO-GO（ISSUE-048） |
  | `npm:` | ❌ **不可用（2026-09-23 真机实测）** | `pi install npm:lodash` → `[stderr] Error: spawn npm ENOENT`，退出码 1，耗时 0s。根因同 git：`pi` 的 `core/package-manager.js` 里 `getNpmCommand()` 默认返回裸 `{command:"npm"}`，而 `pi.tgz` 资产**不含 npm**、引擎沙盒 PATH 不含任何 App 目录（与 ISSUE-049 的 `node: command not found` 同源） |
  | `./local/path`（含裸相对名） | ✅ **可用（2026-09-23 真机实测 PASS）** | `pi install pipocket-pkg-probe` → `Installed pipocket-pkg-probe`（退出码 0）；`pi list` 显示已注册进 `User packages`；`pi remove` 后回到 `No packages installed.`。**不需要 npm、不需要 git** |
  | 设置页 `skills/extensions/prompts/themes` 本地路径 | ✅ 可用 | archify 经 skills 路径加载，官方 showcase 9/9（ISSUE-049） |
- **因此 phase-48 的「只列 `npm:` 与 `./local/path`」文案仍偏乐观**：`npm:` 实际不可用。
  → ✅ **已修（2026-09-27 phase-77，ISSUE-064）**：装包对话框不再把 `npm:@foo/bar` 列为合法写法，
  只列 `./local/path`，并注明「npm: 不可用（引擎沙盒无 npm）」；真机对话框文案已复验。
  要让 `npm:` 真可用仍需按 §6 O8 把 npm JS 接入资产。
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
  Python `subprocess` 直接 `execve("node")` 仍找不到，`npm`/`npx` 仍不可用（O8 未做）。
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
- **后台保活依赖用户加白**：ColorOS 实测未加白时切后台约 26 秒被系统 `o-stop`（前台 Service 不豁免）；
  引擎页「后台保活」卡引导一键加白（ISSUE-050）。其他 ROM 的省电策略未逐家实测。
- **多会话并行不支持**（pi 单 runtime）；**OAuth 订阅类登录无法 App 内完成**（PRD §6），仅展示凭证状态。
- **远程桥接（ISSUE-001~005）** 已降级为可选迭代，未实现。
- 侧载分发，非 Play 上架（不为上架改 SAF）。

## 6. 未闭环清单（本轮核查后，按性价比排序）

| # | 事项 | 性质 | 依据 |
|---|------|------|------|
| O11 | ~~compact 效果不可观测~~ | ✅ **已修（phase-66/67）但真机回执证据撤回**：`上下文 —` 占位与超时 180s→10min 有效；**"`~1626 → ~1626` 回执"实为假成功**（pi 返回 `Nothing to compact`，旧代码不检查 `success`），phase-67 已修正为显示真实错误。**真正的成功回执仍未取得**：phase-74 曾判「未复现 stall」，但 **phase-77 在 v1.1.2 平板上复现**（见 O12），故阻塞措辞修正为「仍未取得真数字回执，且 stall 已在平板复现」。**收益不可证**，不列为卖点 | phase-66/67，`ISSUE-060.md` |
| O12 | compact 大会话无响应根因 | ✅ **根因定性完成（phase-67，ISSUE-061）**：本地 mock 复现证明 pi 流程 697ms 无挂点；stall 在 provider 摘要请求（不吐数据/不结束），pi 每次等 `httpIdleTimeoutMs=300s`、重试 3 次 → 最坏 ≈20 分钟才报 `Summarization failed: terminated`。真机 opencode-go 上 `deepseek-v4.1-flash` 与 `qwen3.8-flash` 都复现（非模型特异）。**缓解已落地（phase-68）**：`httpIdleTimeoutMs` 接入设置页「网络」组（5 分钟默认/30s/1m/2m/禁用，重启引擎生效），可把 20 分钟级空等缩到 30s 级。**进度**：v1.0.6 真机验证已完成（phase-69）；Phase 4 诊断版 APK **已撤销**（stall 无法按需复制，phase-74 拍板不需要）。**phase-77 平板复测**：对 11 条 / 5% 的小会话发起 compact，`压缩中…` 正常且**确已计费**（$0.03→$0.04），但**结果回执 6 分钟未到**（45 轮轮询无果），App 与其余 RPC 全程正常 → **stall 在 v1.1.2 平板 + opencode-go 可复现**，非手机独有。**仍缺**：跨供应商对照（需用户录 deepseek 官方 key；设备当前只有 `opencode-go`），因此「真数字回执」依旧取不到。**手机侧 compact 从未验证**（OPPO 360dp 无任何记录；phase-81 未做——成本 1 次模型调用且可能 stall 6 分钟，列为手机侧残余待办） | ISSUE-061 |
| O8 | 把 npm 真接上 | 未验证：`npmCommand = [<nativeLibraryDir>/libnode.so, <npm-cli.js 绝对路径>]` 理论上等价 `node npm-cli.js install <spec>`（`libnode.so` 是唯一确定可 exec 的东西）；代价是 npm 的 JS 包约 5MB 入资产 + bump `assetVersion`。**必须先真机实测**（ISSUE-048 的教训） | 2026-09-23 源码分析 |
| O9 | ~~`pi install ./local/path` 真机验成~~ | ✅ **已关闭（2026-09-23 真机 PASS）**：包放进引擎 cwd 后用**裸相对名**输入即成功（`Installed` + `pi list` 有记录 + `pi remove` 可撤）。绕开输入法污染的办法见 `progress.md`：**别以 `/` 开头**，搜狗英文联想会把 `/` 补成它学过的路径 | 2026-09-23 实测 |
| O10 | ~~装包对话框对输入法污染无防护~~ | ✅ **已修（2026-09-28 phase-80，v1.1.4；ISSUE-066）**：`_cliInstall()` 在跑 CLI 前新增「确认安装目标」对话框，把**最终 target 原样回显**（`将对 pi 执行：install <target>`）再执行；真机复验对话框与文案均正确。**手机 360dp 复验（phase-81）**：标题/正文/按钮完整可见，正文 `install ./probe/pipocket-pkg-probe` 与输入**逐字符相等**（脚本比对 True），点「取消」后 packages 行仍 0 项、CLI 面板无执行痕迹（`_scratch/ph/ph35`/`ph36`）。原先的风险是框只显示尾部、粘贴/输入法联想灌进来的内容用户看不见 | 2026-09-23 |
| O7 | 无障碍 TalkBack 全面覆盖、SAF 单目录授权 | 主动降级为可选 | 二期小项 / ISSUE-029 阶段 3 |
| O6 | 崩溃自愈 kill 模拟真机回归 | 权限受限（需 debug 构建或 root） | ISSUE-031/041 |
| O5 | ~~图片附件的模型描述实测~~ | ✅ **已（平板）关闭（2026-09-27 phase-78，平板真机）**；**手机侧仍未实测**（phase-81 未做，见 §2 附件行） | 造了一张**可判定探针图**（1200×800，含随机码 `VISION9197` + 蓝三角/黄方块/红圆 + 中英文短语），推入 Downloads → App ＋ → MIUI「安全访问」多选对话框（勾选 → 确定）→ chip `vision_probe.png · 32KB` → 模型 `deepseek-v4-flash-vision-exp` **三项图形与方位全对**，追问逐字母回 `V-I-S-I-O-N-9-1-9-7` 正确。**该随机码从未以文本形式进过任何会话**，故可排除「照抄历史文本」的假象（ISSUE-056 时代踩过类似误判）。两点如实记录：① 首次回答把码读成 `VISION917`（少一位），要求「逐字母」后才全对——属模型读被缩放图精度，非通道缺陷；② **不重新附图、仅追问时模型仍能看图**，说明图片随会话历史保留。证据 `_scratch/vision_probe.png`、`_scratch/o5.png` | ISSUE-028 余项 |
| O4 | ~~fork/compact/steer 与 steering/followUp 即时生效的在线回归~~ | ✅ **已关闭（2026-09-25 phase-64，小米平板 v1.0.4，deepseek-v4.1-flash · 思考 max）**：**steer** = 让模型跑 `sleep 40` 的 bash 工具调用，中途发消息选 steer → 工具跑完打印 `SLEPT-40-DONE`，**同一次轮次内**下一次模型调用直接改口答我 steer 的内容；**followUp** = 同样造 `sleep 30` 窗口选 followUp → 本轮把 `SLEPT-30-DONE` 答完才把追问作为新一轮投递，且接住了上一轮"斯大林格勒第一"的上下文；**fork** = 用户气泡尾部「从此处分叉」→ 确认框（"将以「Run exactly…」为起点创建新分支，当前分支保留"）→ 新分支 17 条/$0.0287，原分支 25 条/$0.0382 仍在，会话列表两条并列；**compact** = 菜单「立即压缩上下文」→ 对话框（可填自定义指令）→ 回执「压缩完成」，计费一次，压缩后仍能答对压缩前的排名历史（摘要生效）。compact 的两处**效果不可观测**缺陷另立 ISSUE-060（已在 phase-66 修复并复测，结论见 O11） | ISSUE-012/013/060 |
| O3 | ~~`ISSUE-017-D` 长时间稳定性~~ | ✅ **已关闭（2026-09-23，phase-49）**：O3 首轮实测抓到 ColorOS `o-stop` 26 秒杀进程 → ISSUE-050 修复后真机复测（加白后后台 ≈30min 存活 + force-stop 自动恢复 PASS）；分场景长测（息屏/断网 30m）用户拍板跳过 | §1、ISSUE-050 |
| O2 | ~~ISSUE-049「bash 无 node」`BASH_ENV` 注入~~ | ✅ **已实施且真机实测通过（2026-09-28 phase-80，v1.1.4；phase-81 手机 360dp 复验）**：`BASH_ENV` + `PIPOCKET_NODE_BIN` 注入引擎 env，脚本用 shell 函数（规避 SELinux 拒 exec 私有目录文件）；模型在 bash 工具里 `node -v` → `v26.4.0`。**手机复验**：**同一 bash 会话内连续两次** `node -v` 均 `v26.4.0`（平板未验过的边界）。边界：仅 bash 生效，`sh -c`/直接 execve 与 npm/npx 仍不可用 | `ISSUE-049.md` |
| O1 | 重打 release APK 追平 HEAD | ⚠️ **原先关闭依据已过期 → 记为方法学缺口**：§3 的对账停在 2026-09-23（assetVersion 3），**v1.1.0~v1.1.5 五轮都没有重做「APK ↔ HEAD mtime」对账**；phase-81 只做了 `apksigner` 验签 + `install -r` 版本确认 + sha256 落库 | 2026-09-23；phase-81 复核 |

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
