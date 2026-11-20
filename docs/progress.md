# PiPocket 进度表

> 当前代码基线：**v1.4.4 / 253（2026-10-28；pipocket HEAD = 最新提交）**；
> 本轮发布版本 **v1.4.4 / 253**：`releases/pipocket-v1.4.4-arm64-release.apk`（77,876,582 B，sha256 `60c6f7c4…7eca2c`）；
> 平板已 `install -r` 覆盖安装（2026-10-29 00:09:58，数据保留）；**手机仍 v1.4.3 / 252**；本版 AAB 未打。
> ⚠️ 本表头曾长期停在旧值（2026-09 的 phase-84/v1.1.7 → v1.2.35 → v1.4.2）——2026-10-21 已按 v1.4.3 更正；以本表各 phase 段与 git log 为准。
> 历史头部（保留）：原「当前代码基线：phase-84（平板侧，2026-09-28）」与 v1.1.7/119 的口径**已过期**（那时值：
> `pipog-v1.1.7-arm64-release.apk`（70,345,473 B，sha256 `ECFC976D…DED2FB`）；平板已 `install -r` 覆盖安装（Success，2.57s）
> 并全量复验 PASS（**v1.1.7/119**：F1+F2a+F2d 三合一 + 四栏 + 版本位，见 phase-84 task-19 行）。
> 上一轮交付（phase-81）`releases/pipoc-v1.1.5-arm64-release.apk`（70,355,989 B）/ `pipog-v1.1.5-arm64-release.apk`
> （70,343,989 B），**v1.1.5 / 117**，含 ISSUE-067 旋转丢引擎页回执修复；同签名 `450abf95…10b556`。
> ⚠️ 本行长期停在 phase-68 / v1.0.6（phase-69~80 未回填，属历史纪律漏项）——以本表各 phase 段与 git log 为准。
> ⚠️ 纪律漏项：phase-51~55（设备端 Kotlin/Gradle/Compose，ISSUE-052~055）未在本表登记，仅 git log 与 issues 有记录。
> 每 issue / 阶段一 commit（`phase-XX: 描述`），完成后在本表记录 PASS/FAIL 与 commit hash。
> 验收**结论**台账在 `docs/acceptance.md`（已同步到 phase-147）；本文件是过程与真机明细。

| # | 里程碑 | 状态 | 结果 | commit |
|---|--------|------|------|--------|
| 1 | 批次1：实话实说 + RPC 实测记录 + A1 PRD + A3 issue 列表 + git init | ✅ 完成 | PASS | 见下方 |
| 2 | 批次2：3 套风格 mockup → 用户选定 → A2 规范 + Flutter 静态页 | ✅ 完成（**风格 C Material You 于 phase-07 锁定**，A2 v1.0；A/B 淘汰，mockup 选型不再是待办） | PASS | - |
| 3 | 批次3：ISSUE-001~014 逐个开发 | ✅ 完成（ISSUE-012 会话操作全量 / ISSUE-013 42 项落地；**余项为 fork·compact·steer 在线回归，待用户 key**） | PASS（含待回归） | - |
| 4 | 批次4：ISSUE-015~016 链路走查 + 交付 | ✅ 完成（ISSUE-016 全部交付物） | PASS | `13057ae` |
| 5 | 批次5：移动应用工程评审三连（A 可信 / B 底座观感 / C 功能缺口）+ 二期小项 | ✅ 完成（phase-29~36，ISSUE-030~041） | PASS | - |
| 6 | 批次6：手机窄屏适配 + 滚动/bash 双修 + 平板验收 | ✅ 完成（phase-42~45，ISSUE-042~046） | PASS（两 ROM 真机） | `984c265` |
| 7 | 批次7：插件生态实测（git 来源 / archify / heretic） | ✅ 完成（phase-47~48）：ISSUE-048 补 git 判 **NO-GO 全量回滚**，ISSUE-049 archify 经 skills 路径装成（showcase 9/9） | 结论性完成（开放项见未闭环清单 D5） | `a88851e` |
| 8 | 批次8：O3 长时间稳定性首轮实测 → ISSUE-050 后台保活三层加固 | ✅ 完成（phase-49）：加白后后台存活 ≈30min（对照修复前 26 秒被杀）+ force-stop 自动恢复 PASS；分场景长测用户拍板跳过 | PASS（核心风险已验） | `ea536c2` |
| 9 | 批次9：设备端安卓开发（用户拍板 Termux 路线）→ ISSUE-051 PiPocket ↔ Termux 桥 | ✅ 完成（phase-50）：Termux 工具链 + 无 Gradle 构建脚本 + 广播桥/安装桥 + android-dev skill；**AI 从零建 App → 构建 → 安装 → 运行全链路真机 PASS** | PASS | `2453926` |
| 10 | phase-56：引擎资产升级 0.85.1→0.87.1（assetVersion 4，photon 恢复）+ ISSUE-057 用户消息复制/选取 | ✅ 完成（2026-09-24，18:00 设备窗口内）：两机升级提示→重装→启动全通；平板端到端对话 PASS（0.32% 上下文/$0.0015，无额外 token）；用户气泡双图标+「已复制全文」toast 真机确认 | PASS | `4cbd072` |
| 11 | phase-57/58/59：ISSUE-056 extension_ui 桥 + 渲染层一期 | ✅ 完成（2026-09-24 晚间，OPPO 真机）：信任开关根因修复（此前是 UI 摆设）、jiti 加载 TS 扩展安卓实测可用、/uidemo 转发、select→confirm→input→notify→setStatus→setWidget 六连全通、零 token（$0.0000）；markdown 子集渲染一期落地（9/9 测试）。平板侧回归与 D12/13/15 留下轮 | PASS（OPPO 单机） | `1e12227` `56a61a0` `7854d55` |

## commit 记录

- （批次1）phase-01: A1 PRD + A3 issue 列表 + RPC 实测记录
- （批次2）phase-02: ISSUE-006 RPC 补测（12 项 PASS）+ 3 套风格 mockup + Flutter 3.47.5 就
- （批次2）phase-03: A2 草案 + Flutter 静态页
- （批次2.5）phase-04: B1 拍板变更 + 闸门A/B PASS
- （批次2.5）phase-05: 闸门C PASS（App 沙盒 exec node 成功）
- （批次2.5）phase-06: 移除二维码/配对遗留，P1 改引擎页
- （批次2.5）phase-07: A2 v1.0 锁定 C + 主题颜色选择器
- （批次2.5）phase-08: ISSUE-018 PASS——资产入APK(130MB)+解压+沙盒pi+通信实测(flash/off)
- （批次2.5）phase-09: ISSUE-019/020 PASS——引擎服务化+聊天页E2E（默认flash+off）+主题切换时序修复
- （批次2.5）phase-10: 模型/思考双chip拆分 + ISSUE-021 bash工具链PASS（工具调用闭环）+ 会话列表真数据
- （批次2.5）phase-10.2: 删除误生成文件
- （批次2.5）phase-11: EngineService 去 God Object（SessionManager/SettingsManager）+ 前台 Service 保活
  + 编译错误清零（dart analyze 无问题）→ 真机回归 PASS（引擎运行中 + isForeground=true）
- （批次4）phase-12: 签名 release APK v1.0.0（54.8MB，keystore + Gradle 签名配置）+ ISSUE-016 文档交付
- （批次4）phase-13: 全部供应商凭证录入（30+ 家 + baseUrl/参数）→ 真机验证 PASS
- （批次4）phase-14: README 终稿（根 + app）→ **ISSUE-016 全部交付物完成**
- （批次3）phase-15: ISSUE-013 设置页 42 项落地（12 分组）+ engine_args.json 启动参数机制 → 真机验证 PASS
- （批次3）phase-16: ISSUE-012 会话操作全量（克隆/长按分叉/聊天页菜单/流式 steer-followUp 询问）→ 真机部分 PASS（fork/compact/steer 待用户 key 回归）
- （批次3）phase-17: release APK 重打追平 phase-16 + 清理沙盒残留文档（install2.md / install.md 还原）
  + ISSUE-022/023 规格 → 真机覆盖安装 PASS（数据保留）
- （批次3）phase-18: ISSUE-022 第 1~3 项——key 剪贴板导入 + 首启引导状态机 + unknown 模型显示回退
  → 真机逐项验证 PASS（`pm clear` 模拟全新安装走完引导全流程）
- （批次3）phase-19: ISSUE-022 P0——「错误被静默丢弃」修复（pi 失败时 `message_end.content`
  为空数组，错误在 `errorMessage`+`stopReason:'error'`）→ 红色错误卡 + `_friendlyError()` 归因
- （批次3）phase-20: 剪贴板解析截断 bug——`parsePastedKey` 抽为顶层函数（含 `=` 的 key 不再被腰斩）
- （批次3）phase-21: **ISSUE-024**——Kimi/Moonshot 401 归因（非 App bug，是供应商目录缺项）：
  补入 `moonshotai-cn`（api.moonshot.cn/v1）与 `moonshotai`（api.moonshot.ai/v1）
  + `kimi-coding` 加「订阅专用、不接受开放平台 key」显式警示 → 假 key 实测路由正确
- （批次3）phase-22: ISSUE-024 收尾——模型列表缓存随引擎重启失效修复（换供应商后模型
  不出现）+ 聊天页空态文案写死 `deepseek-v4-flash` 改动态 → 真机全流程 PASS
- （批次4）phase-23~28: ISSUE-023/025/026/027/028/029（查证与落地，详见各 issue 与 git log）
- （批次4）phase-29: **ISSUE-030** 引擎生命周期止血——Shell PopScope + `moveTaskToBack` 通道
  （返回键退后台，不销毁 Activity）+ 引擎退出（含崩溃）时同步关闭前台 Service 通知
- （批次4）phase-30: **ISSUE-031** 引擎自愈与回前台对账——崩溃指数退避自动重启（1/2/4s，
  上限 3 次，仅非用户停止；计数只在用户显式启停时归零防 crash-loop）+ `WidgetsBindingObserver`
  resumed 对账 + 引擎页展示重启次数
- （批次4）phase-31: **ISSUE-032** 引擎资产版本号——engine_manifest.json（assetVersion=2）+
  marker 改 JSON + needsUpdate 判定（旧文本 marker 一律按需重装）+ 引擎页 force 重装接线
  + README bump 纪律
- （批次4）phase-32: **ISSUE-033** 纯逻辑抽出 + 测试底座——ChatReducer/EventOutcome
  （chat_page 去 49KB 状态机）+ key_parse/workspace_paths 无 flutter 依赖化；
  `app/test/logic/` 四个纯 dart 测试 75 断言全绿（收编 _scratch 抄写体为 import 真实现）
  + `tools/run-logic-tests.ps1`
- （批次4）phase-33: **ISSUE-034** 引擎日志落盘 + 一键诊断导出（三层脱敏，
  真机实测包内 grep 不到 key 原文）
- （批次4）phase-34: **ISSUE-035/036** PiPocket 应用名 + π 自适应图标 + 主题色闪屏
  （含深色变体）+ 自绘通知图标；Shell 层 SafeArea 统一消费底部 inset；删 data.dart；
  strict-casts/inference/raw-types 全开（修 11 处类型缺口）
- （批次4）phase-35: **批次C**——ISSUE-028 文件插入（＋按钮 + SAF picker 通道 + 闸口 +
  文本内联/图片 base64 双通道 + 流式带 images + PDF/Office 明确拒绝）；
  ISSUE-037 复制最后回复（菜单入口，长按被 SelectableText 消费）+ 语义化；
  ISSUE-038 渲染优化（_items 脏标记缓存 + ObjectKey）；ISSUE-039 一键连通性自检
  （确认弹窗 + content 非空判定，真机 0.9s 回复 OK）
- （批次4）phase-36: **二期**——ISSUE-040 会话搜索（标题/工作区过滤，零新增 IO，
  防抖 + 搜索态显示 cwd 短名）；ISSUE-041 重启策略纯函数化 RestartPolicy
  （10 断言兜底 ISSUE-031 真机不可验部分）
- （批次4）phase-42: **ISSUE-042 手机窄屏自适应**——main.dart 按 `maxWidth<700dp`
  在底部 `NavigationBar` 与 `NavigationRail` 间切换（ui-spec §1 终于落地）；
  引擎页状态/按钮行、聊天页 chip 行、自检三按钮行改 `Wrap`；ModelChip 限宽；
  设置页内置工具 GridView 改窄屏单列 → OPPO 360dp 四页真机 PASS（无裁切/不重叠）
- （批次4）phase-43: **ISSUE-043 聊天列表「拖不动」**——自动跟随与用户拖动抢滚动：
  判定从「距底 80dp」改「贴底 2px」+ 拖动期间只在"向下且贴底"才开跟随 +
  `_selfScrolling` 自滚动标记（jumpTo 也派发 Start/Update/End，不加标记会自己关掉跟随）；
  规则抽成纯函数 `ScrollFollow.nextFollow` + 20 断言测试 → OPPO 真机 PASS
  （慢速上拖跟手、↓回底、流式期间保持贴底）
- （批次4）phase-44: **ISSUE-044 内置 bash 全废 + 工具卡看不到实时输出**（两个 bug 互相掩盖）：
  ① `libbash.so` 的 DT_NEEDED 是 `libiconv.so`，资产却错命名成 `libiconv.so.2`
  → bionic 只按精确文件名找（exec 场景无 SONAME 兜底）→ bash 一直链接失败；
  改名为真身名、删死重 `libtinfo.so.6`、`assetVersion` 2→3；
  ② `chat_reducer` 回填 tool_execution_end 时要求 `runningTool==true`，而 pi 是
  **先 message_end 重建块再 tool_execution_end** → 实时工具卡永远「（运行中）」、
  输出从不上屏（ISSUE-021 的"PASS"因此是误判）；改为按 `toolCallId` 精确配对；
  新增 `tools/check-engine-libs.dart` 守护（文件名/SONAME/NEEDED 自洽）
  → OPPO 真机 E2E PASS：工具卡展开显示真实 `bash-link-fixed-99`
- （批次5）phase-45: **ISSUE-045 平板验收 + 引擎页两处过期文案**：
  小米平板 25053RP5CC（Android 16，854dp 宽 NavigationRail）全链路 PASS——
  覆盖安装（凭证保留）→ `assetVersion` 3 无需重装 → 重装资产 → 启动引擎（pi 进程存活）
  → 四页无溢出 → E2E 模型 bash 跑 `echo tablet-ok-99echo tab` →
  **展开工具卡显示真实输出**（ISSUE-044 双修在第二款 ROM 复验通过）；
  验收顺带抓到 `_WorkspaceCard` 读 `status.value` 却未订阅（`const` 复用导致文案冻结）、
  `_installMsg` 引擎启动后常驻 —— 已修（订阅接线 + 非运行时才显示安装提示），
  平板真机双向复验（启动翻文案/停止恢复）；另修 `tools/run-logic-tests.ps1` 缺 BOM
  导致 PowerShell 5.1 解析失败，官方 runner 恢复 7/7 全绿（退出码 0）
- （批次5）phase-46: **ISSUE-046** 删冗余测试（`clipboard_key_test` 与 `key_parse_test` 重复、
  `widget_test` 本机 flutter_test 起不来）——3 条独有用例收编后 22 断言全绿（`acc80f9`）
- （批次7）phase-47: **ISSUE-047** 用户指定两插件实测装不上——`git:`/`https:` 系列全灭
  （`spawn git EACCES`）+ 两仓库本非 pi 包；只记录不修（`836ac0c`）
- （批次7）phase-48: **ISSUE-048/049** 补 git 判 **NO-GO 全量回滚**（AGP 只打包 `.so` 后缀 +
  SELinux 拒 exec 私有目录文件）；archify 改走 pi 原生 skills 路径**真机装成**（官方 showcase
  9/9、0 warnings）；heretic 判不可行；新发现 gap「bash 无 node」记 ISSUE-049 待拍板；
  UI 文案止损（安装对话框只列 `npm:` 与 `./local/path`）（`a88851e`）
- （核查）2026-09-23: 用本机 Flutter SDK（`F:\flutter-sdk`，Dart 3.13.4）**复验**：
  `dart analyze` → No issues found；`tools/run-logic-tests.ps1` → 7/7 全绿退出码 0；
  `dart run tools/check-engine-libs.dart` → 22 个 ELF 自洽。并从已交付 APK 反查确认其
  **已含 phase-48 文案**（`libapp.so` 内 utf-16le 新文案命中、旧 ssh 写法 0 命中、
  `assetVersion` 3、jniLibs 无 `libgit.so`）→ 交付物无需重打。
  同步修 `docs/acceptance.md`（原冻结在 phase-13）与本表批次2/3 状态行。
- （批次8）phase-49: **ISSUE-050 后台保活加固**——O3 首轮实测抓到 ColorOS 切后台 **26 秒 `o-stop` 杀进程**
  （前台 Service 无效，`START_NOT_STICKY` 无任何恢复路径）；三层加固：引擎页电池白名单卡
  （`REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` 一键拉起系统对话框 + ColorOS 指引）+
  前台 Service `START_STICKY`（系统重启时通知如实改「已被系统停止」）+
  `engine_active` 标记（用户停止才删，重开 App 自动恢复；自愈放弃时同步删标记）；
  真机复测：加白后后台存活 **≈30 分钟**（对照修复前 26 秒），`am force-stop` 模拟进程死亡后
  重开 App **引擎自动拉起 PASS**；分场景长测用户拍板跳过（`ea536c2`）
- （批次9）phase-50: **ISSUE-051 设备端安卓开发桥**——用户拍板走 Termux 路线（已装 Termux）：
  ① Termux 工具链就位（openjdk-17/21、aapt/aapt2、d8、ecj、dx、apksigner、zipalign；
  设备 DNS 故障 → PC 代下 47 个 .deb 本地安装，后配 FlClash 代理 `127.0.0.1:7890`）；
  ② `~/bin/android-build.sh` 无 Gradle 流水线（aapt→javac→d8→zipalign→apksigner，
  日志/退出码落盘；Termux 的 android.jar 无框架资源 → 用设备自带 framework-res.apk 当 -I）；
  ③ 桥：`am startservice`/`am start` 从 App UID 调用被系统拒（`com.android.shell` 归属不符），
  改为 App 内 `TermuxBridgeReceiver`（签名级权限）+ 原生 `startForegroundService`，
  AI 用 `am broadcast --user 0` 触发；安装走 FileProvider + 系统安装器；
  ④ 工作区 `/sdcard/AndroidDev`（模板工程 + 项目级 `android-dev` skill）；
  ⑤ **端到端真机 PASS**：AI 从零建 App → 设备内构建 → 安装 → 运行（界面 `Hello AI from PiPocket`）；
  资产入库 `ondevice-android/`（脚本/模板/skill/README）

## 真机验收记录（O3 长时间稳定性首轮实测 + ISSUE-050 后台保活，2026-09-23）

设备 OPPO PMA110（`3B1647011PA00000`，Android 16 / ColorOS）。release 57,491,314 B
（21:07 构建、21:08 覆盖安装，凭证保留）。

### 首轮实测：抓到真问题（修复前，phase-49 前）

| 时间 | 事件 |
|---|---|
| 20:19 | 启动引擎（pi pid 25060，`isForeground=true`） |
| 20:40:53 | 用户 Zoom 会议从画中画恢复全屏 → PiPocket 被 pause/stop（失去前台） |
| **20:41:20.433** | **仅 26 秒后系统杀进程**：`am_kill [pid=19833, oom_adj=200, "stop com.pipocket.pipocket due to o-stop(40)"]`（exit-info reason=13，非崩溃/非用户操作） |
| 20:41–21:08 | 10+ 分钟无任何恢复（`START_NOT_STICKY` + 无标记机制） |

### 加固后复测（ISSUE-050）

| 验证项 | 结果 |
|---|---|
| 电池白名单引导 | 21:09 点「允许后台运行」→ 系统豁免对话框实拍 `_scratch/o3_ui3.xml`；加白后 `dumpsys deviceidle whitelist` 含 pipocket；引擎页卡片翻绿（`_scratch/o3_resume.png`）✅ |
| 切后台存活 | 21:10:34 切后台 → 21:41:04 仍存活 **≈30 分钟**（对照：修复前 26 秒被杀）；期间无新增 `am_kill pipocket` ✅ |
| force-stop 自动恢复（C 层） | 21:41:12 `am force-stop` → 重开 App → 21:41:38 **引擎自动拉起**（app 26306 / pi 13937 子进程 / `isForeground=1`）✅ |
| `START_STICKY`（B 层） | 加白后系统不再杀进程 → **未触发**（如实记录，不判 PASS） |
| 采样证据 | `_scratch/o3_sample.log`（20:19–21:41，含被杀/加白后存活/force-stop 三段） |
| 分场景长测（息屏/断网 30m） | **用户拍板跳过**（核心风险已由上述覆盖） |
| 静态检查 | `dart analyze` 零问题；逻辑测试 7/7 退出码 0 ✅ |

## 真机验收记录（设备端安卓开发 ISSUE-051，2026-09-23/24，小米平板 25053RP5CC）

目标：用 PiPocket 的 AI 在设备上写 Java App，构建与安装全在设备内完成（Termux 工具链）。

### 准备与关键实测

| 项 | 结果 |
|---|---|
| Termux 工具链 | openjdk-17/21、ecj、dx、d8、aapt、aapt2、apksigner、zipalign 全部可用（设备 DNS 直连不通 → PC 代下 47 个 .deb 本地安装；后配 FlClash 代理 `127.0.0.1:7890`，`apt update` 通）✅ |
| 构建脚本 | `~/bin/android-build.sh`（aapt→javac→d8→zipalign→apksigner）；`~/hello` 试跑 `last_exit=0`、v2+v3 签名 ✅ |
| 探针 App 三路对照 | `native startService` ✅ / `native startForegroundService` ✅ / `am startservice` ❌ `Can't start from invalid source` ✅（结论性） |
| Termux 侧门槛 | 首败：`RunCommandService requires allow-external-apps=true`（运行中进程未重载）→ 重启 Termux 进程后通过 ✅ |

### 端到端（AI 全流程）

| 步骤 | 结果 |
|---|---|
| AI 建工程 | 读 skill → `cp -r template MyApp` → 改标题文案 ✅ |
| AI 触发构建 | `am broadcast --user 0 … TERMUX_RUN` → `bridge.log: OK fgs …` → `.build/last_exit=0` → `MyApp/build/app-debug.apk`（12,691 B）✅ |
| AI 触发安装 | `am broadcast --user 0 … INSTALL_APK` → `bridge.log: OK install …` → `com.miui.packageinstaller` 拉起 → `com.example.myapp` 装机 ✅ |
| 运行 | 界面为 AI 写的 `Hello AI from PiPocket`（`_scratch/tab_ai_e2e.png`）✅ |
| 证据 | `_scratch/tab_ai_bridge.log`、`_scratch/tab_ai_build.log`；探针结论见 `ISSUE-051.md` |

### 本轮踩的坑（值得记）

- App UID 调 `am broadcast` **必须显式 `--user 0`**（默认 user -2 触发跨用户权限拒绝；AI 自己发现并修好）
- `am` CLI 从 App UID 用不了：`am startservice` → invalid source；`am start` → `package=com.android.shell does not belong to uid`（都因 am 硬编码 shell 包名）
- MIUI 的 `adb install` 要求「USB 安装」开关 + **屏幕解锁**（锁屏时 `INSTALL_FAILED_USER_RESTRICTED`）
- Java 代码不能用 lambda/方法引用（javac + stub `android.jar` 找不到 `LambdaMetafactory`）→ 用匿名内部类
- Termux 的 `android.jar` 只有 class 没有框架资源 → aapt 用 `/system/framework/framework-res.apk` 当 `-I`
- MIUI 不允许外部冷启动被 `am kill` 的 Termux → 桥依赖「Termux 保持运行」，失败写 bridge.log 提示用户打开 Termux

## 真机验收记录（设备端 Kotlin 开发 ISSUE-052 · 档 1，2026-09-24，小米平板 25053RP5CC）

目标：设备端无 Gradle 流水线支持 **Kotlin** + 编译换 **API 36 android.jar**（不引入 Gradle/androidx）。

### 交付

| 项 | 结果 |
|---|---|
| Kotlin 2.4.20 | `dpkg -i` 离线安装（apt 代理未开 → PC 代下 87.7MB .deb；`run-as` 读不了 /sdcard，.deb 经 `/data/local/tmp` 中转）✅ |
| API 36 android.jar | PC SDK `platforms/android-36/android.jar`（26.5MB）→ `/sdcard/AndroidDev/.tools/android-36.jar` ✅ |
| core-lambda-stubs.jar | build-tools 36.0.0（16.7KB）→ `.tools/`；javac 编译 lambda 必需（AGP 同款做法）✅ |
| android-build.sh | 支持 Java/Kotlin：新增 kotlinc 步骤、stdlib 自动 dex 进包、`classes*.dex`；新增 exit 19；`TOOLS` 可用环境变量覆盖 ✅ |
| skill / AGENTS / 模板 | SKILL.md 增 Kotlin 流程/错误码 19/混编方向限制；新增 `template-kotlin/`；AGENTS.md 更新 ✅ |

### 真机测试（Termux UID，与线上脚本/工具完全一致）

| 用例 | 结果 |
|---|---|
| Kotlin 工程构建（template-kotlin） | `last_exit=0`，APK **672,147 B**（含 stdlib），`apksigner verify` 通过 ✅ |
| Java 回归（template + LambdaProbe 含 lambda） | `last_exit=0`，APK **12,691 B**（与 phase-50 一致）；**Java lambda 编译通过（旧限制解除）** ✅ |
| 装机运行 | `adb install` Success → 启动 → 界面 `KOTLIN · ON-DEVICE · BUILD`（lambda `joinToString{}` 运行正确），截图 `_scratch/tab_kt_e2e.png` ✅ |
| 桥路径（PiPocket 触发） | ✅ **用户真机验收 PASS（01:26）**：pi 建 KotlinDemo → `bridge.log: OK fgs`（01:25:50）→ `last_exit=0`，APK 672,147 B → `OK install`（01:26:31）→ 装机界面 `来自 PiPocket 的 Kotlin`（`_scratch/tab_kt_bridge_e2e.png`） |

### 新踩的坑

- `run-as com.termux` 进程**读/写都碰不了 /sdcard**（存储挂载隔离；phase-50 只记了"写不行"）→ 中转一律 `/data/local/tmp`
- Termux（untrusted_app）**写不了 `/data/local/tmp`**（SELinux `shell_data_file`）→ 可写目录用 Termux 私有目录
- `pm grant com.android.shell com.termux.permission.RUN_COMMAND` 无效（该权限 prot=dangerous 但 shell 未申请）→ shell 无法直接触发 Termux RunCommandService
- kotlinc 首次运行报 jansi `libc.so.6` 警告（无害，`-version` rc=0）；Kotlin 构建整体 30~60s

## 真机验收记录（设备端 Jetpack Compose 探针 ISSUE-055，2026-09-24，小米平板 25053RP5CC）

目标：验证平板上能否编译并运行 Jetpack Compose（AGP 9 内置 Kotlin 路线）。

| 用例 | 结果 |
|---|---|
| Compose 工程构建 | `BUILD SUCCESSFUL in 1m 1s`（35 tasks，含依赖下载），APK 10,762,822 B，`last_exit=0` ✅ |
| 装机运行 | `adb install` Success → 界面 `Compose on device!` / `AGP 9 + Kotlin 2.2 + Compose 1.11`（`_scratch/tab_compose_probe.png`）✅ |
| 版本对齐 | compose 插件 **2.2.10** = AGP 内置 Kotlin（缓存 `kotlin-compiler-embeddable/2.2.10` 核实）；UI **1.11.4**（compileSdk 36 上限，1.12+ 需 37）；material3 1.4.0；activity-compose 1.11.0 |
| 产品化 `template-compose` | 模板真机构建 `BUILD SUCCESSFUL in 19s`（APK 10,762,810 B）；skill 路线表加 Compose 行 + 版本锁定约定；已部署 `/sdcard/AndroidDev/template-compose` ✅ |
| 桥路径（pi 用 template-compose 建工程） | ✅ **用户真机验收 PASS（03:20）**：pi 建 ComposeDemo（计数器）→ `BUILD SUCCESSFUL in 18s` → `OK install` → 装机运行；点按 3 次计数到 3（`_scratch/tab_compose_bridge_e2e.png`、`tab_compose_counter3.png`） |

**结论**：Compose 可行（构建 1 分钟级、APK 10.8MB），已产品化为 `template-compose`。

## 真机验收记录（设备端 Gradle 产品化 ISSUE-054 · 档 3 落地，2026-09-24，小米平板 25053RP5CC）

目标：把 ISSUE-053 探针配方产品化——一键 SDK 组装 + 与轻量路线同约定的 Gradle 构建脚本 + 模板 + skill。

### 交付

| 文件 | 作用 |
|---|---|
| `setup-gradle-sdk.sh` | 从 `.tools/sdk-meta` 一键组装 `~/android-sdk`（幂等，`--force` 重建；缺 gradle/aidl/元数据时明确报错） |
| `gradle-build.sh` | `/sdcard` 工程暂存 `~/gradle-work/` 构建（setsid 跑 Gradle），产物回写；**回环自检**；退出码 0/2/3/4/11/12 |
| `template-gradle/` | AGP 9.1.0 + Kotlin（内置）+ androidx appcompat 模板 |
| skill / README / AGENTS | 双路线选择、硬性约定（aapt2 override、不加 kotlin 插件、jvmargs 不能删）、回退规则、VPN 提示 |

### 真机测试

| 用例 | 结果 |
|---|---|
| `setup-gradle-sdk.sh --force` 从零重建 | PASS（platform 36 + build-tools 36.0.0 + licenses 齐全）✅ |
| `gradle-build.sh` 模板工程 | `BUILD SUCCESSFUL in 22s`，APK 3,220,906 B，`last_exit=0` ✅ |
| 回环自检 | FlClash VPN 开启时提前报 exit 4 + 指引（对照：之前是晦涩的 `Could not connect to the Gradle daemon`）✅ |
| 桥路径（PiPocket 触发 /sdcard 工程） | ✅ **用户真机验收 PASS（02:55）**：pi 建 GradleDemo → `BUILD SUCCESSFUL in 17s` → `OK install` → 界面 `来自 PiPocket 的 Gradle`（`_scratch/tab_gradle_bridge_e2e.png`）；首次广播因 Termux 被冻结静默 ~5 分钟，打开 Termux 重发即通（skill 已写明该处置） |

### 本轮新踩的坑（重要）

1. **FlClash VPN 阻断 Termux 回环**：VPN 开启期间 Termux 的 127.0.0.1 TCP 全部超时
   （进程内 socket 也超时；shell UID 正常）→ Gradle 守护进程连不上。处理：关 VPN 或把
   Termux 加分应用代理白名单。**轻量路线（android-build.sh）不受影响。**
2. **`am force-stop com.termux` 会掐掉它的网络**（stopped 状态）——诊断时曾被误判为
   "VPN 残留规则"；启动一次 Termux 即恢复（外网/回环 200）。
3. Gradle `--no-daemon` 仍会 fork 单次守护进程，**必须在 setsid 会话里跑**，否则前台
   adb shell 下连接失败（探针成功正是无意中用了 setsid）。

## 真机验收记录（设备端 Gradle/AGP 探针 ISSUE-053 · 档 3，2026-09-24，小米平板 25053RP5CC）

目标：验证 Gradle + AGP 能否在平板（Termux/aarch64）构建标准工程（androidx + Kotlin）。

### 交付（探针环境，非产品化）

| 项 | 结果 |
|---|---|
| gradle 9.7.1 | `apt install gradle` 直连安装（代理未开 → `-o Acquire::http::Proxy=false` 绕过 apt 代理配置）✅ |
| aidl 16.0.0.4 | apt 安装（build-tools 校验必需）✅ |
| 伪 SDK `~/android-sdk`（71MB） | platform 36（android.jar + **build.prop** + core-for-system-modules + framework.aidl + sdk.properties + source.properties）+ build-tools 36.0.0（Termux 软链 aapt/aapt2/aidl/d8/dx/zipalign/apksigner + core-lambda-stubs/lib jars + 三个占位脚本）+ licenses ✅ |
| 关键配置 | `android.aapt2FromMavenOverride=<Termux aapt2>`（AGP 自带 aapt2 是 x86_64 跑不了）；`useAndroidX=true`；**不加 kotlin-android 插件**（AGP 9 内置 Kotlin）✅ |

### 真机测试

| 用例 | 结果 |
|---|---|
| Java + androidx appcompat | `BUILD SUCCESSFUL`（10s），APK 3,220,222 B ✅ |
| Kotlin（AGP 9 内置）+ androidx | `compileDebugKotlin` 执行，`BUILD SUCCESSFUL`（15s），APK 3,221,563 B ✅ |
| 离线校验 | `aapt dump badging`：`com.example.probe` / compileSdk 36 / label `AGP Probe` ✅ |
| 装机运行 | 界面 `AGP + Kotlin + androidx + on-device`（androidx 主题 + Kotlin lambda），截图 `_scratch/tab_agp_kt_probe.png` ✅ |
| 磁盘占用 | `~/.gradle` 666MB + 伪 SDK 71MB + 工程 17MB（Termux usr 1.9GB） |

### 踩坑链（按出现顺序，产品化时写进脚本）

1. `Failed to find target with hash string 'android-36'` → platform 缺 `build.prop`/`core-for-system-modules.jar` 等
2. `Installed Build Tools revision 36.0.0 is corrupted` → build-tools 缺 `aapt`/`aidl`/`lib/d8.jar` 等
3. `AAPT2 Daemon startup failed` → `android.aapt2FromMavenOverride` 换 aarch64 aapt2
4. `org.jetbrains.kotlin.android` 被 AGP 9 拒绝（"no longer required since AGP 9.0"）→ 删除插件
5. MIUI 拦 adb 安装（`INSTALL_FAILED_USER_RESTRICTED`，`adb_install_need_confirm=0` 也没用）→
   推 `/sdcard/Download/` 用户手点安装（桥/文件管理器路径）

**未验证**：Compose、AIDL 实际使用、NDK、多模块、release 签名。结论：路线可行，产品化待拍板。

## 真机验收记录（二期小项，2026-09-21）

| 验证项 | 结果 |
|---|---|
| ISSUE-040 会话搜索 | 搜 "ok" 过滤出「连通性自检…」会话 + cwd 短名显示 ✅；搜 "zzz" 无匹配文案 ✅；清空恢复全量 ✅ |
| ISSUE-041 重启策略 | 10 断言全绿（决策逻辑兜底；真机自愈回归标注保留）✅ |
| 逻辑测试 | 6 个文件全部通过 ✅ |

## 真机验收记录（移植 OPPO PMA110 / Android 16 / ColorOS，2026-09-21）

同 APK 全新安装（凭证隔离，未配置），全链路 PASS：

| 验证项 | 结果 |
|---|---|
| 全新安装路径 | 「引擎未就绪 · 首次使用需先安装引擎资产」（与升级路径正确区分）✅ |
| 资产安装 | ~90s 解压完成 → 「引擎已停止 · 可以启动」✅ |
| 引擎启动 | pi pid=2746，PPID=App 主进程，isForeground=true ✅ |
| **返回键退后台（ColorOS）** | 退到桌面，**pi 在 ColorOS 后台仍存活**（两 ROM 生命周期行为一致）✅ |
| 回前台对账 | 「引擎运行中」状态一致（reconcile）✅ |
| 停止路径 | pi 消失 + isForeground 计数归零（通知同步消失）+ 无自动重启 ✅ |
| 桌面图标 | π 自适应图标直接生效（ColorOS 无 HyperOS 图标缓存问题）✅ |
| 待用户：录 key 后 | 对话/附件/连通性自检（OPPO 上是全新凭证） |

## 真机验收记录（手机窄屏自适应，ISSUE-042，2026-09-22）

release 55.0MB，同签名覆盖安装（凭证保留），真机 OPPO PMA110（360dp 宽）：

| 验证项 | 结果 |
|---|---|
| 底部导航切换 | 窄屏 <700dp 渲染底部 `NavigationBar`（引擎/会话/聊天/设置），侧栏不再挤压内容 ✅ |
| 引擎页 | 状态行 + `node/pi` 版本同行不溢出；「安装引擎资产 / 启动引擎」按钮完整可见 ✅ |
| 引擎页底部自检卡 | 三按钮（安装资产/导出诊断包/连通性自检）自动竖排，无右侧裁切 ✅ |
| 会话页 | 搜索框 / 会话卡完整，无裁切 ✅ |
| 聊天页 | 两个 chip + 「启动引擎后可用」+ ⋯ 菜单同行不溢出 ✅ |
| 设置页 | 内置工具改单列，开关与工具名对齐、无重叠；外观/关于卡完整 ✅ |

## 真机验收记录（聊天列表拖不动修复，ISSUE-043，2026-09-22）

release 55.0MB，同签名覆盖安装（凭证保留），真机 OPPO PMA110：

| 验证项 | 结果 |
|---|---|
| 跟随时慢速上拖 | 列表随手指移动、不再弹回底部；底部出现「↓回到底部」✅（`_scratch/v6.png`） |
| 「↓回到底部」 | 点击后恢复跟随、贴底且按钮消失 ✅（`_scratch/v5.png`） |
| 流式输出保持贴底 | 发出消息 → 输出途中与结束后均贴底、无 ↓ 按钮（`_selfScrolling` 回归）✅（`_scratch/v8.png`） |
| 逻辑测试 | 7 文件全绿（新增 `scroll_follow_test` 20 断言，含旧 80dp slack 回归用例）✅ |

## 真机验收记录（内置 bash + 工具卡输出修复，ISSUE-044，2026-09-22）

release 54.8MB，同签名覆盖安装（凭证保留），真机 OPPO PMA110：

| 验证项 | 结果 |
|---|---|
| 链接错误复现 | `LD_LIBRARY_PATH=./ ./bash` → `library "libiconv.so" not found: needed by main executable` ✅ |
| 补 `libiconv.so` 后直跑 | `hello-pocket-99 / aarch64 / 1..5` 全对 ✅ |
| 资产升级路径 | `assetVersion` 3 → 引擎页「重装引擎资产」→ 重装完成可启动（ISSUE-032 机制复验）✅ |
| E2E 工具卡输出 | 模型 bash 跑 `echo bash-link-fixed-99` → **展开工具卡显示真实输出**（不再「（运行中）」）✅ `_scratch/f3.png` |
| 守护脚本 | `dart run tools/check-engine-libs.dart` 通过；人为复现旧命名时能报 3 个问题 ✅ |
| 逻辑测试 | 7 文件全绿（`chat_reducer_test` 新增「message_end 后回填」回归 + 历史多工具不串卡）✅ |

## 真机验收记录（小米平板全链路 + ISSUE-045 过期文案修复，2026-09-22）

release 54.8MB（phase-45），同签名覆盖安装（凭证保留），真机 Xiaomi 25053RP5CC / Android 16 /
2136x3200@400dpi（854dp 宽 → NavigationRail 布局）：

| 验证项 | 结果 |
|---|---|
| 覆盖安装 | 成功，4 凭证（deepseek/moonshotai-cn/opencode/opencode-go）保留 ✅ |
| 资产状态 | `assetVersion` 3 已是最新，无升级提示；点「重装引擎资产」→ 完成可启动 ✅ |
| 引擎启动 | 「启动引擎」→ 引擎运行中，`pi` 进程为 App 子进程存活 ✅ |
| 四页宽布局 | 引擎/会话/聊天/设置 + 设置双列工具 grid，均无溢出 ✅ |
| E2E bash | 模型跑 `echo tablet-ok-99echo tab` → 无链接错误 → **展开工具卡显示真实输出** ✅ `_scratch/tab_e2e6.png` |
| ISSUE-045 | 启动后工作目录文案翻成「引擎运行中：切换会立即生效…」✅ `_scratch/tab_fix2.png`；停止后恢复「引擎未运行…」✅ `_scratch/tab_fix3.png` |
| 逻辑测试 | 官方 runner `tools/run-logic-tests.ps1` 7/7 全绿（退出码 0）✅ |
| 备注 | 平板讯飞输入法英文联想会搅乱 `adb input text`（测试脚手架问题，非 App bug）；验证时临时切无联想键盘，事后已恢复讯飞输入法 ✅ |

## 真机验收记录（插件安装实测 archify + heretic，ISSUE-047，2026-09-22）

用户指定两个仓库，真机小米平板走设置页「扩展与技能」安装面板实测。
**结论：都装不上 —— 不是包的问题，是 `git:` 系列来源在沙盒里根本不可用。**

| # | 安装源 | 结果 |
|---|---|---|
| 基线 | `pi list` | `No packages installed.` ✅ |
| 1 | `git:github.com/tt-a1i/archify` | `[stderr] Error: spawn git EACCES`（退出码 1，耗时 0s）✅ `_scratch/tab_plug8.png` |
| 2 | `git:github.com/p-e-w/heretic` | 同上 ✅ `_scratch/tab_plug10.png` |
| 3 | `https://github.com/tt-a1i/archify` | 同上（raw URL 底层同样走 git clone）✅ `_scratch/tab_plug17.png` |
| 收尾 | `pi list` | `No packages installed.`，设备干净；输入法恢复讯飞 ✅ `_scratch/tab_plug19.png` |

附带查明：这两个仓库本来就不是 pi 包——archify 是给 Cursor/Claude Code 等用的
Agent Skill（`SKILL.md`，无 `pi` manifest）；heretic 是 Python+PyTorch+显卡程序，
平板上不可能运行。即使 git 可用，`pi install` 也注册不出东西。
出路三选一（A 补 git 进资产 / B 改 UI 文案止损 / C App 内 zipball 回退），见 ISSUE-047。

### 收尾（2026-09-22 晚）

| 项 | 结果 |
|---|---|
| 出路 A（资产补 git） | ❌ **NO-GO 全量回滚**（ISSUE-048）：AGP 只打包 `.so` 后缀→真二进制进不了确切名 `git`；私有目录 wrapper 脚本被 SELinux 拒 exec（shebang 也绕不过 execve 检查） |
| 出路 B（UI 文案止损） | ✅ 已落地：安装对话框只列 `npm:` 与 `./local/path`，说明行同步如实化 |
| archify 安装（出路 D） | ✅ **真机装成**（ISSUE-049）：skill 不走 `pi install`，用设置页「skills 本地技能路径」指 `/sdcard/pipocket-skills/archify` → pi 加载成功（system prompt 可见）→ 模型按 SKILL.md 产出 JSON IR → 官方 showcase 校验 **9/9 全过、0 warnings** |
| heretic | ❌ 不可行（Python + PyTorch + GPU），非 App 能力范围 |
| 新发现 gap | ⚠️ bash 工具环境里**没有 `node`**（`node: command not found`）→ 依赖 node 的 skill 工具链在设备上跑不了，模型只能走 fallback；修法（BASH_ENV 注入）已记 ISSUE-049，未实施 |

## 真机验收记录（批次C 功能缺口，2026-09-21）

release 55.0MB，同签名覆盖安装（凭证保留），真机 Xiaomi Pad 7S Pro：

| 验证项 | 结果 |
|---|---|
| ISSUE-039 连通性自检 | 确认弹窗 → 发送 → **「✅ 连通正常（0.9s）· 模型回复：OK」** ✅（key 有效性验证自动化，关闭 ISSUE-022 的核心阻塞） |
| ISSUE-028 文本附件端到端 | ＋ → SAF 选 test-note.md → chip 出现 → 发送 → 模型收到内联内容并正确回应 ✅ |
| ISSUE-028 PDF 拒绝 | toast「pi 无法解析 PDF…请转成文本/Markdown 再发」精准出现 ✅ |
| ISSUE-037 复制最后回复 | 菜单项 → toast「已复制全文」✅；长按纯工具卡 → 「没有可复制的文本」（边界正确） |
| reducer 历史渲染回归 | 切回历史会话，6 条消息（含 2 个工具卡）get_entries 渲染全对 ✅ |
| 逻辑测试 | 5 个文件 90+ 断言全绿（新增 attach_test 15 断言）✅ |
| 图片附件模型描述 | ⏸ 待用户日常实测（通道与 ISSUE-006 实测一致） |

## 真机验收记录（批次B 底座+观感，2026-09-21）

release 55.0MB，同签名覆盖安装（凭证保留），真机 Xiaomi Pad 7S Pro：

| 验证项 | 结果 |
|---|---|
| 逻辑测试 | 4 文件 75 断言全绿（`tools/run-logic-tests.ps1`）✅ |
| 聊天页渲染回归 | 模型 chip/统计/空态正常（reducer 接线无回归）✅ |
| 诊断导出 | snackbar 显示路径；包结构完整；**key 泄漏扫描 0 命中** ✅ |
| 应用名/图标 | label='PiPocket'（aapt2）；桌面 dock 出现紫底 π 自适应图标 ✅ |
| 设置页底部 inset | 滚到底末项不被手势条遮挡 ✅ |
| 返回键引擎存活（批次A回归） | keyevent 4 → pi 31120 存活 ✅ |
| 通知 π 图标视觉确认 | ⏸ HyperOS 折叠静默通知不可见；资源引用经编译期保证 + dumpsys 确认 channel/foreground |
| 含历史消息的渲染/打字机回归 | ⏸ 设备无历史会话；reducer 状态机已由 37 条合成事件断言覆盖 |

## 真机验收记录（批次4 移动应用工程评审三连，2026-09-21）

评审依据：`docs/app-improvement-plan-2026-09-21.md`（APK 解包统计 + 源码通读）。
release 54.9MB，同签名覆盖安装（数据保留），真机 Xiaomi Pad 7S Pro：

| 验证项 | 结果 |
|---|---|
| ISSUE-032 升级路径 | 旧文本 marker → 「引擎已更新，需重装资产」→ force 重装 → 可启动 ✅ |
| 引擎启动 | pi pid=27237，PPID=App 主进程；isForeground=true ✅ |
| ISSUE-030 返回键 | keyevent 4 → App 退后台（topResumed=Launcher），**pi 仍存活** ✅（ISSUE-027 症状消失） |
| 回前台 | 状态仍「引擎运行中」（reconcile）✅ |
| 停止路径 | pi 消失 + ServiceRecord 消失（通知同步）+ 6s 无自动重启 ✅ |
| ISSUE-031 崩溃自愈 kill 模拟 | ⏸ adb shell 无权 kill 应用 uid，真机不可验；逻辑已实现，待 debug 构建/root 设备回归 |

设备当前状态：引擎已停止，凭证保留（deepseek + moonshotai-cn），资产为最新版本（assetVersion=2）。

## 真机验收记录（`pi install` 来源通道实测，2026-09-23）

设备 OPPO PMA110（`3B1647011PA00000`），装机版本 `lastUpdateTime=2026-09-22 14:07`
（**早于 phase-48 的 20:59**，所以对话框里看到的还是旧的五行写法——不影响 `pi install` 行为本身）。
引擎**未启动**的冷状态，走设置页「扩展与技能」CLI 面板。

| # | 验证项 | 结果 |
|---|---|---|
| 1 | `pi list` 基线 | ✅ `No packages installed.`（退出码 0，0s），设备干净 |
| 2 | **`pi install npm:lodash`** | ❌ **`> pi install npm:lodash` → `Installing npm:lodash...` → `[stderr] Error: spawn npm ENOENT`（退出码 1，0s）** |
| 3 | 收尾复核 | ✅ 再点「列出已安装」仍 `No packages installed.`；探针目录 `/sdcard/pipocket-pkg-probe` 已删；输入法已恢复搜狗 |

**测 2 的根因（源码级，与 ISSUE-048 同源）**：pi `core/package-manager.js` 的
`getNpmCommand()` 在 `npmCommand` 未配置时返回裸 `{ command: "npm" }`，从 PATH 找 npm；
而 ① `pi.tgz` 资产解包后只有 pi 自身 + 它的依赖，**不含 npm 包**；
② 引擎沙盒 env 是 `Platform.environment` + `LD_LIBRARY_PATH/HOME/PI_CODING_AGENT_DIR`，
PATH 里没有任何 App 目录；③ ISSUE-049 早已实证同一件事：bash 里 `node: command not found`。
→ **`npm:` 与 `git:` 是一类死法**。phase-48 把文案收成「只列 `npm:` 与 `./local/path`」**仍然偏乐观**。

**出路（未验证，见 acceptance §6 O8）**：`npmCommand` 是 argv 数组且设置页已有输入框，
pi 会在其后拼 `install <spec>` → 设成 `[<nativeLibraryDir>/libnode.so, <npm-cli.js 绝对路径>]`
即等价 `node npm-cli.js install <spec>`；`libnode.so` 是唯一确定可 exec 的东西（引擎就这么跑起来的）。
代价：npm 的 JS 包入资产 + bump `assetVersion`。**必须先真机实测，别又想当然。**

### ⚠️ 测试脚手架坑（本轮新增，值得记死）

`adb shell input text` 打**路径**进这个框**不可信**，三次尝试全被输入法改写：

| 尝试 | 结果 |
|---|---|
| 搜狗（英文模式） | 发出的是 `pi install C:/Users/12648/.qoder-cn/bin/git/sdcard/pipocket-pkg-probe` —— **搜狗把剪贴板内容当自动补全灌进了行首**，而框里只显示尾部，看着是干净的 |
| AOSP Latin | Latin 处于**拼音子类型**，`/sdcard/pipocket-pkg-probe` 被组字成 `card / 皮pocket - 偏开关 -` |
| `input keyboard text` | **不绕开输入法**，拼音组字照旧 |

两个可复用的手法：
- **清框必须先把光标移到行尾再退格**：`keyevent 123`（MOVE_END）→ N×`67`（DEL）。
  本轮先 `122`（HOME）再退格，退的是行首、删不掉任何东西，误判成「没清干净」。
- **判断实际发出了什么，看 CLI 面板的 `> pi install …` 回显，不要信输入框截图**
  （框是单行、只显示尾部）。测 2 之所以可信，就是因为回显与输入完全一致。
- 副作用记录：那次污染输入让 pi 打印了
  `Path does not exist: /storage/emulated/0/test/A5-Alignment/C:/Users/…`
  ——顺带确认了本机引擎当前 cwd 是 `/storage/emulated/0/test/A5-Alignment`。

### ✅ 测 C 后续：`./local/path` 真机 PASS（同日第二轮）

**绕开输入法污染的办法：别让输入以 `/` 开头。** 搜狗的英文联想会把 `/` 补全成它学过的路径
（实测补成 `C:/Users/12648/.qoder-cn/...`），而裸名字与 `npm:lodash` 一样能干净输入。
pi 对裸名字的处理正是「相对 cwd 的 local 路径」（ISSUE-023 已记），于是把探针包
直接放进引擎 cwd `/storage/emulated/0/test/A5-Alignment/`，只输包名：

| # | 操作 | 结果 |
|---|---|---|
| 1 | `pi install pipocket-pkg-probe` | ✅ `Installing …` → **`Installed pipocket-pkg-probe`**（退出码 0，0s） |
| 2 | `pi list` 复核 | ✅ `User packages:` 下列出该包（相对 + 绝对两行），确认**已持久化注册**，不只是打印成功 |
| 3 | `pi remove pipocket-pkg-probe` | ✅ 再 `pi list` → `No packages installed.`，设备复原 |

探针包结构（无 `pi` manifest，走 pi 的**约定目录**）：
`pipocket-pkg-probe/package.json` + `pipocket-pkg-probe/skills/probe-skill/SKILL.md`（frontmatter 必须有 `description`）。

→ **四条来源的最终结论**：`git:` ❌ EACCES ｜ `npm:` ❌ ENOENT ｜
**本地路径 ✅ 可用（唯一活着的 `pi install` 通道，不需要 npm/git）** ｜
设置页 `skills/extensions/prompts/themes` 本地路径 ✅（archify 已装成）。

⚠️ 新发现的小观感问题：`pi install` 成功后，设置页 `packages（npm/git 包）` 行仍显示「0 项」，
而同一时刻 `pi list` 已能列出该包。本轮未离开页面，**无法区分是「CLI 操作后不重读 settings」
还是「读错了键」**，留作待查。


## 交付物同步状态（phase-50 · 2026-09-24）

- `releases/pipocket-v1.0.0-arm64-release.apk`：**57,493,030 B（54.8MB），mtime 09-24 00:06**，
  已含 ISSUE-051（`TermuxBridgeReceiver` + FileProvider + RUN_COMMAND/REQUEST_INSTALL_PACKAGES，
  aapt2 校验在包内）；小米平板覆盖安装（凭证/会话保留）并完成端到端验收（见上节）。
  引擎资产未动（`assetVersion` 仍为 3）。
- 上一版（57,491,314 B，09-23 21:07）含 ISSUE-050 保活三层加固，OPPO 真机验收 PASS。
- 签名 SHA-256 `450abf95…0b556` 未变，同签名覆盖升级；APK 由 `.gitignore` 排除不入库。
- 真机 OPPO PMA110（`3B1647011PA00000`，Android 16 / ColorOS）装有 phase-49 版，凭证保留。
- 真机小米平板（`25053RP5CC`）phase-50 端到端 PASS；工作区 `/sdcard/AndroidDev` 保留
  （模板 + skill + MyApp 示例 + bridge 日志）。
- 设备端开发资产已入库：`ondevice-android/`（`android-build.sh`、`template/`、
  `.pi/skills/android-dev/SKILL.md`、README 含部署步骤）。

## 未闭环问题清单（截至 2026-09-23，phase-49）

> 结论：**没有阻塞主线的已知 bug**，以下均为「需人工 / 权限 / 可选 / 未测」类。
> ⚠️ 仍有一项**从没关过的门**：D5（bash 环境无 node）；D4（长时间稳定性）已随 phase-49 关闭。

### A. 需真机人工操作
| # | 事项 | 依据 |
|---|---|---|
| A1 | OPPO 尚无凭证：录 key 后测对话 / 附件 / 连通性自检（凭证不迁移） | `项目记忆.md` 移植 OPPO 节 |
| A2 | 图片附件的模型描述实测（需真图 + 一次模型调用） | ISSUE-028 余项 |
| A3 | 在线回归：ISSUE-012 fork/compact/steer、ISSUE-013 steering/followUp 即时生效（需真实多轮会话） | ISSUE-012/013 |
| A4 | ISSUE-024 kimi 真 key 走 `moonshotai-cn` 回归 | ISSUE-024 |

### B. 真机权限受限（逻辑已用测试兜底）
| # | 事项 | 依据 |
|---|---|---|
| B1 | ISSUE-031 崩溃自愈 kill 模拟：release 无 run-as、未 root，被拒；`restart_policy` 纯函数测试已覆盖决策 | ISSUE-031/041 |

### C. 主动降级 / 可选
| # | 事项 | 依据 |
|---|---|---|
| C1 | SAF 单目录授权 | ISSUE-029 阶段 3 |
| C2 | 远程桥接（原操控电脑 pi） | ISSUE-001~005 |
| C3 | 无障碍（TalkBack）全面覆盖 | 二期小项 |

### D. 本轮核查新留（2026-09-23）
| # | 事项 |
|---|---|
| D5 | ⚠️ **bash 工具环境无 `node`**（`node: command not found`）→ 依赖 node 的 skill 工具链在设备上只能走 LLM fallback。修法（`BASH_ENV` 注入）已记 ISSUE-049，**未实施且未经真机实测**——按 ISSUE-048 的教训，"看起来能行"不算数 |
| D6 | ✅ ~~重打 release APK 追平 HEAD~~ → **已用反查产物方式关闭（2026-09-23）**：APK 实测已含 phase-48 文案与 `assetVersion 3`，无需重打，详见「交付物同步状态」 |
| D7 | 纪律漏项：phase-46/47/48 无真机验收行。phase-48 含用户可见文案变更，本轮以 APK 字符串反查补偿，但**装机视觉确认仍缺**（下次连机时顺手截一张安装对话框）。phase-49 起真机验收行恢复 |

### 已关闭（历史留档）
| # | 事项 |
|---|---|
| D1 | ~~平板（Xiaomi Pad）未连机抽查 phase-42 宽屏 rail 与 phase-43 滚动行为~~ → **已验收（2026-09-22，phase-45）**：小米 25053RP5CC 全链路 PASS，详见「小米平板全链路」验收记录 |
| D2 | ~~`docs/app-improvement-plan-2026-09-21.md` 仍未跟踪~~ → **已入库（phase-44，commit `984c265` 起跟踪）** |
| D3 | ~~观察：libbash.so 的 `libiconv.so` 找不到~~ → **已查实并修复（ISSUE-044）**：资产错命名 + 工具卡输出从不回填，两个 bug 互相掩盖；已加 `tools/check-engine-libs.dart` 守护 |
| D4 | ~~`ISSUE-017-D` 引擎长时间稳定性从未测~~ → **已关闭（2026-09-23，phase-49）**：O3 首轮实测抓到 ColorOS `o-stop` 26 秒杀进程 → ISSUE-050 三层加固后真机复测（加白后后台 ≈30min 存活 + force-stop 自动恢复 PASS）；分场景长测（息屏/断网 30m）**用户拍板跳过** |

**明确不做**：Flutter 层抠包体、为上架改 SAF、多会话并行（pi 单 runtime 不支持）、
设备端 Gradle/Compose/androidx（数 GB 环境与构建耗时，投入产出不划算；ISSUE-051 已如实记录）。
**2026-09-24 拍板**：第三方包放开（须守 PRD §0 零 token 总原则）；设备端 Gradle 后续已实际产品化
（ISSUE-053/054/055），此条保留作当时决策记录。
**设备端 Kotlin 已支持**（ISSUE-052，kotlinc 无 Gradle 流水线）。

## 已知环境坑（构建）

- 镜像构建目录 `F:\workspace\pipocket-rel-build\` **根下必须有 `releases/pipocket-release.keystore`**：
  `signingConfig` 走 `rootProject.file()` 解析，而 robocopy 只同步 `app/` 子树 ——
  缺了会 `validateSigningRelease` 失败，白跑 6 分钟。重打前先确认该文件存在。
- **（2026-09-24 新增）PATH 上的 JDK 27 会炸 Gradle 构建**：`jlink` 转换 `android-35/core-for-system-modules.jar`
  失败（`:jni:compileReleaseJavaWithJavac` → Could not resolve `androidJdkImage`），报错横幅不指向 java。
  构建前必须 `export JAVA_HOME="C:\Program Files\Java\jdk-22"`（phase-56 实测有效，39s 增量构建通过）。
- **（2026-09-24 新增）git-bash 下 robocopy `/MIR` 参数被 MSYS 路径转换吃掉**，需 `MSYS2_ARG_CONV_EXCL='*'`；
  adb 的 `//sdcard/` 同理要双斜杠。
- **注意：验证首启引导时执行过 `pm clear`**，设备上 App 数据（含凭证）已清空，
  当前引擎资产已重新安装完毕。

## 环境基线

### 当前（2026-09-23 实测复验）
- Flutter **3.47.5 stable** @ `F:\flutter-sdk`，**Dart 3.13.4** ✅（`flutter --version`）
  ⚠️ 二者**不在 PATH**，跑测试需先 `export PATH="/f/flutter-sdk/bin:$PATH"` 或用
  `tools/run-logic-tests.ps1`（它硬编码 `F:\flutter-sdk\bin\cache\dart-sdk\bin\dart.exe`）
- `dart analyze` → No issues found ✅ ｜ `run-logic-tests.ps1` → 7/7 全绿退出码 0 ✅
  ｜ `check-engine-libs.dart` → 22 个 ELF 自洽 ✅（phase-49 代码改动后已复验 analyze + 测试；
  引擎资产未动故未重跑 ELF 守护）
- adb ✅ 在线设备：小米平板 `25053RP5CC`（phase-50 端到端验收）；OPPO PMA110
  `3B1647011PA00000` 装有 phase-49 版（电池白名单已授权）
- 平板 Termux（0.119.0-beta.3）：安卓开发工具链已就位（`~/bin/android-build.sh`，Java+Kotlin）；
  **Kotlin 2.4.20 已装**（ISSUE-052）；`allow-external-apps=true`；apt 代理 `127.0.0.1:7890`（FlClash，
  未开时代下 .deb 离线装）；工作区 `/sdcard/AndroidDev`（`.tools/` 放 API36 android.jar + lambda stubs）
- 平板 Termux **Gradle 探针环境（ISSUE-053，未产品化）**：gradle 9.7.1 + aidl；
  伪 SDK `~/android-sdk`（71MB）；Gradle 缓存 `~/.gradle`（666MB）；探针工程 `~/gradle-probe`；
  直连网络可用（apt 用 `-o Acquire::*::Proxy=false` 绕过代理配置）
- 本机 **无 graphviz**（`dot` 不在 PATH），架构类文本图只能产出源文件，渲染需另装

### 历史快照（批次1 实测，2026-09-19，保留作溯源）
- pi 0.85.1 ✅（Node v24.21.0 ✅）
- Android SDK：platforms android-35、build-tools 34/35 ✅（%LOCALAPPDATA%\Android\Sdk）
- JDK 22.0.2 ✅
- Flutter：**未安装** → 批次2开工前安装（下载 stable SDK 解压 + 配置 android-sdk 路径）
- git：不在 PATH → 使用 pi 自带 `C:\Users\12648\.pi\agent\win-git-bash\bin\git.exe`（2.55.0）
- 模拟器：本机无 → 用户已允许，直接用真机测试

## phase-60（2026-09-24 18:4x）渲染层二期：LaTeX→Unicode + mermaid 本地出图

- `latex_render.dart`：6 张符号表自 pi-tui latex.js 机械转换（extract_latex2.py），渲染器为行内模式移植
  （frac/sqrt/脚本/hat/mathbb/text/left-right，未知→null 回退原文，吃空格行为与桌面一致 latex.js:696）。
- `markdown_render/view`：`$..$` 行内式（货币文本护栏）、`$$..$$` 成块居中、```mermaid → flutter_mermaid
  CustomPainter 矢量出图，解析失败 errorBuilder 回退代码块。新增依赖 flutter_mermaid ^0.1.0（纯 Dart 零三方依赖，
  2026-09-24 用户拍板放开第三方后首个引入；LICENSE 见包内）。
- 测试：latex 20 项 + markdown math 4 项，10/10 全绿；analyze 零告警。
- **OPPO 真机验收 PASS**：deepseek 回复的求根公式渲染为 `x = (-b ±√(b² - 4ac))/2a`，
  mermaid A→B→C 矢量流程图上气泡（**超越桌面字符画**）；$0.0008 为提问本身费用，渲染零额外 token。
- 遗留（下期）：mindmap 语法（flutter_mermaid 不支持，走 markdown 大纲→自绘树）、display 堆叠分式、
  ISSUE-056 尾项（设置页扩展区/信任弹窗/`/`补全 UI/包别名 shim/平板回归）。

## phase-61（2026-09-24 18:5x–19:0x，无设备窗口）四件全做 + APK 备妥

- **包别名 shim**：资产内 `node_modules/@earendil-works/pi-coding-agent/`（re-export → dist/index.js），
  **assetVersion 5**。本地实测：值导入扩展 `vi-check`（`import { getAgentDir }`）加载成功、stderr 干净
  ——ISSUE-056 前置疑问（jiti 值导入解析）就此关闭。
- **渲染层三期 mindmap**：`mindmap_render.dart`（缩进树解析，含同级回退栈修正）+
  `mindmap_view.dart`（横向树 CustomPainter：贝塞尔连线、分层配色、InteractiveViewer 缩放）。
  ```mindmap 或 ```mermaid 内以 mindmap 开头都路由到自绘树；解析失败回退代码块。
- **`/` 补全合并 pi 命令**：补全条第二组次级色 chip（get_commands 缓存，commandsVersion 驱动重绘）。
- **设置页扩展区（D12/13）+ 信任弹窗（D15）**：`engineExtensions()` 存 engine_args.json `extensions` 列表
  → 启动拼 `--extension <path>`；「自动发现扩展」开关写 `--no-extensions`；安全告警文案落地；
  首次检测到扩展一次性弹窗（SharedPreferences `ext_trust_ack`，可一键禁用）。
- 闸门：analyze 零告警、逻辑测试 **11/11**（新增 mindmap 10 项）。
- **APK 备妥**：`releases/pipocket-v1.0.1-arm64-release.apk`（55.9MB）。
- 装机验收清单见本文件「phase-61 待装机验收」小节（下）。

### phase-61 待装机验收（用户回来连机后按序做）
1. 装 v1.0.1 → 引擎页出现「引擎已更新，需重装资产」（assetVersion 4→5）→ 重装 → 启动。
2. 引擎页「扩展与命令」卡：工作区放 uidemo.ts 后重启 → 显示 `/uidemo`；**首次应弹信任对话框**
   （清 App 数据或换设备可复现；已 ack 过的设备不再弹）。
3. 聊天页输入 `/` → 补全条出现次级色 `/uidemo` chip → 点选 → 发送 → 对话框链（已验过，回归即可）。
4. 设置页 → 「扩展（重启引擎生效）」组：添加/删除路径、关「自动发现」→ 重启引擎 → 卡上扩展数=0。
5. 让模型回一条 mindmap（提示词：`Reply a mermaid mindmap about fruit with 3 levels`）→
   **气泡内应出现可缩放的横向树**（桌面 TUI 没有此能力，属超越项，视觉标准由用户定）。
6. 值导入扩展回归：把 `_scratch/ext-test/.pi/extensions/valueimport.ts` 推进工作区 →
   卡上出现 `/vi-check`（证明 shim 在安卓沙盒同样生效）。
7. 平板侧全量回归（phase-56~60 均只 OPPO 复验过 mindmap 以外的项，平板欠一轮）。

## phase-61 装机验收结果（2026-09-24 23:0x – 09-25 00:0x，两机全 PASS）

- **OPPO PMA110**：① v1.0.1 装 → 停止后升级提示（4→5）→ 重装 → 启动 ✅；② 信任弹窗（路径列表+警告+双按钮）✅；
  ③ `/uidemo` 补全 chip → select→confirm→input→notify 全链（"uidemo 完成: select=选项A confirm=true input=phase61-ok"，$0.0000）✅；
  ④ 设置页扩展组（添加/开关/警告文案）+ 关发现重启后 /uidemo 消失、状态保留 ✅；
  ⑤ mindmap 真机出树（Breakfast→Drinks/Sides→四叶，贝塞尔+分层配色+深色主题，$0.0001 为提问费）✅；
  ⑥ **值导入扩展 /vi-check 加载**——shim 在安卓沙盒生效，ISSUE-056 最后疑问关闭 ✅。
- **小米平板 25053RP5CC**：装 v1.0.1 → 升级提示 → 重装 → 启动 → 卡片"扩展 2 · 命令 4"（/uidemo 全路径显示）→
  `/uidemo` select→confirm→**input 取消** → "uidemo 完成: … input=(cancelled)"，无超时误报、agent 不挂 ✅。
- **本轮抓出两个待修小项**（不阻塞，记入 phase-62）：
  1. 信任弹窗时序：启动时 refreshCommands 可能早于卡片监听注册（ListView 未滚动到 → 未 mounted）→ 弹窗错过一次；
     修法：initState 后 addPostFrameCallback 主动查一次。
  2. 引擎运行中资产过期无提示（needsUpdate 仅停止态显示）→ 运行态也应提示"下次重启生效"。
  3. mindmap 树宽超视口需手动平移 → 应自动缩放到适配宽度（fit-content）。

---

## phase-62（2026-09-25 00:0x–00:4x，ISSUE-058）三件尾巴全落代码 + v1.0.2 上平板

### 交付
- **修 1 信任弹窗时序**：`_ExtCommandsCardState.initState` 末尾 `addPostFrameCallback` 按当前
  `piCommands` 主动补查一次（本卡在 ListView 折叠线以下时压根没 mounted，监听自然错过
  启动那轮 `refreshCommands`）；加 `_trustChecking` 互斥，防"补查 + 监听"同帧弹两次。
- **修 2 运行态资产过期提示**：`needsUpdate && busy` 也出提示条，文案讲清
  "本次跑的是旧资产 → 停引擎重装 → 下次启动生效"；三段一样的 warn `Container` 收成 `_WarnNote`。
- **修 3 mindmap fit-content**：布局从绘制层拆出 **`mindmap_layout.dart`（纯 Dart，文本测量走
  回调注入）** → 可 `dart run` 单测；视图按 `layout.fitScale(视口宽)` 用 `canvas.scale` 整体缩到
  刚好放得下，框高同时收到贴合内容（上限 `maxHeight`），`InteractiveViewer` 保留放大能力。
- 测试：新增 `mindmap_layout_test.dart`（列宽/行排布/父居中/内容尺寸/fitScale 边界/深度传递/
  换行上限/节点不越界）。闸门：analyze 零告警、逻辑测试 **12/12**（11→12）。
- APK：`releases/pipocket-v1.0.2-arm64-release.apk`（58,585,030 B，1.0.2/102）。

### ⚠️ 本轮新坑：JDK 27 打断 APK 构建
`java` 现在被 Oracle `javapath` 指到 `D:\Program Files\Java\jdk-27`（本周装的），
`flutter build apk` 在 `:jni:compileReleaseJavaWithJavac` 的 **JdkImageTransform（jlink）** 上必挂，
Flutter Fix 面板把锅甩给 AGP 版本（误导）。可用配方：构建前
`export JAVA_HOME="C:/Program Files/Java/jdk-22"`（本机已验证 80.7s 出包）。

### 平板真机（小米平板 25053RP5CC，v1.0.2，2026-09-25 00:57–01:3x）——phase-61 欠的那一轮补齐

覆盖安装 → 数据/三家 Key 保留、引擎自动恢复运行中；随后按用户授权 `pm clear` 做干净环境复验。

- **/vi-check 上屏**：重启引擎后扩展卡"扩展 3 个 · 命令 5 条"，
  `/uidemo` + `/vi-check` + `/llama` 全列 —— 包别名 shim 在**平板沙盒**同样生效（phase-61 只验过 OPPO）。
- **`/uidemo` 六连**：`/` 补全 chip 点选 → 填入输入框 → 发送 → select → confirm → input → notify
  全部弹出并提交；notify 横幅抓到 `uidemo 完成: select=cancelled confirm=true input=(cancelled)`，
  用量条全程 `$0.0010` 不动 → **零 token 再次实证**；agent 不挂、无超时误报（与 phase-61 平板记录一致）。
  扩展卡的 `setStatus/setWidget` 回显也在平板上成立（"状态 uidemo：… / --- uidemo widget --- …"）。
- **自动发现开关**：关 → 重启引擎 → 只剩 `/llama`（inline），项目扩展 0；恢复开 → 重启 → 扩展 3 ✅
  （设置页扩展组的开关/警告文案在平板渲染正常，phase-61 项 4 补齐）。
- **修 3 mindmap fit-content**：让模型回一条 3 层 × 5 分支 × 长英文标签（25–35 字符）的树，
  气泡内**整体缩放到刚好铺满宽度**，右侧无裁切、无需横向平移；框高同时贴合内容
  （上面那条 Breakfast 小树不再撑出 360dp 空白）。$0.0010 为提问费，渲染零额外 token。
- **修 1（D15 首启信任弹窗）**：`pm clear` 后两次干净环境（竖屏、横屏）都弹出，
  路径列表 + 同权限警告 + 「禁用扩展发现 / 是我放的，继续」双按钮齐全，确认后恢复正常。
  **这是 D15 第一次在平板上验证通过。**
- ⚠️ **根因假设要修正**（别下轮又按错的找）：ListView 会把 cacheExtent 内的离屏子项提前 build，
  所以"页面停在引擎页时卡片未 mounted 因而错过 bump"在竖屏和横屏下都**没有复现**；
  真会 dispose 卡片的是**切走标签页**（`main.dart` 用 `pages[_index]`，无 IndexedStack）。
  挂载补查正好覆盖这条，但它与旧监听分支在 UI 上不可区分 → 本轮只算"弹窗可用"，
  不算"补查分支被真机证明"。
- 修 2 运行态提示条：本轮无资产版本差，未露出；但清数据后首启的"首次使用需先安装引擎资产"
  提示条走的是同一个 `_WarnNote`，真机渲染正确（半个证据）。

### 本轮抓出的四个新尾巴（记入 phase-63）

1. mindmap 纵向：树高 > `maxHeight`(360dp) 时底部截断，仍需纵向平移 ——
   是否改 `min(fitW, fitH)` 整体塞进框内（字更小）待用户定视觉标准。
2. `InteractiveViewer` 适配后仍可把内容拖出边界（`boundaryMargin: 80`）→ 实测根节点左缘被裁约 30px；
   建议适配后收 boundaryMargin 或 alignment 固定左上。
3. 引擎卡文案硬编码"默认模型 deepseek-v4-flash · 思考档位 off"，实际会话是 v4.1-flash / low → 漂移。
4. 扩展卡的"状态 uidemo"回显在引擎重启后仍保留上一轮旧值 → 误导，应在 restart 时清。

### adb 操作要点（本轮实测，踩坑记录）

- `uiautomator dump` 的 bounds 就是 `input tap` 的坐标系，但**随屏幕旋转整体换空间**
  （2136x3200 ↔ 3200x2136）→ 每次点前重 dump、点后截图核对；目测像素必翻车。
- 弹窗打开时 dump 只剩对话框窗口 → **不能**用"页面节点不在 dump 里"推断"widget 未 mounted"。
- Git Bash 把 adb 的 `/sdcard/...` 参数改写成 Windows 路径（push 和 `uiautomator dump` 都中招）
  → 每条命令先 `export MSYS_NO_PATHCONV=1`（每个 Bash 调用是新 shell，要重复设）。
- `input text` 不认 `%2F`（会原样打进输入框），斜杠直接 `input text /`；空格可 `'...'` 引号包住。
- 输入法打开时第一次点发送键常常只是收键盘 → 需再点一次（或改用回车键）。
- `KEYCODE_BACK` 两次会直接退出 App（PopScope 先 moveTaskToBack），别拿它收键盘。

## phase-63（2026-09-25 01:0x–01:5x，手机端）Termux 开发链补全 + 桥权限真 bug

用户报"手机端安卓开发完整依赖没补全，手机端已有 termux"。手机上跑完一轮后拆出两件事，
其中一件是 PiPocket 的真 bug。

### 交付

- **v1.0.3（`--build-name=1.0.3 --build-number=103`）**：新增 `BridgePermissionActivity`，
  Termux 桥捕获 `SecurityException` 时自动弹一次系统授权框，授权成功后重发原广播
  （`perm_prompted` 防环）；`TermuxBridgeReceiver` 与 manifest 同步改动。已装到手机（OPPO PMA110）。
  平板暂未重装（避免与并行会话抢设备；那台权限早已授上，不受影响）。
- `ondevice-android/setup-phone-dev.sh` 重写：apt 直连 + 可用性预检 + 一次装齐 + 自拷贝 `~/bin`
  + 流式日志 `/sdcard/AndroidDev/.probe/setup.log`。清单按平板基线补齐（加 `zipalign`/`aidl`，
  去掉设备上无用的 `android-tools`）。
- 手机工作区补齐：`.pi/skills/android-dev/SKILL.md`（此前只有 AGENTS.md 指向它、文件却不存在）、
  `.tools/sdk-meta/`（从平板 pull 再 push，15 个文件）、`.probe/` 探针脚本。
- 文档：ISSUE-051 追加「手机端补录」全量证据；SKILL.md 增补权限与冻结两条排错判据。

### 真机结论（详见 ISSUE-051 手机端补录）

1. `com.termux.permission.RUN_COMMAND` 是 **dangerous 运行时权限**，平板靠 `adb pm grant` 蒙对，
   ColorOS 拒绝 shell grant → 手机上的桥必然失败且无提示。v1.0.3 的自动弹窗修掉了它，
   实测 `FAIL SecurityException → PROMPT → 允许 → OK fgs` 一次通过。
2. ColorOS Hans 在 Termux 退后台 5~25 秒冻结其 uid，冻结期间 `startForegroundService` **静默丢弃**
   （不排队、唤醒后不补发，Termux 侧连 `onStartCommand` 都不进）。deviceidle 白名单 / standby
   bucket / termux-wake-lock / 立刻切前台四种绕法全部无效 → 只能请用户在系统设置给 Termux
   放行后台活动。**换包对照已做**：把平板那台 debug 签名同款 APK 装到手机（卸重装，依赖 30 秒装回）
   没有差异；而在 Termux 前台用 `am -a com.termux.RUN_COMMAND …` 自调用能真跑出产物
   → 断点只有"跨 App 后台投递"，Termux 自身执行链正常。
3. 手机工具链已装齐并跑通轻量路线：`android-build.sh` 七步 → 672KB APK → `INSTALL_APK` 桥
   → 系统安装器 → 装好启动（"KOTLIN · ON-DEVICE · BUILD"）。`aapt2` Termux repo 无包，
   手机的 Gradle 路线仍缺这一环。
4. 引擎沙箱内没有 `bash`（exit 127），给 AI 的指令要写 `sh <file>` 或直接 `am` 命令。
5. **用户放行后台后，手机端端到端整链 PASS**（03:33–03:39）：聊天一句话 → pi 的 bash 工具发
   TERMUX_RUN → `unfreeze … reason: StartService` → `RunCommandService.onStartCommand` →
   `TermuxService` → `android-build.sh` 七步 → 672KB APK → `INSTALL_APK` → 系统安装器 →
   `com.example.myapp` 装上并启动。残留体验问题：构建跑到第 5~6 步 Hans 会**再冻一次**，
   构建暂停（不是失败），切回 Termux 前台十几秒跑完 → skill 已要求"触发后把 Termux 留在前台"。
   另：手机 Termux 现为**平板同款 debug 包**（`run-as` 可用，便于排错），`log_level` 设为 2。

### adb 操作要点（本轮新增）

- **IME 收起后 `input text` 会整条静默丢弃**（Termux 尤其明显）→ 敲之前先 `input tap` 终端区域
  把输入连接带回来；带空格的整句要逐 token 敲、token 间用 `keyevent 62`（`\ ` 会打成字面反斜杠）。
- 软键盘弹出后输入栏整体上移（2632 → 1808）→ 发送键坐标必须**敲完再 dump 一次**取，不能复用。
- Termux 的 `$PREFIX/bin` 里有个**同名 `am` 兼容层**，只认 `start|startservice|broadcast`，
  会把 `start-foreground-service` 直接吐回帮助文本；从 Termux 里测服务要用 `/system/bin/am`，
  而且要补 `--user 0`（否则 `asks to run as user -2` SecurityException）。

---

## phase-63（渲染层，2026-09-25 01:4x–02:0x，ISSUE-059）mindmap 两轴 fit + 取消拖出边界

> 编号与并发会话的 `phase-63(手机端)` 撞车（同一晚两条线），这里按 ISSUE-059 认。

### 交付
- **修底部裁切**：`fitScale` 从单轴改成两轴 `min(vpW/W, maxH/H)`（某轴传 0/负 = 不设限），
  框高 = 缩放后内容高 → 整棵树一次看全，不再靠纵向平移。phase-62 只算了宽，
  真机上 6 分支 × 3 叶的树最后一行只露上半截。
- **修拖出边界**：`InteractiveViewer.boundaryMargin` 由 80 归零 —— 适配态不可平移
  （旧值下手指轻微横移就把根节点推出左缘约 30px 且不弹回），放大到 >1 后照常拖动。
- 测试：`mindmap_layout_test.dart` 的 fitScale 段扩到两轴矩阵（仅超宽 / 仅超高 /
  两轴都超取更小者 / 某轴不设限 / 视口 0 与负数 / 缩放后两轴都在框内 ×4 组）。
  闸门：analyze 零告警、逻辑测试 12/12。
- APK：`releases/pipocket-v1.0.4-arm64-release.apk`（58,585,634 B，1.0.4/104），只装小米平板。
  ⚠️ 共享工作区打包 → 该包同时含并发会话当时未提交的 Termux 桥改动（已在 ISSUE-059 记明）。

### 真机（小米平板 25053RP5CC，kimi-k2.6，用户补配 opencode-go Key）
- 让模型回一条 6 分支 × 3 叶、标签 25–35 字符的 25 节点树：**整棵落在框内**，
  最后一行 `Digital Age Internet Transformed Communication Worldwide` 完整可见，框高贴合内容
  （`_scratch/v63-1-tall.png`）。$0.0015 为提问费，渲染零额外 token。
- 对该树左右两次横向拖动后再截图，画面与拖拽前完全一致（根节点左缘完整、无位移）
  → 适配态拖不出画框（`_scratch/v63-2-afterdrag.png`）。
- 另两条尾巴（引擎卡模型文案硬编码、扩展卡状态回显跨重启残留）未开工，留在 ISSUE-059。

---

## phase-64（2026-09-25 02:3x–03:0x，平板端）O4 在线回归：steer / followUp / compact / fork 全通

> 只读验证，不改代码；设备 = 小米平板 25053RP5CC + v1.0.4 + deepseek-v4.1-flash · 思考 max。
> 手机端（Termux 桥 / 设备端构建）由并发会话负责，本轮零接触。

### 关键手法：怎么造出可控的"流式中"窗口

`_sendDuringStream` 只在 `_streaming == true` 时弹模式选择器（`chat_page.dart:690`）。
纯文本长回答的流式窗口太短，打字 + dump 的十几秒里往往已经答完（前两次尝试就是这么错过的）。
**可靠做法**：让模型执行 `sleep 40 && echo SLEPT-40-DONE` 这类 bash 工具调用 ——
工具挂住 = 整轮不结束 = `_streaming` 稳定为真，窗口有整整 40 秒。

### 四条结果

- **steer** ✅ 工具打印 `SLEPT-40-DONE` 后，**同一次轮次内**的下一次模型调用直接改按 steer 的
  内容作答（三句话评斯大林格勒），不再谈 sleep。语义与注释一致：
  "当前工具调用结束后、下一次模型调用前投递"。
- **followUp** ✅ 同样造 `sleep 30` 窗口选 followUp：本轮把 `SLEPT-30-DONE` 正常答完，
  追问才作为**新一轮**投递并得到回答（中途岛），且回答里接住了上一轮"斯大林格勒第一"的上下文。
- **fork** ✅ 用户气泡尾部「从此处分叉」→ 确认框写明起点消息与"当前分支保留"→ 新分支
  17 条 / $0.0287，原分支 25 条 / $0.0382 仍在，会话列表两条并列（同首条消息、不同时间戳）。
- **compact** ✅ 链路通（对话框 → 可填自定义指令 → 回执「压缩完成」→ 计费一次），
  压缩后仍能答对压缩前的排名历史（"Stalingrad first, Midway second"）→ 摘要确实生效。
  ⚠️ 但效果看不见：回执没有 tokens 差值（pi 未返 `tokensBefore`，App 走了兜底文案）、
  连压两次上下文只从 3.05% 到 2.95%、压缩瞬间"上下文 X%"整段消失 → **另立 ISSUE-060**。

### 顺带确认/新记录

- 引擎卡仍写死"默认模型 deepseek-v4-flash · 思考档位 off"，而真实会话是 v4.1-flash / max
  → ISSUE-059 第 3 条的又一例证据（本轮截图直接可见）。
- adb 手法补两条：① IME 打开时输入行会整体上移（发送键从 y≈2983 挪到 y≈2790），
  所以"打完字必须重新 dump 再点发送"，否则第一下只是收键盘 —— 本轮错过三次才摸清；
  ② SnackBar 存活约 4s，抓瞬时回执要用 2s 轮询（8s 间隔会整条错过，compact 回执就是第一次没抓到）。
- 会话列表时间戳格式 `9-25 03:02`；fork 出的分支首条消息与原会话相同，靠时间戳区分。
- **给 Termux 写 RUN_COMMAND 自测脚本时 `-a com.termux.RUN_COMMAND` 不能省**：只写 `-n 组件`
  会让 action=null，Termux 回 `Invalid intent action to RunCommandService: null`，
  极易误判成"Termux 坏了"（本轮踩过一次）。这条 errmsg 默认也不打印，
  需把 `shared_prefs/com.termux_preferences.xml` 的 `log_level` 改成 2（debug 包 `run-as` 可改）。
- 手机上的 Termux 换成 debug 包后 `adb shell run-as com.termux` 可用：读写它的 home、
  shared_prefs、直接跑脚本，**比敲终端可靠得多**（但 run-as 看不到 /sdcard，涉及共享存储的
  步骤仍要在 Termux 里跑）。

---

## phase-65（2026-09-25 03:5x–04:1x，平板端）ISSUE-059 #3/#4：引擎卡文案接真值 + 扩展状态跨重启清零

### 交付
- **#3 引擎卡模型文案**：`pages.dart` `_ConnectPageState` 新增 `_loadDefaults()`，
  `initState` 读 `settings.json` 的 `defaultProvider/defaultModel/defaultThinkingLevel`，
  卡片文案动态化；未配置显示「未配置」。切页返回重建 state 自动重读。
- **#4 扩展状态跨重启清零**：`ExtensionUiBridge.cancelAll()` 同时清
  `statusText`/`widgets`/`lastTitle`/`editorText`（两个调用点=停止/崩溃自愈）；
  `_ExtCommandsCardState` 补 `_svc.status` 监听触发重绘（清空不发流事件，
  且它是 const 子树，父页 rebuild 不重建它）。
- 单测：`extension_ui_test.dart` 补「cancelAll 同时清落点状态」断言；
  `dart analyze` 零问题、逻辑测试 13/13。

### 真机（小米平板 25053RP5CC，v1.0.5，覆盖安装凭证保留）
- #3：设置页选 `opencode-go/deepseek-v4.1-flash`（思考 off）→ 引擎卡同步显示
  `默认模型 opencode-go/deepseek-v4.1-flash · 思考档位 off`；设置前实测显示「未配置」。
- #4：推 `fixtures/uidemo.ts` 到工作区 `.pi/extensions/` → 重启引擎 → `/uidemo`
  走完 select→confirm→input(cancel) → 卡片出现 `状态 uidemo：select=选项A` + widget 三行；
  点「停止」→ **状态/告警行立即清空**，再启动引擎仍干净（修复前会残留到重启后）。
- 证据：`_scratch/v105_engine2.png`（#3）、`v105_status.png` / `v105_cleared.png`（#4）、
  `v105_restart.png`。

## phase-66（2026-09-25 04:1x–07:4x，平板端）ISSUE-060：compact 回执真数字 + 上下文占位 + 超时放宽 + #2 复测

### 交付
- **回执真数字**：`_refreshStats()` 改返回 `int?`（`contextUsage.tokens`）；compact 分支
  前后各取一次统计算差值；新增纯函数 `app/lib/compact_receipt.dart`（三档降级）
  + `compact_receipt_test.dart` 7 断言；不再读 pi 不返的 `tokensBefore/estimatedTokensAfter`。
- **占位不消失**：拿不到 `contextUsage` 时渲染 `上下文 —`，整段不再消失。
- **超时放宽**：compact RPC `180s → 10min`（实测 ~30k 会话一次 compact 要数分钟，
  旧值会在 pi 已成功并计费后才报"压缩失败"，回执永远看不到）。
- 闸门：`dart analyze` 零问题、逻辑测试 13/13；release v1.0.5/105（58,586,182 B，
  同签名 `450abf95…0b556`），已覆盖 `releases/` 并装平板。

### 真机验收（v1.0.5）
- **回执 PASS**：3 条小会话 compact → 抓到 `压缩完成：~1626 → ~1626 tokens`
  （`_scratch/td_10.png`），与用量条 `上下文 0.16%`（1626/1M=0.1626%）自洽。
- **占位 PASS**：压缩后 `get_session_stats` 长时间不返 `contextUsage`，用量条实测显示
  `上下文 — · 本会话 $0.0307 · 17 条`（`_scratch/v105_now.png`），不再整段消失。
- **#2 有量级复测（结论：收益不可证）**：
  - 20k tokens 会话两次 compact → **>30 分钟未完成、未计费、上下文不变**（pi 0% CPU，疑似摘要调用挂起）；
  - ~30k 会话一次 compact → 约 5–8 分钟后计费 +$0.0020、跨过旧 180s 超时，完成后
    `contextUsage` 消失（`—`），加一轮新消息后恢复 2.83%（相对 2.97% 仅 −0.14pp，含新消息增量）；
  - 小会话零收益（1626→1626）。
  - → 已把结论写回 `ISSUE-060.md`，O11 关闭为"已修但效果不可证"，不进卖点。

### ⚠️ 本轮踩坑（adb 取证）
- **SnackBar 的 y 位置随键盘状态跳**：键盘开着时在 y≈1930–2070（输入行上方），
  键盘收起时贴到 y≈2960–3090。只盯一个 band 会整条错过 —— 检测脚本必须两个 band 都扫
  （`td_5`/`td_10` 抓到回执靠的是底部 band）。
- **`uiautomator dump` 的中文会被损坏**（`压缩`→`压缩�?`），用中文当 `-match` 关键词
  会匹配不到；解析 dump 时要按 class/位置而不是中文文本。
- **compact 的完成时间不可预测**：同一台设备同一供应商，小会话秒级、30k 会话 5–8 分钟、
  20k 会话 >30 分钟不返回；连续发多个 compact 会叠加在飞的请求。

---

## phase-67（2026-09-25 08:0x–10:3x）ISSUE-061 compact 大会话无响应的根因定位

> 承接 phase-66 的遗留：~20k/30k 会话 compact >10 分钟无响应、有时零计费。
> 方法：先读 pi dist 源码，再用**本地 mock provider** 复现（`_scratch/probe-compact.mjs`），
> 最后真机对照；真机自动化中断于设备上的并发操作（已及时停止）。

### 本地复现矩阵（pi 0.87.1 + node 24 + mock provider，~25k tokens 会话）

| 场景 | 结果 |
|---|---|
| normal（正常 SSE） | ✅ **697ms 成功**（两次摘要调用；summary 40k 字符）→ pi 流程本身无挂点 |
| stall（发头后不吐数据） | ❌ 48199ms（4 次尝试 × idle 8s + 退避）→ `Summarization failed: terminated`，零计费 |
| limit（429 GoUsageLimitError） | ❌ **5ms** 快速失败、不重试 |
| err500 | ❌ 14033ms（4 次尝试）失败 |
| small（1.1k tokens） | ❌ **1ms** `Nothing to compact (session too small)`、零模型调用 |

按真机默认 `httpIdleTimeoutMs=300s` 换算 stall 场景：**4×5min + 退避 ≈ 20 分 14 秒**
才报错 —— 与真机 ">10 分钟无响应" 完全吻合。

### 代码级机制（pi dist）
- `completeSummarization → retryAssistantCall`（maxRetries=3、baseDelay=2s、cap 60s）；
  `http-dispatcher.js` 的 `bodyTimeout/headersTimeout = httpIdleTimeoutMs`（默认 300s）。
- compact 摘要 `maxTokens=min(0.8*reserveTokens, model.maxTokens)`（→13107）；split turn 有
  第二个 turn-prefix 摘要调用；`rpc-mode` 的 compact **失败也回 response（success=false）**。
- 成功压缩后 `get_session_stats` 不返 `contextUsage`，直到下一 assistant 回合（对上了 `上下文 —`）。

### 真机对照（小米平板 v1.0.5）
- `opencode-go/deepseek-v4.1-flash`：多次 compact >10 分钟无响应、零计费、上下文 2.01% 不变；
  期间 `ss -tni` 有 ESTAB 到 43.129.x:443、收发队列空（在等 provider）。
- `opencode-go/qwen3.8-flash`：同会话同现象 → **非模型特异，指向 provider/网关侧**。
- `deepseek/deepseek-flash`（官方）：测试中途会话被设备上的并发操作切走（模型变 `mimo-v2.6-flash`/high），
  **本腿作废**，待空闲复测。
- 小会话 1ms 返回 `Nothing to compact` —— 解释了 phase-66 那条"零收益回执"其实是**假成功**。

### App 修复（本 phase）
- `chat_page.dart` compact 分支：先判 `r['success'] == false` → 显示真实错误；
  `Nothing to compact` 映射为「会话太小，无需压缩（未调用模型）」。
- ISSUE-060 的"真机回执 `~1626 → ~1626`"证据**撤回**并加修正说明（真正的成功回执待复测）。

### 待办（ISSUE-061）
- Phase 4 诊断版 APK（落 compact request/response 帧与时间戳；已获用户同意，等设备空闲）；
- 设备空闲时补测 deepseek 官方通道做跨供应商对照；
- 可选：把 `httpIdleTimeoutMs` 暴露到设置页（缩短空等）。

### 纪律
- 真机上发现外部并发操作（模型/思考档位被改）后**立即停止自动化**，不与其抢设备；
  测试结论凡受污染的一律标注"作废/不可用"，不硬凑证据。

---

## phase-68（2026-09-25 10:4x–11:0x）ISSUE-061 缓解项：HTTP 空闲超时接进设置页

### 交付
- `settings_page.dart`「网络」组新增 `_choice`「HTTP 空闲超时（httpIdleTimeoutMs）」，
  可选 **5 分钟（默认）/ 30 秒 / 1 分钟 / 2 分钟 / 禁用（不限）**；选默认时删除键回落 pi 默认。
- 说明文案写明：单次 HTTP 请求多久收不到数据判超时（重启引擎生效）、调小可让卡住的请求
  （如 compact 摘要）更快失败、太短可能误杀长响应调用。
- `_idleTimeoutLabel()` 把 settings.json 里的毫秒值映射回选项标签（含 0/30000/60000/120000）。

### 机制核实（为什么这个设置真的会生效）
- App 的引擎入口是 `pi-apk/dist/bundle/cli.js → cli-runtime.js → main.js`；`main.js` 建好
  runtime 后执行 `configureHttpDispatcher(settingsManager.getHttpIdleTimeoutMs())`
  —— undici 的 `bodyTimeout/headersTimeout` 即此值，**启动时读取一次**，故提示"重启引擎生效"。
- （`rpc-entry.js` 是另一条入口，硬编码 `configureHttpDispatcher()` 用默认值；App 不走它。）

### 闸门
- `dart analyze` 零问题；`tools/run-logic-tests.ps1` 13/13 全绿。
- 真机验证待设备空闲后随 v1.0.6 构建补做（当前设备有并发使用，不抢设备）。

## phase-69（2026-09-25 11:0x–12:1x）v1.0.6 装机 + ISSUE-061 两项真机验证

### 交付
- 构建 `v1.0.6/106`（58,585,838 B，同签名 `450abf95…0b556`）→ `releases/`；
  11:12 小米平板 `adb install -r` 覆盖安装成功（凭证/会话保留），commit `0a66e42` 记档。

### 真机验证（通过）
- 设置页「网络」组「HTTP 空闲超时」渲染正确（默认「5 分钟（默认）」）；
  选「30 秒」→ 引擎页「导出诊断包」→ `piHome/settings.json` 实测
  `"httpIdleTimeoutMs": 30000`（写入路径无白名单拦截）。
- compact success 判定（phase-67 修复）：对 27 条 / `上下文 2.83%` 会话触发 compact，
  ~1s 收到第二条 SnackBar「会话太小，无需压缩（未调用模型）」——pi 侧
  `prepareCompaction()==null` 直接 `Nothing to compact (session too small)`，
  整个过程无 provider 连接、零计费。**旧版会显示假回执，修复有效**。

### 过程中澄清
- 该会话消息量低于 `keepRecent` 默认 20k → compact 永远 no-op；**「30 秒超时更快失败」
  的真机 E2E 需先造一个可压缩的大会话**（或临时调小 `compaction.keepRecentTokens`），
  本次未做；设置生效机制已由 phase-67 本地探针（idle=8s → stall 48.2s）+
  `main.js:691` 代码路径证明，记入 ISSUE-061【证据 D】。
- 设备凭证被外部清到只剩 `opencode-go` → deepseek 官方跨供应商对照阻塞（需用户补 key）。
- 事故与更正：自动化中一条 `/uidemo` 被当普通消息发出，触发一次真实模型回合
  （bash grep，已点停止中止；会话 +8 条、约 +$0.005）。已向用户说明。

## phase-70（2026-09-25 15:0x–18:0x）跨模型 compact 对照准备失败 → 发现 ISSUE-062

- 目标（用户确认）：临时调小 `compaction.keepRecentTokens`（设置页数值行）让现有会话
  可压缩 → 在平板上用两个 opencode-go 模型对照 compact（并顺带 E2E 验证 30s 超时）。
- 结果：**数值行保存不生效**——`keepRecentTokens` 三次、`reserveTokens` 一次（其中 2 次
  保存前 uiautomator dump 确认输入框已是新值），对话框关闭但 `settings.json` 无任何
  `compaction` 键；对照下拉框（`setValue`）与 engine_args 写入均正常。新建
  **ISSUE-062** 记录复现矩阵与定位建议。
- 因该阻塞 + 用户收回设备：跨模型 compact 对照未执行；ISSUE-061 Phase 4 仍挂起。
- 收尾：HTTP 空闲超时已恢复「5 分钟（默认）」并重启引擎（pid 32267→后一次重启）；
  测试截图已清理（含一张键盘剪贴板含 key 的截图已删）。

## phase-71（2026-09-25 18:xx-）ISSUE-062 离线定位与加固（用户：先离线单测）

### 交付
- 新增纯函数 `app/lib/settings_merge.dart::applyNested`（无 flutter 依赖，模式同
  workspace_paths.dart）；`SettingsManager.setNested` 改用它，并修掉"父键非对象时
  `as Map` 抛 TypeError 导致 UI 静默失败"的隐患（脏数据替换为对象继续写）。
- 新增 `app/test/logic/settings_nested_test.dart`：17 断言（新增/覆盖/删键/删空父键/
  脏数据不抛错/布尔值/JSON 往返/顶层键保真）。`tools/run-logic-tests.ps1` **14/14 全绿**。
- `settings_page.dart`：`_editInt`/`_editText` 对话框 `barrierDismissible: false`
  （点空白不再静默丢编辑）；`onSave` 包 try/catch 弹「保存失败」；非法数字输入改为
  明确提示，不再当"删键恢复默认"执行。

### 结论
- 数据层无 bug；真机 4 次失败收窄为 UI 交互层（最可能：自动化点保存时 IME 布局变化
  导致点空 → barrier 关闭 → `r==null` 静默 return）。加固后**待真机复验**。
- `dart analyze` 零问题。

### 换思路（备份路线，待设备）
- 若真机复验仍不通：不改设置，改用**新会话喂 filler 输出到 >20k tokens** 造可压缩
  会话，再跑两模型 compact 对照（ISSUE-061 剩余项）。

## phase-72（2026-09-26）UI 重构 v2：双风格双 App（P0–P8 主体落地）

### 依据
- `pipocket-ui-redesign/`（双风格规格书 + 交互结构详解 + 4 HTML 原型 + 15 渲染图）。
- 用户拍板：**先 B（暖白）后 A（深色）**；两个独立 APK（全新包名、数据不互通）；
  应用名 **PiPoC / PiPoG**；自绘风格化图标；字体内置（F1：Noto Sans SC + Noto Serif SC
  + JetBrains Mono 子集）；**保留亮度三档、取消种子色**；全量含新数据功能；
  会话 meta 费用/条数走 JSONL 全量扫描。

### 交付（代码）
- **P0/P1 设计系统**：`ui/tokens.dart`（warmLight/warmDark/coolDark/coolLight 四套 token +
  语法色 + 圆角）、`theme.dart` 重写（PiTokens ThemeExtension → ThemeData 组件映射，
  Palette/PaletteScope 兼容层）、字体子集入库 `assets/fonts`（9 文件 16.65MB，GB2312 +
  符号 7683 字，OFL 随包）、`ui/primitives.dart`（PiChip/PiCard/PiButton/PiSwitch/
  PiSegmented/PiBadge/对话框等）、`layout_breakpoints.dart`（四档断点纯函数）。
- **P0 打包**：Gradle productFlavors `pipoc`/`pipog`（包名 com.pipocket.pipoc/.pipog、
  app_name、fileprovider authority、Termux 权限/动作随包名参数化）；自绘自适应图标
  （π 矢量前景 + flavor 背景色 + 5 档 PNG 兜底，PIL 生成）。
- **P2 Shell**：`main.dart` 四档自适应（底部导航 / icon rail 56 / rail 76 / **≥1101dp 四栏**），
  `ui/nav.dart`（PiRail/PiBottomNav）、IndexedStack 保页状态、edge-to-edge、`shell_state.dart`
  跨 Tab 路由。
- **P3 聊天**：`ui/chat.dart`（ChatTopBar/UsageStatsBar/CommandStrip 键盘导航/Composer/
  ThinkingTile/ToolCallCard 计时与 aborted/ErrorCard 归因路由/代码块语法高亮）、
  `error_attribution.dart`、`syntax_lexer.dart`（纯函数）、markdown 代码块接语法高亮；
  打字机/28% 跟随/toolCallId 回填逻辑未动。
- **P4 会话**：`ui/sessions_page.dart`（搜索防抖/cwd 分组/长按菜单/删除确认/新旧会话切换），
  `session_stats.dart` + `session_stats_service.dart`（**JSONL 全量扫描**：Isolate + mtime 缓存 +
  只解码含 usage 行；费用=usage.cost.total 汇总，条数=user+assistant）。
- **P5 引擎**：`ui/engine_page.dart`（EnginePage 完整版 + EnginePane 右列；hero/指标/
  扩展与保活双列表/日志展开/工作区/自检回执持久化/诊断包/扩展信任弹窗），旧 `pages.dart` 删除。
- **P6 设置**：二级导航列（≥1000dp 三栏，跳转锚点 + shellRequest 定向：错误卡 →
  供应商/网络分组）；新增「供应商凭证」分组（内嵌 ProviderKeyCard）；手机整页滚动。
- **P7 第二批**：steer/followUp 改居中单选弹窗（推荐标记、不可遮罩关闭）；工作区浏览器
  新增「新建文件夹」；供应商目录页以设置分组形态先行（完整目录页后续批次）。

### 闸门
- `dart analyze` **零问题**；`tools/run-logic-tests.ps1` **18/18 全绿**
  （新增 layout_breakpoints / error_attribution / syntax_lexer / session_stats 四组）。
- 双 flavor release APK 构建成功：`pipoc-v1.1.0`、`pipog-v1.1.0`（各 67.1MB，含字体 ~16MB）。

### 真机验证（2026-09-26，小米平板 7S Pro / HyperOS 3.0，**PASS**）
- 安装：MIUI 首装需「USB 安装」放行；已装包用 `adb install --user 0 -r` 可静默更新。
  两 App 共存：`com.pipocket.pipoc` + `com.pipocket.pipog`（数据各自独立）。
- DPR：`wm density=400` → **2.5 实测**，逻辑 854×1280dp，与设计假设一致。
- PiPoC（暖白）：平板竖屏（rail+单页）与横屏四栏（rail 76 + 会话 272 + 聊天 + 引擎 296）
  均按设计渲染；引擎资产解压 → 启动 → **连通性自检 2.8s ✓**（kimi-k2.6 真实回复 OK）；
  扩展信任弹窗（ISSUE-056 D15）正常；自检回执跨页/面板共享并持久化。
- PiPoG（深色）：四栏渲染正确（白底主按钮、独立工作区 `…/com.pipocket.pipog/`），
  首启引擎面板正确显示「安装引擎资产」入口。
- 会话统计口径修正：按 pi `getSessionStats` 对齐后（所有 `type=="message"` 计数 +
  toolResult usage 计费），真机列表 meta 与聊天统计条一致（12:47 会话 3 条）。
- 修复项：`$vm.selfTestText` Dart 插值 bug（需 `${...}`）；会话列在 agent_settled 后自动刷新；
  引擎面板补「安装资产」入口；自检回执改全局 ValueNotifier。

### 交付 APK
- `releases/pipoc-v1.1.0-arm64-release.apk`（67.1MB，`--flavor pipoc`）
- `releases/pipog-v1.1.0-arm64-release.apk`（67.1MB，`--flavor pipog`）

### phase-72 补充：平板版剩余项收尾（同日，真机逐项验证）
- **供应商完整目录页**（设计 D.3）：`ui/providers_page.dart` —— 已配置行（Key ••••••••
  蒙版+已配置+删除）、OAuth 行（kimi-coding 说明弹窗）、38 家目录（搜索/认证类型/状态/
  配置按钮）、抽屉式表单（Key 明文切换/剪贴板导入/高级 Base URL+特有 env）；设置页改为
  入口行 + 实时"已配置 N 家"计数；旧 `provider_card.dart` 删除。
- **steer 记忆**（设计 D.4）：首次选择写入 `streamingBehavior`，之后流式发送直接投递；
  设置「消息队列」新增「流式中发送（记忆）」行，可改回每次询问。
- **会话搜索命中**（设计 D.5）：标题与 cwd 组头 `mark` 高亮 + 「N 条命中」计数。
- **设置行状态**（设计 D.1）：二级导航项数（4/8/2/2/5/2/3/5/38/6/2/2/2）；
  compaction 两行「🟡 待真机复验 (ISSUE-062)」；packages 行「npm 来源不可用 · 沙盒无 npm」；
  开关改用 PiSwitch（40×23）。
- **引擎页/面板**（设计 D.2/§3.10）：自检前确认弹窗；日志行级着色（时间戳三级灰、
  ok 绿、warn amber、error 红）与长按复制单行；面板状态胶囊点击跳引擎页；整张工作区卡
  可点进目录浏览器；已加载 chips 按 pi 命令来源统计（扩展/技能/模板）。
- **工作区整页浏览器**（设计 D.6）：`dir_picker.dart` 由 AlertDialog 改整页（返回/新建
  文件夹/刷新/权限提示条/面包屑+会话数/最近工作区/文件行含体积/底部「在当前目录新开会话」）。
- **修复**：设置分组跳转因 ListView 懒构建导致 `ensureVisible` 目标 context 为空 ——
  内容区改 `SingleChildScrollView`，跳转正常。
- **四套变体真机确认**：暖白浅/深、深色浅/深 四栏渲染均正确（浅色下主按钮黑底白字）。
- 交付 APK 更新：`releases/pipoc-v1.1.0-arm64-release.apk`（67.1MB）。

### phase-72 补充 2：手机端（OPPO Find X9 Ultra，ColorOS 16 / Android 16）真机回归
- 设备实测：`wm size=1440x3168, density=640` → **DPR 4.0、逻辑 360×792dp**，与设计假设一致。
- 四档断点：竖屏走底部 NavigationBar（66 含手势区）；横屏 792×360 走 icon-only rail 56 +
  单列紧凑布局（cwd/提示行/统计条右侧按设计隐藏）；页面 padding 收窄到 14。
- 修复（真机抓到，代码已改）：
  1. **手机横屏键盘遮挡输入区**：ColorOS 横屏不触发 Scaffold IME 缩放（实测 viewInsets
     上报 215dp，但固定区总高超出 360dp 视口被裁）。改为 Shell `resizeToAvoidBottomInset:false`
     + 聊天页底部自管 `viewInsets`（AnimatedPadding）；键盘弹出时隐藏统计条/横屏横幅并收紧
     内边距，输入区完整可见（横竖屏均复验）。
  2. **引擎页手机布局**：hero 状态块与按钮改纵向堆叠（原横向按钮压字）；指标卡 4 列改
     2×2（原值被截断为「0.8…」）。
  3. **发送键使能滞后**：`_canSend` 已接入输入监听但未传组件（协作者遗留半成品），
     补 `PiComposer.canSend` 参数接通。
- 双 App × 双设备安装：PiPoC/PiPoG 四端均装、版本 code 111→**112**（平板此前被外部
  安装为 111 导致降级拒绝，pubspec 升 `1.1.0+112`）。
- releases 双包刷新（67.1MB/个）。二真机闸门：`dart analyze` 零问题、逻辑测试 18/18。

### phase-72 补充 3：手机免凭证补验 + 设备清理
- **供应商目录页**（360dp）：目录列表、搜索、徽章/配置按钮、抽屉表单（Key 掩码切换/剪贴板/
  高级折叠/保存）全部正常，无溢出。
- **工作区整页浏览器**（360dp）：权限条/面包屑（存储 › Android › data › …）/..上一层/
  空目录提示/底部「在当前目录新开会话」均正常。
- **PiPoG 手机横屏**：icon rail 56 + 紧凑单列 + 输入区正常（浅色模式）。
- **命令条键盘导航**：真机实测发现两个问题并修复 ——
  ① 单行 TextField 会消费 ↑/↓（Home/End）与 Tab（焦点遍历），祖先 Shortcuts 收不到；
     改为 `HardwareKeyboard.addHandler` 全局拦截（strip 激活时截断，其余键放行），
     `adb keyevent 20/61` 实测：选中态迁移 + Tab 补全写入 `/pwd` 均通过；
  ② 横屏「键盘 + 命令条」叠加再次挤出输入区：输入期间收起顶栏（标题/chips 非输入必需）。
- **触控目标**：PiSwitch 视觉 40×23 不变、热区扩至 48×48（§6 要求），设置页开关行随之
  略增高（真机复核正常）。
- **设备清理（用户确认直接卸载）**：
  - 卸载手机端 ISSUE-051 演示 App `com.example.myapp`；
  - 卸载双机旧客户端 `com.pipocket.pipocket`（平板 v1.0.6 / 手机 v1.0.3，均闲置），
    旧沙盒内历史会话/Key/工作区随之作废（无迁移，用户已确认）；
  - 验证：双机 `pm list packages` 仅剩 `com.pipocket.pipoc` / `com.pipocket.pipog`。
  - 保留：仓库 `ondevice-android/` 工具链与 `releases/pipocket-v1.0*.apk` 历史产物。
- 手机 E2E 三项（steer 弹窗/会话长按菜单/附件链路）经确认不做（不录 Key），
  以平板已验证结论为准。

## phase-73（2026-09-26 14:32–14:38，平板端）ISSUE-062 真机复验 PASS——数值行保存修复闭环

> 设备 = 小米平板 25053RP5CC，包 = `com.pipocket.pipoc` v1.1.0（phase-72 构建，
> 含 phase-71 的 `settings_merge.dart` + UI 加固）。旧包 `com.pipocket.pipocket`
> 已非交付目标，不再在其上复验。

### 复验步骤与结果（全 PASS）
1. 设置 → 压缩与重试 → `keepRecentTokens` 20000 → 8000：对话框无「保存失败」，
   **行值即时刷新为 8000**。
2. `reserveTokens` 16384 → 16000：行值即时刷新为 16000（第二行同路径交叉验证）。
3. 引擎页「导出诊断包」：`settings.json` 实测
   `"compaction": {"keepRecentTokens": 8000, "reserveTokens": 16000}` —— **写盘成功**。
4. 停止 → 启动引擎（pi pid 13774，PPID=App 主进程）：再次导出，两键原样保留，
   引擎正常启动（前台 Service 正常）。
5. 加固回归：数值对话框打开时点对话框外空白（旧失败假说路径）→ 对话框不关闭、
   编辑不丢（`barrierDismissible:false` 生效）。

### 证据与产出
- 诊断包 `_scratch/d0.txt`（14:33 键出现）、`d1.txt`（14:36 重启后持久）、`d2.txt`（14:38 两键齐全）；
  界面 dump `_scratch/p0-13.xml`（两行显示新值）、`p0-14/15.xml`（点空不关对话框）。
- `settings_page.dart` 移除两行「🟡 待真机复验 (ISSUE-062)」标记（phase-71 的
  `barrierDismissible:false` + try/catch 加固被真机证明有效）。
- 闸门：`dart analyze` 零问题；`tools/run-logic-tests.ps1` **18/18 全绿**。
- ISSUE-062 状态改为 PASS；**ISSUE-061 的「调小 keepRecentTokens 造可压缩会话」路线解锁**。

### 设备当前状态（留给 ISSUE-061 用）
- 引擎运行中；凭证仅 `opencode-go`（deepseek 官方缺 key，跨供应商对照仍需用户补）；
- `compaction.keepRecentTokens=8000` / `reserveTokens=16000`（测试值，正合 compact 对照；
  如需还原，行内留空保存即删键）。

## phase-74（2026-09-26 15:2x–16:5x，平板端）ISSUE-061 实测：stall 未复现，三模型 compact 全通 + 收益实证

> 设备 = 小米平板 25053RP5CC。目标：用 phase-73 解锁的 `keepRecentTokens=8000` 造可压缩会话，
> 在多模型上对照 compact，并 E2E 验证 30s HTTP 空闲超时。
> ⚠️ 期间检测到并发会话在用同一台平板（16:12/16:51 两次覆盖安装 v1.1.0/112、
> 16:48 SwipeUpClean 强停），按纪律及时停止自动化；污染情况逐条标注（见文末）。

### 会话准备（零额外模型调用外的常规成本）
- 用一条 prompt 让模型跑 `seq 1 1000|sed s/^/Lorem…/` 的 bash 填充：**上下文 8%（≈21k tokens）**，
  5 条消息；这正是 phase-67 报告的会卡区间（~20k/30k）。
- 全程 `httpIdleTimeoutMs=30000`（30s）并重启引擎，引擎卡「空闲超时 30s」确认生效。

### compact 三模型对照（同一会话/同类填充，App 内「⋯ → 立即压缩上下文」）
| # | 时间 | 模型（opencode-go） | 结果 | 压缩前 | 耗时 |
|---|------|----------------------|------|--------|------|
| 1 | 15:56 | deepseek-v4.1-flash | ✅ 压缩完成 | ~21151 tokens | ~8s |
| 2 | 16:02 | qwen3.8-flash | ✅ 压缩完成 | ~20378 tokens | ~15s |
| 3 | 16:37 | kimi-k2.6 | ✅ 压缩完成 | ~21592 tokens | ~15s |

- 回执为 phase-66 的降级文案「压缩完成（压缩前 ~X tokens，压缩后统计暂不可用）」——
  pi 压缩后 `contextUsage` 要到下一 assistant 回合才恢复，与 ISSUE-061 证据 B 一致。
- **9/25 的「>10 分钟无响应/零计费」stall 今日未复现**：同一 provider 网关三种模型全部秒级完成。
  → 判定为 **provider 侧当时性异常**，非 pi/App 缺陷；phase-67 的根因定性仍成立
  （stall 时最坏 4×idle 才报错），App 侧 success 判定与超时设置继续作为缓解保留。
- 30s 空闲超时对健康 compact 无副作用（8–15s 完成，未触发 idle 计时）。

### 收益实证（回答 ISSUE-060「效果不可证」）
- 压缩后发一条「Reply OK only.」→ 正常答 OK，用量条从 **8% → 1%**（同一 kimi 窗口，
  ≈ 21.6k → 3–5k tokens，**降幅约 87%**），会话可继续对话。
- 结论：compact 在 pi 0.87.1 + 健康 provider 下**有效且可观测**；ISSUE-060 的
  「回执/占位/超时」修复全部在真机生效。

### 顺带修复：v2 发送键「普通打字后禁用」回归（P0，阻塞本次测试）
- v2 重构后 `chat_page.dart` 的 `_onInputChanged` 只在 `/` 命令态变化时 `setState`，
  普通打字从不重建 `PiComposer` → `canSend=false` 恒定 → **发送键点了没反应**（纯手动输入无法发消息）。
- 修复：新增 `_canSend` 状态并在翻转时 `setState`（`chat_page.dart:121/714-726`）；
  构建 v1.1.1（111）装机实测：打字→发送成功。
- 并发会话随后在 `PiComposer` 加了可选 `canSend` 参数并接线（`ui/chat.dart:707/721/726`、
  `chat_page.dart:1329`），两处修改已合并、互不冲突。

### 设备意外退出的归因（非 App 崩溃，已查实）
`dumpsys activity exit-info`：16:48:45 pid=7102 reason=10(USER REQUESTED)/subreason=21(FORCE STOP)
description=**SwipeUpClean**；16:12:16 与 16:51:58 reason=16（**PACKAGE UPDATED**，并发会话装机）。
→ 两次「App 消失」均为并发会话操作，**不是 crash**；logcat 无 FATAL。

### ⚠️ 遗留（平板已由用户取走，未能现场收尾）
1. **恢复默认未完成**：设备上 `keepRecentTokens=8000` / `reserveTokens=16000` /
   `httpIdleTimeoutMs=30000` 三项测试值仍在（settings.json 为 App 私有，下次连机在
   设置页改回：HTTP 空闲超时选「5 分钟（默认）」、两行数值**留空保存**即删键，再重启引擎）。
2. **测试会话未清理**：工作区 `/storage/emulated/0/pi agent/default` 下有一条
   「Use the bash tool…」会话（15 条、$0.05，含两轮 filler + 三次 compact），
   留作证据；下次连机可在会话页长按删除。
3. **跨供应商对照（deepseek 官方）仍缺 key**：设备凭证只有 `opencode-go`，无法做；
   建议用户录入官方 key 后补测（预期同样秒级，若复现 stall 则按 ISSUE-061 走诊断版）。
4. Phase 4 诊断版 APK（落 compact 帧）：因 stall 未复现、无法复制的窗口，**不再需要**，
   除非跨供应商补测再复现。

### 污染标注（纪律要求）
- compact #1/#2 跑在 v1.1.1（111）→ 可信；
- compact #3 与收益实测跑在并发会话的 v1.1.0（112）构建上（共享树，含发送键修复）→ 结果可信，
  但构建归属为并发会话，非本会话产物；
- 恢复默认的三次点击发生在 16:47（紧接着 App 被强停/覆盖安装）→ **不作为**「已恢复」证据。

## phase-75（2026-09-27 01:08–01:22，平板端）phase-74 遗留 1/2 收尾：设置还原 + 测试会话清理 PASS

> 承接 phase-74「⚠️ 遗留」第 1/2 项（第 3 项跨供应商对照仍待用户补 deepseek 官方 key；
> 第 4 项诊断版维持「不需要」）。设备重连：Xiaomi 25053RP5CC，包 `com.pipocket.pipoc`
> v1.1.0（112），凭证保留 `opencode-go`，打开 App 时引擎经 `engine_active` 自动恢复。

### 执行与结果（全 PASS）
1. 设置 → 压缩与重试：`keepRecentTokens` 8000 → **清空保存** → 行值即时刷新为 **20000**（pi 默认）；
   `reserveTokens` 16000 → **清空保存** → 行值即时刷新为 **16384**（pi 默认）。
   （即 ISSUE-062 phase-71 修复的「留空=删键」路径，反向场景再次真机通过。）
2. 设置 → 网络：HTTP 空闲超时 30 秒 → **5 分钟（默认）**；保存后引擎页保活卡
   `httpIdleTimeoutMs —`（不再显示 30s）。
3. 引擎「停止 → 启动」（日志 01:15:26 退出 code=143 / 01:15:44 启动；`pi` pid 2646、
   PPID=App 主进程）——让还原后的设置生效；引擎卡恢复「运行中」且无空闲超时覆盖字样。
4. 会话页长按「Use the bash tool…（昨天 16:38 · 15 条 · $0.05）」→ 删除会话 → 二次确认「删除」；
   删除后引擎页工作区计数 **2 → 1 个会话**。
5. 导出诊断包（改后 `_scratch/e0.txt`、重启后 `_scratch/e1.txt`）：`settings.json` 仅剩
   `defaultProvider/defaultModel/defaultThinkingLevel/shellPath` —— `compaction.*` 与
   `httpIdleTimeoutMs` **均已删键**，引擎日志含 01:15:26 停 / 01:15:44 起两行。

### 证据
- 截图：`_scratch/p75_set5.png`（compaction 两行默认值）、`p75_set1.png`（5 分钟（默认））、
  `p75_eng.png`（保活卡 `httpIdleTimeoutMs —`）、`p75_sess.png`（bash 会话已消失）；
- 诊断包：`_scratch/e0.txt` / `_scratch/e1.txt`；UI dump：`_scratch/cur.xml` / `sess.xml`。

### 收尾后的设备状态（留给后续）
- 引擎运行中（前台 Service 正常）；凭证 `opencode-go`（deepseek 官方 key 仍缺，跨供应商对照待补）；
- 设置全部为默认：compaction 无覆盖键、`httpIdleTimeoutMs` 无覆盖；
- 未动的历史痕迹：`pi agent/default` 下 1 条空会话「（无文本消息）0 条 · —」、
  App 私有工作区 2 条「连通性自检」会话（phase-72/73 验证产物，按需再清）；
- ISSUE-061 仅剩「跨供应商对照（deepseek 官方）」一项，属用户 key 依赖。

## phase-76（2026-09-27 10:3x–13:0x，手机端）v1.1.1：顶栏重排 + 全页体检 + E2E 三项补齐（ISSUE-063）

> 范围（用户拍板）：修 bug + 手机全页体检 + 补齐 phase-72 因无 Key 跳过的 E2E 三项。
> 设备 = OPPO PMA110（360×792dp，ColorOS 16）；交付 = PiPoC/PiPoG **v1.1.1 (113)**。

### 用户报的本体：聊天顶栏长模型名挤压（复现 + 修复）
- 复现：`opencode-go · deepseek-v4.1-flash` 即触发；根因是 `PiChatTopBar` 的按钮跨两行
  居中、chips 行被按钮吃掉 ~70dp，模型 chip（上限 240dp）+ 思考 chip ≈ 313dp > 可用 ~262dp。
- 修复（`ui/chat.dart`，按设计原型）：竖屏/平板 = 标题行右侧放按钮、chips 行独占整宽；
  模型 chip 包 `Flexible`（先省略模型名，永不推挤思考 chip / 按钮）；横屏 compact 单行
  不变、chips 加 `Flexible` 兜底。
- 验证：最坏命名 42 字符竖屏 chip 内省略、无重叠；横屏单行正常（ph30/ph31）。

### 体检/回归抓到的其它 4 处（均修复 + 真机验证，详见 ISSUE-063）
1. 统计条手机竖屏未按规格隐藏「上次自检」，把费用挤成 `· $…` → `selfTestText: isPhone ? null`。
2. 设置页 `_valueRow` 标签/值各分一半 → `（keepRecentTokens20000 >` 粘连；
   改为值列限宽 45% + 10dp 间距（LayoutBuilder），标签拿剩余宽度。
3. **v2 功能性回归：流式 steer/followUp 入口丢失**（composer 重写时删了 v1 的
   `onSubmitted`，且发送钮流式中同位替换为停止 → 无任何发送触发路径）；
   补 `textInputAction: send` + `onSubmitted`。
4. 设置页跨 Tab 偏好显示陈旧（IndexedStack 不重建）：新增 `activeTab` 通知，
   切回设置页 `_reload()`。

### E2E 三项（此前「不录 Key」跳过，本轮手机已有可用凭证）
- **长按菜单 + 导出 HTML**：六项菜单渲染正确，回执路径完整换行（ph6/ph7）。
- **附件链路**：SAF 选 `test-note.md` → chip → 发送 → 模型正确回复 `PLUTO-4217`
  （内联内容进 prompt，ph19–21）。
- **steer**：流式中发送 → 二选一弹窗（steer 推荐 / followUp）→ 确认 → 模型按新指令
  回复 `BANANA`（ph24/ph27）；记忆写入并在设置页可见。
- 全页体检（竖/横 × PiPoC/PiPoG）：聊天/会话/引擎/设置/供应商/工作区/命令条逐屏无裁切。
- 手机 E2E 约 5–6 次 flash 级调用（< $0.01）。

### 交付与闸门
- `dart analyze` 零问题；`run-logic-tests.ps1` 18/18；双 flavor release 构建（67.1MB/个），
  同签名覆盖安装（`450abf95…0b556`）；`releases/pipoc|pipog-v1.1.1-arm64-release.apk` 已更新
  （v1.1.0 保留为上一版）。
- 遗留：平板（四栏宽屏）本轮未连机，改动共享、下次连机抽查；手机当前空会话的模型被切到
  `deepseek-v4-flash-vision-exp`（原 `kimi-k2.6` 不在当前可用列表，无法从 picker 切回）。

## phase-77（2026-09-27 21:33–23:1x，平板端）剩余工作收尾：四栏宽屏真机验收 + 平板专有缺陷修复（ISSUE-064）

> **范围**（用户拍板「完成平板端所有剩余工作」）：补上 phase-76 的唯一遗留——**平板四栏宽屏未连机**；
> 顺带把该路径上从未被验过的代码跑一遍，抓到的平板/宽屏专有缺陷全部修掉。
> 设备 = Xiaomi Pad 7S Pro `25053RP5CC`（Android 16 / HyperOS，2136×3200@400dpi → 竖屏 854dp / 横屏 1280dp）；
> 交付 = PiPoC / PiPoG **v1.1.2 (114)**。

### 装机与基线

- v1.1.1（113）双 flavor 同签名覆盖安装 → 数据/凭证（`opencode-go`）保留；其后同法装入 v1.1.2（114）。
- 横屏 **1280dp** 命中 `PiDensity.wide`（四栏），竖屏 854dp 命中 `tablet`（rail + 单页）。
- 引擎：`pi` 为 App 子进程 + `EngineForegroundService.isForeground=true`；`engine_active` 自动恢复复验
  （`am force-stop` → 重开 App → `pi` 自动拉起 PASS）。
  ⚠️ 如实记录一处：**装包后首次启动（21:33）未自动恢复**（引擎页显示「引擎已停止」），
  其后 `force-stop` 重开、22:24 装 v1.1.2 后重开**都恢复了**；2/3 次成功，未复现稳定条件，留作观察项。

### 四栏宽屏（≥1101dp）真机验收——phase-76 遗留项，PASS

| 面 | 结果 |
|---|---|
| 骨架 | rail 76 + 会话列 272 + 聊天 636 + 引擎面板 296 四栏并置，1280dp 下无裁切/重叠 ✅ |
| 聊天顶栏（ISSUE-063 改动） | 按钮进标题行、chips 行独占整宽；长模型名 `opencode-go · deepseek-v4.1-flash` 在 chip 内省略、**不推挤思考 chip** ✅ |
| 统计条 | 平板保留「上次自检」（仅手机竖屏隐藏，规格 §5）✅ |
| 设置数值行（ISSUE-063 改动） | `keepRecentTokens 20000` / `reserveTokens 16384` / `HTTP 空闲超时 5 分钟（默认）` 标签与值各就各位，长说明换行不碰撞 ✅ |
| 供应商页 / 工作区选择器 | 全屏路由居中布局；38 家目录 + 已配置 1 家；面包屑 + 「在当前目录新开会话」✅ |
| 双 flavor | PiPoC（暖色）/ PiPoG（深色）四栏 + 引擎页均 PASS；PiPoG 自带资产（assetVersion 5）与电池白名单（已加入 · ≈30min）✅ |

### 核心链路回归（v1.1.1 → v1.1.2，模型 `opencode-go / deepseek-v4.1-flash`）

- **聊天 E2E**：模型跑 `echo tbok9271` → 流式 → 工具卡 → **展开显示真实输出 `tbok9271`**（ISSUE-044 在平板复验）✅
- **流式 steer**（ISSUE-063 修复 + phase-64 语义，平板四栏复验）：`sleep 30` 造 30 秒工具窗口 →
  流式中再发 → **弹出「当前正在生成回复」二选一卡片（steer 推荐 / followUp）** → 选 steer →
  snackbar「已排队（steer，尽快介入）」→ **同一轮内**模型改口回 `steerOK` ✅
  （注：v2 是「记忆优先」——设置页「流式中发送（记忆）」非「每次询问」时不再弹窗，本次先复现弹窗再验证投递。）
- 模型 picker、会话长按菜单（重命名/克隆/分叉/导出 HTML/删除）、**导出 HTML 回执**
  （`已导出：/data/user/0/com.pipocket.pipoc/files/pihome/exports/<id>.html`）、删除二次确认、目录选择器 ✅
- 记账：本轮真机约 6 次 flash 级调用（<$0.02）。

### 平板专有缺陷：6 修 + 1 文案（详见 `ISSUE-064.md`）

只在平板/宽屏出现、手机端 phase-76 看不到的问题：

| # | 症状 | 修复 |
|---|---|---|
| T8 | rail 显示陈旧 `v1.1.0`（版本位只在 tablet/wide 渲染） | `main.dart` 常量 → `v1.1.2` |
| T2 | 聊天「更多」菜单弹到窗口最右、**压在引擎面板上** | 改为按按钮 RenderBox 锚定 |
| T5 | 平板**旋转后输入框内容丢失**（附件/流式状态同理） | ChatPage 加 GlobalKey，跨密度搬移 State |
| T1 | 引擎面板 296dp 的按钮放长回执 → RenderFlex overflow | 按钮 label 包 Flexible + 单行省略 |
| T10 | 自检失败后仍长期显示「上次自检 Ns ✓」（假 ✓） | 仅成功才落盘 |
| T3 | 面板工作区长路径静默裁切 | 加 `TextOverflow.ellipsis` |
| C1 | 装包对话框仍把 `npm:@foo/bar` 列为合法写法 | 只列 `./local/path` + 注明 npm 不可用 |

未修但如实留档：**T6 重复 ViewModel**（wide 下 page/pane 双挂，`get_session_stats`/`listSessions`/`EngineLog.tail`
各跑两遍，架构项）、**T4/T9 规格偏差**（触控目标 <48dp、`PiMetrics` 死字段）。

### compact 复测：**在平板复现了 ISSUE-061 的 stall**（重要）

- 对「say a few phrases…」（11 条 / 上下文 5%）走聊天菜单「立即压缩上下文」：`压缩中…（会消耗一次模型调用）`
  toast 正常，费用 $0.03 → $0.04（**确实发起了模型调用**），上下文条按设计转 `—`；
  **结果回执 6 分钟未到**（45 轮 × 8s 轮询无果），期间 App 与其余 RPC 正常响应。
- 两次尝试的采集本身各踩一坑：第一次 8 秒等待错过 4 秒 snackbar；第二次设备 5 分钟自动息屏导致漏采。
  已把「回执是短 toast，必须 1–2 秒内抓」与「测试期先调长 `screen_off_timeout`」写进脚手架（`_scratch/tb*.py`）。
- 结论：ISSUE-061 的 provider 摘要请求 stall **在 v1.1.2 平板 + opencode-go 上可复现**（非手机独有）；
  「真数字回执」仍取不到，**跨供应商对照（deepseek 官方 key）依旧缺凭证**，ISSUE-061 维持开放。

### 设备收尾（PASS）

- 删除 4 条 agent 造的测试会话（空会话、2 条「连通性自检」、本轮 bash 测试会话）；
  **保留**「say a few phrases…（13 条 / $0.04）」作为 phase-74 compact 佐证。
- 还原测试偏好：`流式中发送（记忆）` steer → **每次询问**；`screen_off_timeout` 1800000 → **300000**；
  `accelerometer_rotation` → 1（自动旋转）；`user_rotation` → 0；PiPoG 引擎停止（回到到手时状态）。
- phase-75 的 compaction / httpIdleTimeout 还原未被本轮改动破坏（`settings.json` 仍只有四个键）。

### 交付与闸门

- `dart analyze` 零问题；`tools/run-logic-tests.ps1` **18/18**；`check-engine-libs.dart` 22 个 ELF 自洽。
- `pipoc|pipog-v1.1.2-arm64-release.apk`：`aapt2` 校验 `com.pipocket.pipoc|pipog` / **1.1.2 / 114** /
  label PiPoC|PiPoG / minSdk 24 / targetSdk 36；`apksigner` 证书 SHA-256 `450abf95…10b556`（同签名覆盖升级）。
- 构建：`JAVA_HOME=C:\Program Files\Java\jdk-22` 前台构建，pipoc 150.9s + pipog 65.7s；改文案后增量 27.1s / 26.7s。

### 本轮明确不做（如实）

- ISSUE-061 跨供应商对照（**缺 deepseek 官方 key**，设备凭证只有 `opencode-go`）；T6 架构去重；
  T4/T9 规格偏差；O8（把 npm 真接上，需 npm JS 入资产 + bump assetVersion）；O2/D5（bash 无 node 的
  `BASH_ENV` 注入）；O10（装包对话框输入法污染防护）。（O5 图片附件实测随后在 phase-78 补做 PASS。）

## phase-78（2026-09-27 23:35–23:55，平板端）补做 O5 图片附件模型描述实测 + `/` 命令条复核（PASS）

> 承 phase-77「本轮明确不做」里的 O5——图片附件的**模型描述**自 phase-35 起一直挂着「待用户日常实测」。
> 设备 = 小米平板 25053RP5CC，PiPoC v1.1.2（114），模型 `opencode-go/deepseek-v4-flash-vision-exp`。

### 方法：为什么自己造图（判据必须客观）

随手截一张图当判据是不行的——模型完全可能照抄会话历史里的文本、「装作在看图」。所以用
`_scratch/make_vision_probe.py`（Pillow）生成 1200×800 探针图，放三段**相互独立、且从未以文本进过任何会话**的信息：
① 随机码 `VISION9197`（本机 `Get-Random` 现场生成）；② 三个几何图形（蓝三角/左上、黄方块/居中、红圆/右下）；
③ 中英文短语（`紫罗兰色的猫`、`7 个方块`）。推入 `/sdcard/Download/` 并触发媒体扫描。

### 结果（PASS）

| 步骤 | 结果 |
|---|---|
| ＋ 附件入口 | 打开 MIUI「安全访问」**多选对话框**（不是全屏 SAF）：勾选文件后还要再点「确定」才返回 ✅ |
| 回到 App | chip 显示 `vision_probe.png · 32KB`；会话标题带前缀`（附件：图片 vision_probe.png，已作为视觉输入）` ✅ |
| 提问一 | 模型回 `Blue triangle (top-left)` / `Yellow square (center)` / `Red circle (bottom-right)`——**三项图形与方位全对**；随机码读成 `VISION917`（少一位） |
| 提问二（**不重新附图**） | 逐字母回 `V-I-S-I-O-N-9-1-9-7`，**完全正确** → 既证明图片内容确实进了模型，也说明**图片随会话历史保留**、追问不必重发 |

### 如实记录（不含糊）

- 首次把 10 位码读成 9 位，要求「逐字母」后才全对 → 属**模型对图的 OCR 精度**，非通道缺陷
  （App 侧 `images.autoResize` 上限 2000×2000，本图 1200×800 不触发缩放）。
- 模型未回答「中文短语」那半句（只答了逐字母部分）——记为观感问题，不影响判据。
- 脚手架认知修正：MIUI 这个 picker **点行只是勾选**，必须再点「确定」；本轮前两次「点了没反应」是这个原因，
  不是 App 没收到回调。

### 顺带复核：`/` 命令条（平板首次验）

- 输入 `/` → 补全条渲染 `/cd <目录>` `/pwd` `/ws` `/help`；执行 `/pwd` → 回显
  「当前工作区：/storage/emulated/0/pi agent/default（引擎正在运行…）」，消息数不增、`pi` 进程 PID 不变
  → **零 token 本地命令在平板成立** ✅

### 收尾

- 删除本轮视觉测试会话；移除推入的 `/sdcard/Download/vision_probe.png`；设备回到「1 条真实会话 + 引擎运行中」。
- 本轮**无代码改动**，闸门沿用 phase-77：`dart analyze` 零问题 / `run-logic-tests` 18/18 / `check-engine-libs` 22 ELF。

## phase-79（2026-09-27 23:55–2026-09-28 00:4x，平板端）ISSUE-056 尾项逐条补验 → **抓到并修掉 v2 回归**（v1.1.3）

> 承 phase-78，继续补平板端剩余项。ISSUE-056 的「扩展钩子上屏」是全项目**唯一一项既无验证记录、
> 文档又互相矛盾**的验收：issue 清单大半没勾，但正文写着「setStatus/setWidget 上屏成立」。
> 设备 = 小米平板 25053RP5CC，PiPoC v1.1.2 → **v1.1.3（115）**。

### 做法：自写补验夹具（零模型调用）

`fixtures/uidemo2.ts`（新增入库）注册 `/uidemo2`，覆盖旧 `uidemo.ts` 没做的：**notify 三色 /
setTitle / set_editor_text / confirm 取消路径 / setStatus+setWidget 清除**；为让「跨 Tab 可达」
可确定性复现，handler 开头先 `setTimeout` 4 秒再动 UI。推到 `/sdcard/pipocket-ext/`，经
设置页「扩展（启动）→ 添加扩展文件（--extension）」登记 + 重启引擎加载，聊天里敲 `/uidemo2` 触发。

### 抓到的真问题：**v2 重写丢了扩展状态上屏（回归）**

- v1（`pages.dart` 的 `_ExtCommandsCard`）确实读 `bridge.statusText / widgets / lastTitle` 并回显；
  phase-72~74 的 v2 重写把这段整块丢了，宿主里只留一句注释「上屏呈现按 issue 分期留待下一轮」。
- 于是 **v1.1.0~v1.1.2 实际不上屏**，而 `ISSUE-056.md` 正文与 `progress.md` 一直记着「上屏成立」——
  文档与真机不符（本轮先按文档预期去验，才暴露出来）。
- 修复（`app/lib/ui/engine_page.dart`）：① `_EnginePageState` 订阅 `extensionUi` 流 **+ `engine.status`**
  （后者覆盖「引擎停止清空落点时不发流事件」，ISSUE-059 #4）；② `_extCard` 按 v1 语义回显
  `标题 / 状态 key：值 / widget 行`（单行省略）；③ 四栏引擎面板徽章「扩展 ×N」→「扩展命令 ×N」
  （原来与引擎页的「扩展 ×N（文件数）」同名不同义）。

### 验收结果（平板实测）

| 项 | 结果 |
|---|---|
| 加载可见性 | 引擎页卡 `/sdcard/pipocket-ext/uidemo2.ts` + `扩展 ×1 · 扩展命令 ×2 · 工具 ×8 · 信任已开启` ✅ |
| 命令转发 | `/uidemo2` 不再回本地帮助，pi 侧执行扩展，对话框链启动；**零 token**（上下文 0% / $0.00）✅ |
| **跨 Tab 可达** | 延迟 4 秒后弹窗 → 发送后切到**引擎页**，`uidemo2 confirm` 照样出现（`_scratch/ext1.png`）✅ |
| 对话框取消路径 | 点「否」→ 扩展收到 `confirm 返回 false`，后续步骤继续、无挂起 ✅ |
| set_editor_text | 输入框出现 `EDITOR-MARKER-8899` ✅ |
| **setTitle/setStatus/setWidget 上屏** | 修后实拍 `标题：TITLE-MARKER-7788` / `状态 uidemo2：K1-状态-已写入` / `W1-line-1` / `W1-line-2` ✅ |
| 清除语义 | status/widget 传 `undefined` → 结束运行时两行消失、只剩标题 ✅ |
| 停引擎清空落点 | 停止引擎后「标题」行消失（`cancelAll()` 的可观测半边）✅ |
| 面板徽章口径 | 修后显示「扩展命令 ×2」✅ |
| 「未答时点停止引擎」 | ⚠️ **真机不可达**：对话框是根导航模态 + 全屏 barrier，未答完时够不到「停止引擎」；release 无 run-as 也不能从外部杀引擎 → 如实记为不可验证（单测兜底） |

### 交付与闸门

- v1.1.3（115）双 flavor：`dart analyze` 零问题；同签名 `450abf95…10b556` 覆盖安装；`releases/pipoc|pipog-v1.1.3-arm64-release.apk`。
- 设备收尾：删除夹具登记与 `/sdcard/pipocket-ext/`、重启引擎回到「未配置扩展」；`screen_off_timeout`/自动旋转复位。

## phase-80（2026-09-28 00:5x–01:3x，平板端）三件剩余项收尾：A4 计数刷新 / O10 装包回显 / O2·D5 bash 可用 node（v1.1.4）

> 继续清 acceptance 未闭环清单里**能在平板验**的三项，全部真机闭环。

### A4：装包后 `packages` 计数不刷新 —— 根因坐实并修复

- 真机复现：`pi install pipocket-pkg-probe`（本地包）→ CLI 回 `Installed`（退出码 0），
  但设置页 `packages（npm/git 包）` 行**仍写「0 项」**。
- 判据设计：**不离开页面**看一次 → 切 Tab（触发 phase-76 的 `activeTab → _reload`）再回来看 →
  **立刻变「1 项」**，同时 `pi list` 也列出该包 → 结论是「**CLI 跑完不重读设置**」，与键无关。
  源码侧佐证：pi 的 `package-manager.js:636/645/662` 走 `settingsManager.setPackages(...)`，
  写的正是 App 读的 `settings.json.packages`。
- 修法：`settings_page.dart` 的 `_runCli` 跑完补 `await _reload()`。
- 复验（同一页面内）：`pi remove` → 行 0 项；`pi install` → 行 1 项；`pi list` → `No packages installed.`（清理后）。

### O10：装包对话框输入法污染防护

- `_cliInstall()` 在真正执行 CLI 前新增「确认安装目标」对话框，把**最终 target 原样回显**
  （`将对 pi 执行：install <target>`）再执行。真机复验：对话框与回显文案正确，
  确认后正常走 `pi install`。

### O2 / D5：bash 工具里没有 `node` —— 实施 + 真机判据

- 前置查实（解包 `pi.tgz` 读源码，不再"想当然"）：bash 工具是
  `spawn(shell, ['-c', cmd], {env: {...process.env, PATH}})`（`utils/shell.js` `getShellEnv`
  + `tools/bash.js`），**`bash -c` 是非交互 shell → 会 source `$BASH_ENV`**；
  且 `getShellEnv` 直接透传 `process.env`，所以引擎 env 注入即可，不改 pi 一行。
- 实现（`engine_service.dart`）：启动时写 `<support>/bash_env.sh`，env 注入 `BASH_ENV` +
  `PIPOCKET_NODE_BIN=<nativeLibraryDir>/libnode.so`；脚本用 **shell 函数**转发（`node() { "$PIPOCKET_NODE_BIN" "$@"; }`），
  **不做 PATH 垫片脚本**——App 私有目录文件会被 SELinux 拒 exec（ISSUE-048 教训）；也不用 `exec`（否则同会话第二次调用就换掉了 shell）。
- 真机判据：模型在 bash 工具里跑 `node -v` → **`v26.4.0`**（修复前 `node: command not found`）✅
- 如实记录的边界：仅 bash（含嵌套）生效；`sh -c node …`／Python `subprocess` 直接 execve 仍找不到；
  `npm`/`npx` 仍不可用（O8 未做）；`which node` 会说找不到（函数不在 PATH）。

### 交付与收尾

- v1.1.4（116）双 flavor：`dart analyze` 零问题、`run-logic-tests` 18/18、`check-engine-libs` 22 ELF；
  同签名 `450abf95…10b556` 覆盖安装；`releases/pipoc|pipog-v1.1.4-arm64-release.apk`。
- 设备收尾：卸载探针包（`pi list` → `No packages installed.`）、删除探针目录与 D5 测试会话、
  `screen_off_timeout`/自动旋转复位；设备回到「1 条真实会话 + 引擎运行中」。
- ⚠️ 过程记录：本轮一次误编辑把 `engine_service.dart` 的文档注释与下一行方法签名并成了一行
  （注释吞掉签名）→ analyze 报 161 个错、两个 flavor 构建全失败；已定位修复并复验
  （`dart analyze` 零问题后才继续构建）。

## phase-81（2026-09-28 12:08–14:41，手机端）phase-77~80 共享改动手机侧复验 + D8 更正 + 旋转丢回执修复（v1.1.5）

> **起因**：手机上次验收停在 **phase-76（v1.1.1/113）**；phase-77~80 全部在平板，改的是共享代码
> `app/lib/**`（`git diff a4a3e68..HEAD -- app/lib`：8 文件 / +181 −25），**手机一处都没验过**——
> 其中 A3（bash 里 node）、A4（packages 计数）、A5（装包回显）、A6（扩展状态上屏）是行为级修复，
> 最该在手机重验（phone-recon 盘点 `_scratch/ph_pending.md` §A 逐条列出）。
> 本轮把手机补上：装 v1.1.4/116 → 逐项真机复验 → 修掉抓到的手机档缺陷 → **交付 v1.1.5 (117)**。
> 设备 = OPPO PMA110（`3B1647011PA00000`，Android 16 / ColorOS，1440×3168 @640dpi = **360×792dp**）。
> 取证：`_scratch/ph_report.md`（T-A 真机报告，逐项证据路径）+ `_scratch/ph/`（268 个截图/XML/log 片段）。

### 做法

1. **先装后验**：`install -r` 装 v1.1.4/116（不动用户数据）→ 逐项真机复验；发现手机档缺陷后
   按「最小改动 + bump 1.1.5/117 + 双 flavor 重打 + 同签名覆盖 + 重验该项」闭环。
2. **零 token 优先**：D8 用逐屏 `uiautomator dump` 枚举模型表（不调模型）；M5 用扩展夹具 `/uidemo2`
   （pi 侧执行，不进模型）；M6/M7 用本地探针包走 `pi install/remove/list`；M1~M4/M10/M11 全靠
   UI dump + 截图 + `logcat`。**模型调用只给行为级判据**：M8 1 次；另 2 次都是连通性自检
   （A7 主动自检 1 次 + 一次盲坐标导航误触，见「缺陷 2~4」）→ 本轮合计 **3 次** flash 级调用（≤4 预算）。
3. **判据可复核**：几何类判据一律用「可见节点 bounds ↔ 当前显示尺寸（`dumpsys window displays` 的 `cur=`）」
   比对，禁止用 `wm size`（不随旋转）；每项留 `phNN_*.png/.xml/.txt`，原始命令与脚本在 `_scratch/ph/ph_*.py`。
4. **存疑不润色**：凡无证据的写「未验证/不可验证」（见 `_scratch/ph_report.md` §7 与本文「残余待办」）。

### 装机与基线

- 装包前双 flavor 均 **1.1.1 (113)**、引擎未运行、`screen_off_timeout=1800000`、自动旋转开启、
  用户会话 **4 条**、凭证 `已配置 1 家`（opencode-go）。
- `adb install -r` 装 v1.1.4 / 116（**Success**）→ 数据保留：4 条会话标题/条数逐字一致
  （`ph06_post_install_sessions_v114.png/.xml`）；因 §缺陷修复再打 v1.1.5 / 117 覆盖安装。
- **全程未 `uninstall` / 未 `pm clear` / 未清任何 App 数据**；两个 flavor 113 → 116 → 117 都是 `install -r`。
- 引擎自动恢复：装包后首次启动 8s 拉起；13:25 显式 `am force-stop` → 重开 **t+3s** 恢复
  （`ph46_engine_after_autorecover.png/.xml`）→ **手机端 2/2 次都恢复**，
  未复现 `docs/progress.md:1351-1352` 记录的平板「装包后首启未自动恢复（1/3）」。
- 如实标注：装包后凭证行是控制台复查（仍 `已配置 1 家`），**截图沿用装包前的 `ph05_pre_pipoc_providers_row.png`**，
  不是 post-install 复拍（为保持「引擎未运行」的收尾态，收尾时未再启动 App 拍这一行）。

### 逐项真机结果（矩阵）

| 项 | 结果 | 判据与证据（`_scratch/ph/`） |
|---|---|---|
| 前置：初始态记录 | **PASS** | `ph01_pre_pipoc_v111.png/.xml`、`ph02`…`ph05`（机型/分辨率/已装版本/会话/凭证各一次） |
| 装包：双 flavor `install -r` + versionCode | **PASS** | v1.1.4/116 → 最终 v1.1.5/117（`dumpsys package`），会话与凭证保留；见上「装机与基线」 |
| **M1** 竖/横顶栏：长模型名 chip 内省略、思考 chip 与按钮不重叠 | **PASS** | 43 字符名 `opencode-go · deepseek-v4-flash-vision-exp`：竖屏 chip 在上限 240dp 内省略成 `…deepseek-v4-flash-vis…`，与思考 chip 间距 **28px=7.0dp**；横屏 chip 收 863px、间距同为 7.0dp，与按钮同行不重叠（`ph11/ph12_portrait\|landscape_m1.*`） |
| **M2** ISSUE-064 T2：「更多」菜单锚定按钮（非窗口右缘），竖/横各一次 | **PASS** | 菜单包围盒右缘 − 按钮右缘 = **0px**（竖/横都是 0.0dp）；菜单右缘 − 窗口右缘 = −56px（竖）/ −64px（横），与旧实现 −32px 明显不同（`ph13/ph14_portrait\|landscape_menu.*`） |
| **M3** ISSUE-064 T5：输入文本后旋转内容保留 | **PASS（文本口径）** | 键入 `M3-KEEP-12345` → 竖→横→竖 三次回读**严格相等**（`ph19/ph20/ph21_m3_*`）；**带附件 chip 的变体未做**（见「未验证」） |
| **M4** 引擎页长文案按钮不 overflow + 全程 logcat | **PASS（几何+logcat）** | 竖屏 360dp（`LayoutBuilder maxWidth<560` → narrow）按钮整行堆叠：`连通性自检` 1192px，`停止引擎`/`强制重启` 各 580px 同行；横屏 792dp 三按钮同行 x=[1973,2340]/[2372,2672]/[2704,3004]，最右 3004 < 3168 且两两不交叠；logcat grep `overflowed\|RenderFlex\|OVERFLOW` **命中 0 条**——收尾复查那次的 **9635 行**有文件内记录（`ph99_logcat_overflow_final.txt`）；「M4 当次 12028 行」只见于 `ph_report` §3.1 正文，证据文件 `ph56_logcat_overflow.txt` **只写「无命中」、未记行数**（如实标注，T-D 已指出）。T-D 独立复查 buffer 13650 行、命中 0（见文末「独立验证（T-D）」） |
| **M5** phase-79 扩展上屏（ISSUE-065），零 token | **PASS** | 推 `fixtures/uidemo2.ts`（sha256 与本地逐字符一致 `60592c21…58dea7`）→ `--extension` 登记 → 强制重启 → 引擎页 `扩展 ×1 / 扩展命令 ×2` → 聊天 `/uidemo2`（**零模型调用**）→ 引擎卡实拍逐行命中 `标题：TITLE-MARKER-7788` / `状态 uidemo2：K1-状态-已写入` / `W1-line-1` / `W1-line-2`（`ph31_m5_landscape_card_evidence.png`）。⚠️ **档位写准**：该实拍是**横屏 792dp**；**竖屏 360dp 同卡未单独实拍**（夹具文案太短，省略号字面触发未取证——`ph_report` §7 自记）。`set_editor_text` 命中 `EDITOR-MARKER-8899`（`ph32_m5_editor_marker.xml`）；notify info/warn/error 三色实拍（`ph33_m5_notify_07/09/12.png`） |
| **M6** phase-80 A4（ISSUE-066）：装包后 packages 行**不离开页面**刷新 | **PASS** | 目标 `./probe/pipocket-pkg-probe`：确认后**第 1 次轮询（≤2s）**行变 `1 项`，全程没离开设置页（`ph37_m6_after_install.*`）；`pi remove ./probe/pipocket-pkg-probe` → 回 `0 项`（`ph44_cli_remove.*`、`ph45_m6_packages_back_to_zero.*`）；`pi list` → `No packages installed.` |
| **M7** phase-80 O10（ISSUE-066）：装包确认框 360dp 下文案完整、target 原样回显、可取消 | **PASS** | 标题 `确认安装目标`、正文 `将对 pi 执行：\n\ninstall ./probe/pipocket-pkg-probe` **与输入逐字符相等**（脚本比对 True）；`取消`/`确认安装` 完整可见；点取消后 packages 行仍 `0 项`、CLI 面板无执行痕迹（`ph35_m7_confirm_dialog.*`、`ph36_m7_after_cancel.png`） |
| **M8** phase-80 O2/D5：模型在 bash 工具跑 `node -v` → v26.4.0 | **PASS** | **1 次模型调用**（flash 级 `opencode-go/deepseek-v4-flash`）。工具卡原始输出逐行：`v26.4.0` / `SEP` / `v26.4.0` / `SEP` / `DONE` —— **同一 bash 会话内连续两次 `node -v` 都成功**（`bash_env.sh` 刻意不用 `exec` 的设计成立，平板没验过的边界）；`which node` 无输出属**预期**（函数不在 PATH）（`ph48_m8_prompt_typed.png`、`ph49_m8_result.png/.xml`） |
| **M9** D8：枚举 picker、kimi-k2.6 是否在列、能切回则切回 | **PASS（结论与 ISSUE-063 记载相反）** | 逐屏 dump 14 屏（`ph09b_d8_picker_screen01..14.xml` + `ph09b_d8_picker_screens.txt`）：单屏 7 行、去重 **32 项且全部 `opencode-go/*`**，`kimi-k2.6` 是**第 13 行（第 3 屏）**；已**实际选中切回**：chip 变 `opencode-go · kimi-k2.6`、占位文案 `引擎已就绪：kimi-k2.6 · off`（`ph09c_d8_picker_kimi_visible.png`、`ph09d_d8_after_switch_kimi.png/.xml`） |
| **M10** 全页体检（竖+横）：聊天/会话/引擎/设置/供应商/工作区 + `/` 命令条 | **PASS** | 把所有可见节点 bounds 与**当前显示尺寸**（旋转后 3168×1440）比对：**16 个页面档位全部「越界=0」**（竖 8 + 横 8，`ph76_m10_audit.txt` 12 行 + `ph79_m10b_audit.txt` 4 行）；`/` 命令条实拍无裁切（`ph71_m10_portrait\|landscape_slashbar.*`） |
| **M11** PiPoG 深色抽查 | **PASS（结构/主题口径）** | 竖横两档 0 越界；顶栏结构/chips 行/底部导航/设置分组与 PiPoC 同构、深色配色正确。**边界**：手机 PiPoG **引擎资产未安装**（引擎页 `引擎未就绪（先安装资产）`、`电池白名单 未加入`）→ 「引擎运行中」完整态**未验证**（`ph90`…`ph94`） |
| A1）picker **分屏滚到底**并汇总总行数 | **PASS** | 单屏恰 7 行（第 3/4/5 屏因上下各露半行为 8 行），14 屏扫描去重 **32 行**，**全部**落在 `opencode-go/*` 命名空间（`gpt-6-luna`、`space-bunny-free` 也在其中）。**与旧的「2 个设备侧追加的模型」口径不矛盾**：T-D 解包 `pi.tgz` 独立复核内置目录**恰好 30 项**且**不含**这两个 id ⇒ 32 = 30 项内置 + 2 项**设备侧追加**（推断为 `pihome/models.json`，与 `_scratch/ph_pending.md` §H-4 一致），只是这 2 项仍挂在同一个 `opencode-go/` provider 命名空间下 |
| A2）实际选中 kimi-k2.6 并留证 | **PASS** | 见 M9 |
| A3）`ph01/ph07/ph08` 固化进报告且不删 | **PASS** | 三件仍在 `_scratch/ph/`，未被收尾删除 |
| A4）M8 同会话**连续两次** `node -v` + `which node` 记「预期失败」 | **PASS** | 见 M8 |
| A5）A7：`engine.lastSelfTestSec` 落盘/读侧自洽性 | **PASS（并抓到 1 个真机缺陷，已修）** | 写侧 `engine_page.dart:249-261` **仅成功才落盘**（正确）；读侧 `:491-498` 把回执拼进引擎页 hero 副标题且**手机可见**。真机：一次真实自检后立刻显示 `上次自检 1.8s ✓`（`ph51`），`am force-stop` 重开后仍在（`ph52`）→ 持久化读侧成立；**但旋转即丢**（见「缺陷 1」，已修并复验） |
| A6）M6 前后观察引擎是否自动拉起 | **PASS** | `pi install` 期间 `pidof pi` 不变（CLI 是独立进程）；`am force-stop` → 重开 t+3s 拉起（`ph46`） |

### 缺陷 1：【真机缺陷，已修】旋转后引擎页「上次自检」回执丢失，转回不恢复 → ISSUE-067

- **症状**：引擎页 hero 副标题竖屏显示 `… · 电池白名单 ✓ · 上次自检 1.8s ✓` → **旋转到横屏就消失**、
  **转回竖屏也不恢复**，只有 `am force-stop` 重启 App 才回来。
- **确定性复现 4 步**：`force-stop` 重开 → 回执**在**（`ph80_fixcheck_portrait_before.png`）
  → `settings put system user_rotation 1` → **丢**（`ph54_m4_landscape_engine.*`、`ph57_a7_rotate_hero.xml`）
  → 转回竖屏 → **仍不在** → 再 `force-stop` 重开 → **又在**（`ph58_a7_receipt_fresh_process.png`）。
- **根因**（`app/lib/ui/engine_page.dart`）：`attach()`（:95）调 `_loadReceipt()`，而 `_loadReceipt()`（:127-135）
  **只**给全局 `ValueNotifier engineSelfTestReceipt` 赋值；`selfTestText` 的唯一赋值点在监听回调
  `_onReceipt()`（:110-113）。手机旋转 `360×792 ↔ 792×360` 跨 `PiDensity` 重建引擎页 → **新 VM** 重新
  `attach()` → 赋的是**与全局 notifier 完全相同的字符串**；Flutter 的 `ValueNotifier`
  **赋同一个值不会通知** → `_onReceipt` 不触发 → 新 VM 的 `selfTestText` 恒为 `null`。
- **修复（最小改动，4 行）**：`_loadReceipt()` 里赋值后补一次本 VM 同步 `_onReceipt();`（现 `:127-138`）。
- **复验（v1.1.5/117）**：`ph80` → `ph81_fixcheck_landscape.png` → `ph82_fixcheck_portrait_after.png/.xml`，
  三档（竖→横→竖）全部 `回执可见=True`，脚本判定 `VERDICT: PASS（跨旋转保留）`。
- **归属**：ISSUE-064 家族「跨密度重建丢状态」的同类回归（phase-77 只修了 ChatPage 的 State 搬移）。
  独立 issue：`issues/ISSUE-067.md`。

### 缺陷 2~4：非缺陷但需留档

- **【文案误导，未修】引擎未运行时聊天空态仍写「引擎已就绪」**：PiPoG（引擎未运行/未装资产）聊天页
  同时出现顶部横幅 `引擎未运行 · 点击前往引擎页启动` 与空态文案 `引擎已就绪：…`（`ph90_..._topbar.png`）。
  根因：`chat_page.dart:1240-1244` 的空态文案与横幅走两个不同条件（横幅看 `_svc.isRunning`，空态文案不判运行态）。
  它是**本轮之前就存在的通用文案问题**（非手机专有），修改超出「手机专有缺陷最小改动」范围 → 记入残余待办。
- **【非缺陷，pi CLI 语义】`pi remove <裸包名>` 报 `No matching package`**：`pi install ./probe/pipocket-pkg-probe`
  成功、行 `1 项`；随后 `pi remove pipocket-pkg-probe` → `[stderr] No matching package`。原始证据 `pi list`
  （`ph44_cli_list.png/.xml`）显示 pi 把包登记为**规范化路径**
  （`../../../../../../storage/emulated/0/pi agent/workspace/probe/pipocket-pkg-probe`），裸名匹配不上 →
  同一条 target 串立刻成功。**App 侧无缺陷**；但设置页「移除」输入框 hint 是「已安装包名」
  （`settings_page.dart:458-462`），与 pi 实际键口径不一致 → 记入残余待办。
- **【原「来源不明 2.0s」方向已定性（推断）】** 12:31（`ph15`）与 12:49（`ph25`）引擎页副标题均无「上次自检」，
  13:26（`ph46`）出现 `· 上次自检 2.0s ✓`。归因结论：**不是其它成员操作设备，也不是第三处写入点**——
  ① phone-recon 全程未运行 adb，Lead 在 phone-runner 认领 task-1 后只执行过只读命令（`adb devices`/
  `dumpsys package`/`pidof pi`），无 UI 交互；② release 包写 `engine.lastSelfTestSec` 的**可达**路径只有
  `engine_page.dart:256-261`（引擎页 `confirmSelfTest` → 确认框 → `runSelfTest`，仅成功才落盘），
  `chat_page.dart:586` 那处被 `if (kDebugMode)` 包住、release 不可达，且手机没有 pane 版按钮
  （`engine_page.dart:1132` 是宽屏 pane）；③ 时间线自洽——写入必在 12:54–13:25（12:31/12:49 无值、
  13:25 `force-stop` 后新进程读到已落盘值），而这段时间正是用「盲坐标点击」在聊天/设置间导航的阶段
  （`ph_m5_chat_side.py`/`ph_m6.py` 无自检记录），**最可能是导航误触**（自检需两击：按钮 + 确认框「确认」）。
  **影响面**：至多 1 次额外 flash 级调用，本轮模型调用总计 **3 次**（M8 + 主动自检 + 该次误触），仍在 ≤4 预算内；
  **不影响任何验收结论**。三份带时间戳 XML（`ph15`/`ph25`/`ph46`）保留备查。
  **证据强度（T-D 复核后补记）**：两条代码依据（release 只有一个可达落盘点；debug 入口被 `kDebugMode` 门控）
  已由 T-D 独立核过 ⇒「写入必然来自一次真实自检」成立；但「**是导航误触**」与「**其它成员未操作设备**」
  仍是**推断、不是直接证据**（T-D 声明它只知道自己 15:00 之后才用 adb，无法独立证实他人未操作）。
  该分歧只影响「本轮模型调用算 2 次还是 3 次」的口径。

### D8 更正（ISSUE-063:87-88 的原判作废）

- **结论**：`opencode-go/kimi-k2.6` **就在** `get_available_models` 返回的列表里，并且可以从 picker 正常选中切回。
  ISSUE-063:87-88 记载的「不在当前列表里，无法从 picker 切回」**是可见性假象**：picker 是
  `showModalBottomSheet + ListView`（`chat_page.dart:468-529`），手机竖屏**单屏只显示 7 行**，
  而 `kimi-k2.6` 按目录序是**第 13 行**（第 3 屏）——上一轮没滚到底就下了结论。
- **数据**：逐屏 14 屏 dump 去重 **32 项，provider 计数 `{'opencode-go': 32}`**；其中 30 项是 pi 0.87.1
  内置目录（**T-D 解包 `pi.tgz` 独立复核：内置恰 30 项，且不含下面这两个 id**），另 2 项
  （`gpt-6-luna`、`space-bunny-free`）在资产里不存在 → **高置信推断**为设备 `pihome/models.json`
  的自定义模型（见 `_scratch/ph_pending.md` §H-4）——**仍是推断，未确证**（诊断包不列自定义模型 id）。
  T-D 另做一次全量重枚举，32 项与 T-A 清单 `Compare-Object` **差异为空**（见文末「独立验证（T-D）」）。
- **手段（零 token）**：逐屏 `uiautomator dump`（`ph09b_d8_picker_screen01..14.xml`）+ 诊断包输入侧快照
  （`ph18_diagnostics_pipoc.txt`：`auth.json` 只列供应商 id = `opencode-go`，与「列表全是 opencode-go/*」互证）。
- **局限（如实）**：release 无 `run-as`，**拿不到 `get_available_models` 的原始 JSON 报文**；
  UI 逐屏 dump 是该 RPC 返回项的忠实投影（代码路径 `chat_page.dart:468-529`），诊断包**不含**
  `models-store.json`、也不列自定义模型 id。复检方法：打开 picker 后逐屏 dump 收集（`_scratch/ph/ph_d8b.py`）。
- ISSUE-063 的遗留段已按此改写（保留原记载 + 标注更正），见 `issues/ISSUE-063.md`。

### 交付与闸门

- **版本**：`app/pubspec.yaml` → `1.1.5+117`；`app/lib/main.dart:196` `_version = 'v1.1.5'`。
- **构建口径（必须钉 JDK 22）**：`$env:JAVA_HOME='C:\Program Files\Java\jdk-22'` 后再
  `flutter build apk --release --flavor pipoc|pipog --target-platform android-arm64`。
  ⚠️ 首次两个 flavor 都失败，真正原因是 **PATH 上的 Oracle JDK 27** 打断 Gradle 的
  `jlink`/`JdkImageTransform`（横幅只给了一段 AGP 提示）——与 `docs/progress.md:592-594 / 700-704`、
  `README.md:108` 记录的老坑同源。
- **产物**：`releases/pipoc-v1.1.5-arm64-release.apk`（70,355,989 B，sha256
  `F799C745115DF89CC59FED619F3BDE6BB114FC3F45491C4D7EACAC2BBD6A1A49`）/
  `releases/pipog-v1.1.5-arm64-release.apk`（70,343,989 B，sha256
  `85656A858A75D511381A9F070979ADE5E31C2F38DC454A996D90B1AD8AF481EA`）；
  `apksigner verify --print-certs` 双 flavor 证书 SHA-256 `450abf95…10b556`，
  与 v1.1.4 / v1.1.1 **完全一致**（同签名覆盖安装成立）；`adb install -r` 双 flavor → Success、117/1.1.5。
- **闸门三项（原始输出）**：`dart analyze` → `No issues found!`（`ph60_dart_analyze.txt`）；
  `pwsh tools\run-logic-tests.ps1` → **18/18 全部通过**（`ph62_logic_tests.txt`）；
  `dart run tools\check-engine-libs.dart` → 扫描 22 个 ELF 全部通过（`ph63_engine_libs.txt`）。
- **代码改动（3 文件 +6/−2，交给 Lead 提交）**：`app/lib/main.dart`（`_version` v1.1.4→v1.1.5）、
  `app/lib/ui/engine_page.dart`（`_loadReceipt` 补 `_onReceipt()`，修缺陷 1）、`app/pubspec.yaml`（1.1.5+117）。
  全部落在授权写盘范围内，**未**碰 `docs/`、`issues/`、`README*`，未 `git add/commit`。

### 过程如实记录（踩过的坑，供后续复用）

1. **软键盘盖住底部 Tab**：竖屏发完消息后 IME 仍弹着，`input tap (180,2990)` 落在键盘上 → 页面没切。
   收键盘要**先确认 `dumpsys input_method` 里 `InputShown=true` 再按 BACK**，否则 BACK 会把 App 切到后台；
   M5 最终改用**横屏左侧 rail**（x=272）切页，完全绕开 IME。
2. **`adb shell input text` 会吞 shell 元字符**：`node -v; echo SEP` 里的 `;` 全丢（`adb shell` 把 argv 拼成一条命令）→
   自己给每个 token 加单引号；且 `input text` **无法注入中文**，所以 M8 的 prompt 改成纯 ASCII 并逐字回读校验后才发送。
3. **`uiautomator dump` 的读取竞态**：`dump` 后立刻 `cat` 会读到上一次的内容 → 天生「设备不旋转」的误判。
   修法：先 `rm -f` 再 `dump`，等 1.2s 再 `cat`；朝向判断最终改读 `dumpsys window displays` 的 `cur=WxH`。
4. **`wm size` 不随旋转变化**（始终报物理 1440×3168），拿它当屏宽会得到 13 个假的「越界」节点 → 必须用 `cur=`。
5. **Flutter 模态弹窗期间 `uiautomator` 只报弹窗子树** → M5 的引擎卡证据只能靠**截图**（`ph31`），XML 拿不到；
   「点取消」必须按 bounds 直点（弹窗按钮文案在 `content-desc` 而非 `text`，`clickable` 在祖先节点上）。
6. **日志/面板位置**：设置页 CLI 输出面板在三个按钮**下方**，跑完必须往下搓一点才进视口，否则误判「CLI 没输出」。
7. **构建必须先钉 `JAVA_HOME`**（见「交付与闸门」脚注）。
8. **收尾声明与实测不符（T-D 交接时抓到，本轮唯一一条 FAIL 级发现，低危、已闭环）**：
   收尾表原写「`/sdcard` 临时文件已删」，但交接时设备上仍有 **3 个副本**（`_ph.png` / `phui.xml` /
   `tmpdump.xml`，mtime **14:40**，晚于清理步骤）。T-D 用 sha256 确认三者都是**已 pull 证据的逐字节副本**
   （无信息损失），已代为清除。这条如实记在下面的收尾表里，不删。

### 设备收尾状态（逐条）

| 项 | 初始 | 收尾 | 证据/命令 |
|---|---|---|---|
| `screen_off_timeout` | 1800000 | **1800000**（全程未改，收尾显式回写一次） | `settings get system screen_off_timeout` |
| 自动旋转 | `accelerometer_rotation=0`（开启） | **0**（还原为开启）· `user_rotation=0`（竖屏） | `settings get system …` |
| 引擎 | 未运行 | **未运行**（`pidof pi` 空） | 引擎页「停止引擎」→ `am force-stop` 两个 App |
| PiPoC / PiPoG 版本 | 1.1.1 (113) | **1.1.5 (117)**（本轮升级交付） | `dumpsys package` |
| 用户会话 | 4 条 | **4 条**（逐字一致，含 `PLUTO-4217` / `$0.11` / `09-26` 两条） | 只删了本轮 `今天 13:43` 的自检会话与 M8 会话（按「标题+时间戳」联合定位，未误删用户 09-26 同名会话）：`ph95`（删前 6 条）→ `ph96`（删后 4 条） |
| opencode-go 凭证 | 已配置 1 家 | **未改动**（所有供应商页交互只读） | `ph05_pre_pipoc_providers_row.*` |
| 夹具登记 / 推入目录 | 无 | **已删**：设置页 `uidemo2.ts` 行连同按钮移除（残留节点 0，`ph97_ext_removed.*`）；`/sdcard/pi agent/ext/` 与 `…/workspace/probe/` 已删，工作区回到原有 3 个文件 | `ls -la '/sdcard/pi agent'` 等 |
| 探针包 | 未安装 | **未安装**（`pi list` → `No packages installed.`），用 `pi remove` 卸载，**未用 `pm uninstall`** | `ph44`/`ph45` |
| `/sdcard` 临时文件、诊断包目录 | 无 | ⚠️ **声明与实测不符（T-D 抓到，已闭环）**：本轮清理删过一批（含 `/sdcard/Android/data/com.pipocket.pipoc/files/diagnostics/`，内容已 pull 到 `ph18`），但**收尾后又落下 3 个副本**：`_ph.png` / `phui.xml` / `tmpdump.xml`（mtime **14:40**，晚于清理步骤）。T-D 用 sha256 证明三者都是**已 pull 证据的逐字节副本**（= `ph98_final_device_state.png/.xml`、`ph51/ph52/ph53/ph82_*.xml`）⇒ 删除无信息损失，**已由 T-D 清理**（唯一一条 FAIL，低危、已闭环） | T-D 交接实测 + sha256（`_scratch/ph_verify.md` §5.5 D1） |
| 最终实拍 | — | `ph98_final_device_state.png/.xml` | — |

**一处不可还原的残留（如实记录）**：为验证 A7 做了一次真实自检，App 的 SharedPreferences 写入
`engine.lastSelfTestSec = 1.8`；它**没有 UI 可以清除**，清它需 `pm clear`（本轮明令禁止，
会丢用户会话与凭证）→ 收尾后引擎页 hero 副标题会长期多出这一行。
影响：**纯展示信息**，不改变功能、不产生费用、不需网络 → 属**可接受的展示残留，不是缺陷**。

### 已知文档漂移（未修）

> 来源：phone-recon 盘点 `_scratch/ph_pending.md` §F 共 16 条。本轮**已顺手修正**（可直接核实的低风险项）：
> F1（INDEX 仍把「值导入包别名 shim」列为 ISSUE-056 余项——实际已随 phase-61 assetVersion 5 进资产）、
> F2（INDEX 写 ISSUE-061「stall 未复现」与 phase-77 复现矛盾）、F3（图片附件实测已于 phase-78 关闭，
> 手机侧待验）、F5/F6/F7（INDEX 里 ISSUE-012/017/022 的过期状态）、F9（acceptance「面板文案半不实」
> 已于 phase-77 修复）、F10（O11 措辞）、F11（APK↔HEAD 对账行已标明实际时点）、F12（供应商 37→38 家）、
> F13（install.md 旧产物名/serial）、F14（app/README 构建命令缺 `--flavor`）、F16（README 对 ui-spec
> 的「已锁定」措辞）。**未修 2 条如下**：

- **F4**：`issues/INDEX.md:46` + `:105-111` 仍写「ISSUE-024 待用户真 key 回归 / 在用户换到 `moonshotai-cn`
  恢复对话后即可一并执行」——手机当前凭证集合只有 `opencode-go`（已配置 1 家，`ph05`），
  历史上是否曾有 `moonshotai-cn`/`deepseek` 凭证**无记录**（`ph_pending.md` §G1 = NEEDS-CONFIRMATION）
  → **不改写，不下结论**，等凭证状态确认后再动。
- **F15**：`README.md:51-64` 的 mermaid 仍画「内嵌桥接（node，绑 127.0.0.1）+ UI ↔ WS/REST 127.0.0.1」，
  与 B1 架构不符（App 是直接以 stdio JSONL 与 `pi --mode rpc` 子进程通信；`README.md:68`「远程桥接已移除」、
  `app/README.md:10`「JSONL 桥接」）→ 需要按现行架构重画，**不在本轮「版本/包名/产物名追平」范围内**。
- 另记一条**方法学缺口**：`docs/acceptance.md:57` 的「已交付 APK 与 HEAD 一致性」对账停在 2026-09-23
  （assetVersion 3），**v1.1.0~v1.1.5 五轮都没有重做「APK ↔ HEAD mtime」对账**；本轮只做了
  `apksigner` 验签 + `install -r` 版本确认 + sha256 落库，未做 phase-48 那套 mtime 反查。

### 残余待办（落到持久文档，不只留 `_scratch/`）

1. **引擎未运行时聊天空态仍写「引擎已就绪」**（`chat_page.dart:1240-1244`）——通用文案问题（非手机专有），
   建议开 issue 而非顺手改（phase-81 未修）。
2. **设置页「移除」输入框 hint「已安装包名」与 pi 实际登记的路径键不一致**（`settings_page.dart:458-462`；
   `pi remove <裸包名>` 报 `No matching package`）→ 建议改为「已安装包路径（见 `pi list`）」。
3. **M3 附件 chip 旋转变体未做**：需补一次「SAF 选文件 → 附件 chip 存在 → 旋转 → chip 与文本都保留」。
4. **PiPoG 手机端引擎资产未安装** → PiPoG 的「引擎运行中」完整态**未验证**（会改变设备状态，需用户同意）。
5. **手机端 compact（立即压缩上下文）从未验证**——ISSUE-061 在手机侧的唯一空白；成本 1 次模型调用，
   且可能在 provider stall 下空等 6 分钟（phase-77 在平板复现过），建议排最后。
6. **一处不可还原残留 `engine.lastSelfTestSec=1.8`**（清它需 `pm clear`，本轮禁止）→ 展示性残留，不是缺陷。
7. 另有 4 条**无证据/未验证**项（不在本轮必做范围）：A7「失败自检不落盘」的正向验证（手机侧只做了读侧）、
   M5「窄屏省略号字面出现」（夹具文案太短，不触发省略）、`get_available_models` 原始 JSON 报文
   （release 无 run-as）、ISSUE-028 相机/相册附件余项（任务书未要求）。详见 `_scratch/ph_report.md` §7。
8. 手机 **UI 无处显示 App 自身版本号**（`main.dart:193-196` 的版本位只在 rail 渲染；「关于」卡只写
   `pi 0.87.1 · node 26.4.0`）→ 版本核对只能走 `adb dumpsys package`，这也是「手机停在 v1.1.1」只能在 PC 上
   发现的原因 → 建议登记为 issue（`ph_pending.md` §B-B11）。

### 独立验证（T-D）

- **判定：可交付（PASS）· 0 项 blocker**；报告全文 `_scratch/ph_verify.md`（289 行）。T-D 模型调用 **0 次**
  （预算 ≤2），未 `pm clear` / 未 `uninstall` / 未动 `_scratch/ph/**`（收尾仍 268 文件）。
- **独立复现（不采信 T-A 数值，全部自己重跑/重开文件）**：① ISSUE-067 三档实机复现（竖→横→竖回执均在）
  并做**反证**——点开「展开完整日志」后旋转一圈，VM 字段 `logExpanded` 复位 ⇒ 引擎页确实跨密度重建，
  回执留存只能来自新增的 `_onReceipt()`；② 三项闸门用独立进程重跑，exit 0；③ **设备上实际安装的 base.apk
  与仓库产物 sha256 逐字节相同**（比只比产物更强一步）；④ M2=0px / M6 0→1→0 / M10 16 档 0 越界 /
  M1/M4/M7 几何逐字复现；⑤ D8 全量重枚举 32 项与 T-A 清单 `Compare-Object` **差异为空**。
- **3 条发现与处置**：① **`/sdcard` 残留（唯一 FAIL，低危）** → sha256 证明是已 pull 证据的逐字节副本，
  已清除（见收尾表与「过程如实记录」#8）；② D2「32 与 30+2 口径相反」→ 已按「30 项内置 + 2 项设备侧追加、
  同一 provider 命名空间」改正（A1 行 / D8 段）；③ D3「手机 360dp」措辞越界 → 已改为「横屏 792dp 实拍、
  竖屏 360dp 同卡未单独实拍」（M5 行 / `ISSUE-065.md` / `acceptance.md` §2 / `INDEX.md`）。
- **T-D 未重跑（如实）**：未点击切回 `kimi-k2.6`（只核 `ph09d` 字节，避免动用户当前模型）；未重跑 M8 的
  `node -v`（只核 `ph49` 字节，省一次计费调用）；「2.0s 是导航误触」**仍是推断**（只独立核实了两条代码依据）；
  装包后引擎自动拉起 2/2 仅旁证。另：release 下聊天「更多」菜单实际 **5 项**（第 6 项 debug 自检被
  `kDebugMode` 门控），`_scratch/ph_pending.md:50` 的「六项菜单（含删除）」转述不准——该清单未进交付文档，不影响结论。

## phase-82（2026-09-28 16:47–17:24）手机侧 ≤30min 待办真机取证 + 独立验证（v1.1.5/117，OPPO PMA110）

> 命令 lane：`phone-runner`（唯一 adb 所有者，27.5 min）+ 独立验证 `phone-verify`（5.8 min，0 模型调用）。
> 证据 `_scratch/ph2/**`（66 文件）、`_scratch/ph2v/**`（50 文件）；报告 `_scratch/ph2_report.md` / `_scratch/ph2_verify.md`。
> 本轮**未改任何代码/文档**（`git status` 干净），交付物仍是 v1.1.5/117。

| 项 | 结果 | 关键原始值 |
|---|---|---|
| P1 设置快照（B13/G1/G7） | **PASS（独立复跑逐字一致）** | `enabledModels` 行显示`默认`（=空/键缺失）⇒ B13 与 D8 无关；`默认供应商/模型`=`deepseek/deepseek-v4-flash`（=出厂值）⇒ G7「被人改过」被否定；`供应商目录（38 家）…已配置 1 家`、目录页`已配置（1）`仅 `OpenCode Go` ⇒ G1=1 家=opencode-go |
| P2 横屏 + 软键盘 inset（ISSUE-036） | **PASS（独立复跑逐位一致 + 像素级复核）** | 输入框 `[624,369][2928,529]`，IME 顶边 `InsetsSource type=ime frame=[0,577][3168,1440]` ⇒ 底边 ≤ 顶边，余量 **48px=12dp**；像素扫 x=300/1600/2900 键盘底色首现 y=577、553–576 为 App 背景 ⇒ 无白/黑条；logcat 13551 行 `overflowed\|RenderFlex` **0 命中** |
| P4 图片附件模型描述（O5/ISSUE-028） | **PASS（强证据）** | 探针图 `PLUTO-9173`+`PiPocket O5 probe`，设备侧 sha256 `ceecd0c5…a7ebec`；模型回复两条独立节点逐字命中；**`PiPocket O5 probe` 仅存在于像素**（文件名/输入文本/全仓 grep 0 命中）⇒ 排除文件名污染 |
| P3 工作区 `/sdcard/Documents` | SKIPPED（预算） | 工作区全程未改（独立复证） |
| P5 手机 compact / P6 离线错误行 | SKIPPED（预算/风险） | 未断网、未克隆会话（由 phase-83 补做） |
| I1 误增凭证事件 | **已还原 + 已披露** | runner 未先 dump 就点固定坐标 → 误存 `moonshotai-cn` 凭证（toast 原文 + 徽章变已配置）→ 经 App 删除流程还原；还原后目录页 XML 与事故前 **sha256 相同**（`DD64BE74…031F9`）；`opencode-go` 卡片全程零写操作。残余：`auth.json` 不可读（release 无 run-as），只在 UI 节点树层面证实。详见 `ph2_report.md` §I1 |
| I2 默认 chip 模型被网关下架 | 🆕 **新发现（未修，ISSUE-068）** | `opencode-go/kimi-k2.6` → `410 ModelDeprecated: Use kimi-k2.7-code instead`（$0.00，不计费）；空会话首条消息即失败。**根因**：随包资产内置表 `defaultModelPerProvider['opencode-go']='kimi-k2.6'`（`dist/core/model-resolver.js:10,40`）过期。**替代模型存在**：`kimi-k2.7-code` 在同一目录（30 项）且手机 picker 第 3 屏可见可选（`_scratch/ph/ph09b_d8_picker_screens.txt` screen 3）⇒ **不是「无可用替代」** |

- 模型调用口径：**尝试 2 次、计费成功 1 次、花费 `<$0.01`**（统计条显示 `$0.00` 为显示精度；`session_stats.dart:140-141` 可证 cost>0）。两次切 chip 均零 token。
- 设备收尾（独立实测）：`cur=1440x3168`、`user_rotation=0`、`accelerometer_rotation=0`、`pidof pi` 空、工作区/凭证未改、会话 **4 条**（自建 2 条测试会话已删）、`/sdcard` 我方残留全无、双 flavor 1.1.5/117。
- 过程坑（新）：`uiautomator` 属性含双引号时只匹配双引号的解析器会静默丢节点；IME 窗口 frame（y=160）≠ 键盘顶边（y=577）；软键盘弹起时 Flutter 语义节点大幅减少（不是 UI 崩）；`input text` 必须先 tap 聚焦。

## phase-83（2026-09-28 21:28–23:02）手机剩余项设备取证 + 独立验证（D1–D7 / B9 / B10，v1.1.5/117，OPPO PMA110）

> 命令 lane：`phone-runner`（唯一 adb 所有者，≈93 min，含一次外部中断后按 Lead 指令续做）+ 独立验证 `phone-verify`
> （**B1 文件审计 + B2 设备零 token 复跑均已完成**，B2 设备占用 23:09:57→23:21:41、0 模型调用）。
> 证据 `_scratch/ph3/**`（205 文件）、`_scratch/ph3v/**`；报告 `_scratch/ph3_report.md` / `_scratch/ph3_verify.md`。
> 本轮**未改任何代码/文档**，交付物仍 v1.1.5/117（其后手机侧 B11 版本位上屏落在 v1.1.6/118，见下）。
> 凭证基线 = **用户自配 3 家**（`opencode-go` / `moonshotai-cn` / `deepseek`，21:26 前后配置，非异常）。

| 项 | 结果 | 关键原始值 |
|---|---|---|
| D1 工作区 `/sdcard/Documents` + 切回 | **PASS** | 模型 bash `pwd` 字面 `/storage/emulated/0/Documents`、`ls -a` 列全 Documents；`/pwd` 零费用；切回双证（`/pwd` + 会话页分组头）；1 次调用 `$0.00` |
| D2(a) 离线错误卡 | **PASS** | 原文 `网络连接失败或超时\n检查网络、代理（httpProxy）与空闲超时（httpIdleTimeoutMs）。\n查看网络设置 →`；`airplane_mode_on=1` + ping `Network is unreachable` |
| D2(b) 自检失败上屏 | **PASS** | 失败前 `上次自检 1.8s ✓` → 失败后 `自检失败：请求失败。` |
| D2(c) 诊断包 | **脱敏 PASS / 错误行 FAIL** | 8 类错误串全 0 命中，包内日志末条仍 `21:35:49 引擎启动`；`sk-`/`Bearer` 0 命中，65 个长 token 全为 UUID ⇒ **RPC 层 `success:false` 不落盘**（口径待拍板，`ISSUE-073` 第一部分） |
| D2(d) 失败不覆盖 `上次自检`（A7 写侧） | **PASS** | 恢复网络 + 冷启后 hero 仍 `上次自检 1.8s ✓` |
| D3 手机 compact（opencode-go） | **STALL（ISSUE-061 复现）** | 先克隆 275 条用户会话 → 确认 22:11:57 → **12m46s 无回执**、`上下文 —`、`$0.11→$0.14`（≈$0.03）；克隆已删，**用户原会话逐字未变** |
| D4 B12 装包后自动恢复 | **PASS（证据强度弱）** | 同版本 `install -r`（sha256 `F799C745…1A49`）→ 冷启 **t+2s** 引擎自动恢复（pid 32456）；会话 4 条/凭证 3 家保留。⚠️ `_scratch/ph3/**` **无 `adb install` 原始输出**（`Success` 原文无捕获）；`lastUpdateTime 14:09:04→22:27:27` 由 Lead 两条独立手工读数补证（21:26:09 → 23:03:45） |
| D5 附件 chip 旋转变体 | **PASS** | `ph3-note.txt · 60 B`；竖 `[56,1256][766,1376]` → 横 `[448,201][1158,321]` → 回竖，chip 与草稿文本全程在（未发送） |
| D6 窄屏 360dp 省略号 | **PASS** | 截图可见四行单行 `…` 收尾、无溢出（`_scratch/ph3/d6_34_engine_card.png`）；logcat 13024 行 overflow 0 命中 |
| D7 `defaultProjectTrust` 副标题 | **PASS（快照）** | sub 原文 `仅全局生效；单目录信任开关在引擎页工作目录卡片`（**不含**「RPC 模式下 ask 等价 never」 ⇒ G5 的「补一句」仍未做） |
| **B9 跨供应商 compact 对照** | **STALL（同症状）** | `deepseek · deepseek-v4-pro`，确认 22:50:34 → **6m50s 无回执**、`$0.11→$0.28`（≈$0.17）⇒ **两个供应商都 stall 且都先扣费**，原「stall 在 provider 侧」的归因不成立，**App/引擎侧 compact 链路待查**；⚠️ 只证「6–13 分钟内无回执」，未证最终是否完成 |
| **B10 `moonshotai-cn` 回归** | **PASS** | chip `moonshotai-cn · kimi-k2.6` → 回复 `OK`、无 401/410、`$0.00 · 3 条` ⇒ **410 是 opencode-go 网关侧下架该 id，不是模型被弃用** |
| **B11 App 版本位上屏**（phone-code 交接） | **PASS** | v1.1.6/118：`dumpsys` `versionCode=118`/`versionName=1.1.6`（`lastUpdateTime=23:07:52`）；设置页「关于」卡字面 `… · PiPocket v1.1.6 (118) · pi 0.87.1 · node 26.4.0（内嵌）`，不裁切不溢出；三处源码同步（`pubspec.yaml` / `app_version.dart` / `main.dart`）无漂移。该改动**已在 v1.1.7/119 合并** |

- 调用口径：**触发模型动作 6 次**（2 次失败不计费），**花费 ≈$0.20**（D3 ≈$0.03 + B9 ≈$0.17）。
- **B12 机制（第二个数据点，取决于装前引擎意图）**：装前「**停止**」→ 冷启 **30s 内不自动恢复**（**正确行为**，停止意图被持久化）；装前「**运行**」→ **t+0.9s 自动恢复**（v1.1.5 phone-runner 为 t+2s）。⇒ 手机侧「装包后自动恢复」成立；与 phase-77 平板「1/3 未恢复」的差异**来自装前意图，不是平台回归**；B12 判定基线须写明「装前意图」（`_scratch/ph3c_report.md` §9）。
- **收尾核对表全绿**（rotation 0 / 屏幕竖屏 / 网络恢复 / 引擎停止 / 工作区回原路径 / 扩展登记清零 / 测试会话与克隆全删 / 用户原会话逐字未变 / `/sdcard` 清理），且**独立验证 B2 已闭合 3 处原 artifact 缺口**（`_scratch/ph3_verify.md` §9 + `_scratch/ph3v/b2_final_state.txt`，23:21:13 实测）：`accelerometer_rotation`=**0**（无需还原）、`/sdcard/ph2ui.xml`=**`No such file`**（runner 的「已删」成立）、凭证收尾快照=**`已配置 3 家`**。B2 另确认：118/1.1.6、`lastUpdateTime=23:07:52`、关于卡字面、overflow 0（10903 行）、会话 4 条、工作区原路径 + 引擎页 `4 个会话在此目录`、扩展 `0 项`/`扩展 ×0`、`/storage/emulated/0/pi agent/` 仅 `workspace`、`pidof pi` 空。
- ⚠️ **4 项证据质量问题（B2 无法闭合，非功能问题）**：① `tap_log.txt` 时间戳整体漂移（+3 → +27 min，与 artifact mtime 矛盾）⇒ 只能作「tap 前 dump」纪律证据，时间线一律引用 artifact mtime；② D4 的 `adb install Success` **原文无捕获**；③ 两处证据文件命名与内容不符（`d2_04/05_error_card*` 无错误卡；`d5_11_cleared` chip 仍在）；④ `extensions` 重复登记**不去重**的代码根因（`settings_manager.dart:151-157` 只 trim/去空，`engine_service.dart:247-251` 逐条拼 `--extension`）。
- 过程如实记录：取证途中**误开了「电话」App**（连续 BACK 在键盘已收起时退出 App，随后点击落到桌面图标），已确认 **`mCallState=0` 未拨号**并 HOME 退出。
- 过程坑（新）：语义 bounds 可信、肉眼估坐标不可信（像素测量与语义完全一致）；判定「哪个会话处于打开态」要**采样行背景像素**（高亮 `rgb(233,233,232)` vs 普通 `rgb(250,249,245)`）；竖屏软键盘会盖住底部 Tab 且此时 tap Tab 会点到键盘（切页前先查 `mInputShown`）。
- 关联：`ISSUE-068`（410 网关下架，O13）、`ISSUE-069`（横屏 rail 被 IME 覆盖，O14）、`ISSUE-061`（D3/B9）、`ISSUE-034`/`ISSUE-073`（D2(c)）、`ISSUE-028`（D5）、`ISSUE-029`（D1）。

## phase-84（2026-09-28 15:5x–23:4x，平板侧）ISSUE-067 判别面被证伪并重定位 + F1/F2 修复与真机复验（v1.1.5 → v1.1.6/118）

> **范围**：只做平板（Xiaomi Pad 7S Pro `25053RP5CC` / serial `02888C1205441540`，854×1280dp 竖=`tablet`、1280×854dp 横=`wide`）。
> 手机侧由另一会话负责（phase-82/83），本轮平板会话**零命令**触及手机 `3B1647011PA00000`。
> **基线**：`pipocket` HEAD `db71e79`（phase-81，v1.1.5/117）；起手平板为 **v1.1.4/116**、引擎未运行、竖屏。
> **本轮发布版本**：**v1.1.7 / 119**（消除此前「两个 118」，见文末待办 6）。
> **写入纪律**：本轮平板会话**未改 `pipocket/**` 任何被跟踪文件**；代码改动由 tb-fix 在授权写盘范围内完成（F1/F2a/F2b/F2c/F2d），文档由本段统一落盘。

### 起因

上一轮（phase-81）只连了手机，留下两个平板空白：① `issues/ISSUE-067.md:70-72` 写「平板侧未复验……代码路径相同，但**不要当成平板已验**」；
② 失败路径（ISSUE-064 T10 家族）未重测。本轮先装 v1.1.5 复验平板，**结果把「问题前提」推翻了**：
平板旋转 `tablet↔wide` 确实跨 PiDensity（`app/lib/layout_breakpoints.dart:14-19`），但两档产出的 widget 树**结构完全相同**，
`_EnginePageState` **根本不重建** ⇒「三档回执都在」是**平凡通过**，不构成对 phase-81 补丁的判别；真正的新 VM 是 wide 右列 `EnginePane`。

### 做法与纪律

1. **先装后验、零/低 token 优先**：`install -r --user 0` 装 v1.1.5（不动用户数据）→ 逐项真机复验；模型调用只给行为级判据
   （第一轮自检 2 次；第二轮 task-6 自检 2 次、task-7 2 次、task-10 1 次、task-12 1 次、task-15 0 次计费、task-8 0 次）。
2. **判据可复核**：几何类判据一律「可见节点 bounds ↔ `dumpsys window displays` 的 `cur=`」比对，禁用 `wm size`（不随旋转）；
   文字类判据一律引 `content-desc` / `text` 原文，不用目测截图。
3. **静态与真机交叉**：tb-static 给代码级判别面，tb-dev/tb-runner 在真机上验证/证伪，Lead 逐行复核源码（`main.dart:135-172`、`panes.dart:37`）。
4. **存疑不润色**：无证据的一律写「未验证/不可判定」（见文末）。

### 逐项结果矩阵

| 项 | 结果 | 判据与证据 |
|---|---|---|
| R1 初始态（116/1.1.4、1 条会话、「已配置 1 家」） | **PASS** | `_scratch/tb81/evidence/R1_initial_state.txt`、`r1_*.xml/png` |
| R2 `install -r --user 0` 双 flavor → **117/1.1.5**，数据保留 | **PASS** | `R2_install_versions.txt`、`r2_sessions_portrait.xml`、`r2_settings_providers_portrait.xml`（rail 版本位变 `v1.1.5`） |
| R3 引擎：`pidof pi`=7506，PPID=App 主进程，`isForeground=true` | **PASS** | `R3_engine_running.txt` |
| R4 旋转三档回执（竖/横/转回） | **PASS（非判别性，见下节）** | `r4_engine_portrait_v115.*`、`r4_engine_wide_v115.*`、`r4_engine_portrait_after_return.*`；三档 hero 原文均含 `上次自检 2.8s ✓` |
| R4b 自检失败态 + 旋转 | **FAIL（新缺陷 F1）** | `r4b_selfcheck_result_portrait.xml` → `r4b_failstate_wide.xml`（失败文案被旧成功串覆盖） |
| R5 日志卡展开态跨旋转（第一轮） | **不可判定**（横屏按钮滚出视口，两假设观测等价） | `r5_logcard_*`、`r5b_*`；**已在 task-5/A 重做并判 PASS** |
| R6 四栏并置 + rail 版本 `v1.1.5` + logcat 0 overflow | **PASS** | `r6_chat_wide_v115.xml`（rail [52,2059] `v1.1.5`）；`R6_logcat_overflow_scan.txt` **334,894 行 / 0 命中** |
| R7 收尾：旋转/超时还原、引擎停回未运行、临时文件清理、未删会话 | **PASS** | `R7_final_state.txt`（`pidof pi` 空、`user_rotation=0`、`screen_off_timeout=300000`） |
| A) R5 修正探针：日志卡展开态跨旋转 | **PASS（保留）** | 按钮 `content-desc` 是唯一可靠判据：竖 `收起日志` → 横屏滚动入视口后仍 `收起日志` → 转回竖屏仍 `收起日志`（`evidence2/A_r5_logcard_rotation.md`；`a7/a8/a9/a11/a12_*.xml`）。旁证：页面滚动位置一并保留（转回竖屏卡片 y 起点 973 而非 1835） |
| B) ISSUE-036 横屏底部 inset | **PASS** | 横屏 composer 上移 **1028px**（1896→868），IME 顶边 y=990 > footer 955（横）/1909（竖），净空 35px；白/黑条逐行像素扫描 **0/0**（`evidence2/B_issue036_landscape_inset.md`、`b1/b2/b3/b5_*.xml`）。**px→dp 值为像素边缘检测推断** |
| C) ISSUE-056 三钩子 | **注册 PASS（真机回执）**；**触发见 task-12：真机 PASS** | C-1 静态 PASS（`types.d.ts:531/621/650` + `on()` 重载 `:992/1000/1005`）；C-2 真机 PASS（`T6_diagnostics_after_fail.txt:125` 原文 `hooksdemo: 注册=OK（三个钩子全部注册成功） \| 已触发=[（无）]`，21:45:09）——零 token 那轮一个都没触发，与构造性分析一致 |
| K1 凭证核对 | **PASS：3 家** | `evidence2/K1_providers.md` + `k2_picker_p1.xml`（三家 on-device id 字面）：`{opencode-go, deepseek, moonshotai-cn}` |
| task-6 构建 v1.1.6 + 安装 + F1/F2 真机复验 | **PASS** | `evidence2/TASK6_REPORT.md`（构建 4m07s；sha256 `9C47BBB8…D530`；安装 Success；F1 三档一致；F2a 上屏 raw） |
| task-6 成功态自检跨旋转（补第一轮遗留） | **PASS** | `f18/f19/f20_*`：竖/横/转回三档均 `上次自检 1.9s ✓`（`1.9s ≠ 旧值 2.8s`） |
| task-6 平板 rail / 关于卡版本（v1.1.6） | **PASS** | rail `v1.1.6`（`f0_launch_v116.xml`）；关于卡 `PiPocket v1.1.6 (118) · pi 0.87.1 · node 26.4.0`（`h2_settings_about.xml`） |
| task-7 K2 **ISSUE-024 moonshotai-cn 真 key 回归** | **PASS** | chip `moonshotai-cn · kimi-k2.6`，发 `Reply with only OK` → 助手回复 **`OK`**，8.5s，`$0.00 · 3 条`，**无 401 / 无错误气泡**（`evidence2/TASK7_REPORT.md` K2、`k2_*.xml/png`） |
| task-7 K3 ISSUE-061 跨供应商对照 | **不可判定（未构成有效对照）** | App 主动短路 `会话太小，无需压缩（未调用模型）` ⇒ 未发任何 provider 请求（`TASK7_REPORT.md` K3）；超时已还原为默认 5 分钟。**后续重测（task-16 / task-20，大会话）见下表两行：abort ×3、仍「不可判定」** |
| task-7 K4 会话清理（用户已批准） | **PASS** | 删前 5 条 → 删后 **1 条（仅用户会话 `say a few phrases…` 13 条/$0.04）**；实际删 4 条 = 2 条自检会话 + K2/K3 各 1 条测试会话。⚠️ 任务书提到的「1 条空会话」在删前列表**并不存在**（如实登记，未删任何清单外会话） |
| task-8 D-A ISSUE-031/041 崩溃自愈（debug 验证包 `run-as kill`） | **PASS** | 连杀 3 次：`已自愈 1 次` → `2 次` → `引擎异常（已自愈 3 次）`（上限 honored）；SIGKILL 记为 `异常退出 code=-9`；手动停止后 **25s 内未自动重启**（`_userStopped` 守卫）（`evidence3/TASK8_REPORT.md` §1） |
| task-8 D-B ISSUE-032 marker 变体 | **PASS** | marker 改 `assetVersion:1` → 冷启动出条 `引擎资产已过期：设备 assetVersion 5 与内嵌版本不一致…`、按钮变 `重装引擎资产`；**已还原**（`TASK8_REPORT.md` §2） |
| task-8 D-C ISSUE-058 修 2「运行态资产过期提示条」 | **未复现（FAIL，新缺口）** | 引擎运行中把 marker 降为 1 → 回前台对账后提示条 **hits=0**；根因见代码（`engine_service.dart:98-104` 只在初始化算一次；`engine_setup.dart:112-121` + `engine_service.dart:234/597` 使「运行中」与「过期条」无法共存）→ 登记 **ISSUE-073** 第二部分 |
| task-10 **出厂默认模型功能性探针（F5）** | **PASS：无功能影响（仅显示不一致）** | 设置行仍 `deepseek/deepseek-v4-flash`；**新建会话 chip = `deepseek · deepseek-v4-pro`**，发 `Reply with only OK` → **`OK`**，8.5s，**无任何错误卡/气泡**；设置值未动（`evidence3/TASK10_REPORT.md`）→ 登记 **ISSUE-074** |
| task-12 **ISSUE-056 三钩子真实触发** | **PASS** | 真实回合（1 次调用，`OK` 8.4s）后诊断包 `h2_diagnostics2.txt:L136` 原文：`hooksdemo: 注册=OK（三个钩子全部注册成功） \| 已触发=[context_with_system, turn_end, agent_before_settle]` ⇒ **三钩子全部真机命中**（`evidence3/TASK12_REPORT.md`） |
| task-15 **F2d 真机复验（含 F2d 的验证包）** | **PASS** | 实装包与构建产物 sha256 逐字节相同（`CE7629F6…A084`，70,357,225 B）；断网自检 hero 原文 `自检失败：网络不可达或超时 → 检查网络；若用了自定义 Base URL，确认其可访问。（原始错误：Connection error.）`；聊天页气泡未回归（`evidence4/TASK15_REPORT.md` V2/V3） |
| task-17 统一发布（bump 1.1.7+119 + 双 flavor） | **PASS** | `app/pubspec.yaml:19` = `1.1.7+119`、`app/lib/app_version.dart` = `v1.1.7`/`119`；产物 `releases/pipoc-v1.1.7-arm64-release.apk`（70,357,213 B，sha256 `794983A1…D02E60`）/ `pipog-…`（70,345,473 B，`ECFC976D…DED2FB`）（`evidence5/apk_hash.txt`、`badging.txt`、`certs.txt`） |
| task-19 **平板装 v1.1.7 全量复验** | **PASS** | 安装 `Success`（2.57s，119/1.1.7，会话与 3 家凭证保留）；rail `v1.1.7` + 关于卡 `PiPocket v1.1.7 (119) · pi 0.87.1 · node 26.4.0`；**三合一**：断网自检 hero 竖/横/转回**逐字一致** `自检失败：网络不可达或超时 → …（原始错误：Connection error.）`（F1+F2a+F2d），联网成功后三档 `上次自检 5.6s ✓`（新值≠旧 1.9s）；四栏并置 + `logcat` **216,266 行 / 0 命中**；收尾 `screen_off_timeout=300000`、引擎未运行（`evidence5/TASK19_REPORT.md`）。**顺带复现 F3 在 v1.1.7 仍存在**（同屏统计条旧 `1.9s ✓` vs 引擎面板 `5.6s ✓`） |
| task-16 ISSUE-061 大会话重测 | **部分：abort ×2（非 stall、非成功）** | bash filler 灌到 **9%**（≈23k 量级，token 数未实测）→ 压缩两次均在 **3–5 秒内被客户端中止**（`已中止` / `请求失败。` / `原始错误：Request was aborted`；+5.2s / +3.2s；$0.05→$0.06）⇒ **既非 stall 也非成功**（`evidence5/TASK16_REPORT.md` B-3） |
| task-20 K3 干净重试（清场） | **abort 第 3 次复现；仍「不可判定」** | 无残留对话框、选 `opencode-go/deepseek-v4-flash` → tap 后 **+3.6s** hero `请求失败。 / 原始错误：terminated` + `已中止 / 请求失败。 / 原始错误：Request was aborted`；`logcat -t 600`（602 行）**无 App 侧错误行**、诊断包 152 行**无 compact/abort 行** ⇒ 客户端中止、日志层无痕 ⇒ **ISSUE-061 跨供应商对照维持「不可判定」**；唯一手段 Phase-4 诊断版 APK（phase-74 已撤销）**Lead 未批准，挂起**（`evidence5/K3_RETRY_AND_BC_REPORT.md` ①） |
| task-20 (b) 会话行点击复核 | **FAIL（确认缺陷）→ ISSUE-075** | 引擎运行中（`pidof pi=16866`）+ 草稿会话为当前（具备切换条件）时点用户会话行（`1163,572`，命中行节点 `[245,492][2081,657]`）：+1/+2/+3s 三次 dump **字节数完全相同（8426）**、仍停在列表、**无 snackbar** ⇒ 确认缺陷（第一轮「引擎没运行」归因作废）（`evidence5/K3_RETRY_AND_BC_REPORT.md` (b)、`b_click_1..3.xml`） |
| task-20 (c) picker 全量重枚举 | **更正：37 项（非 11 项）** | 逐屏滚到底（`c_picker_scan_0..4.xml`）去重 **37 项** = `deepseek` 2 + `moonshotai-cn` 4 + `opencode-go` 31 ⇒ **选择器无过滤/截断**；先前「11 项」是**没滚到底**的取证偏差（与 phase-81 D8 同款），**不立 issue**。**新观察（保留不确定）**：`opencode-go/deepseek-v4.1-flash` **不在 37 项中**，但同轮会话 chip 显示 `opencode-go · deepseek-v4.1-flash` ⇒ App **能持有/显示 picker 已不提供的 id**（ISSUE-068 同族嫌疑）；「目录里是否仍有它」**不能由 picker 反推** → `[未验证]`（`K3_RETRY_AND_BC_REPORT.md` (c)） |

### 前提被证伪 + 判别面重定位（本轮最重要的方法学结论）

tb-static 逐行证明（`_scratch/tb81/static/static-issue067.md`，Lead 已亲自复核 `main.dart:135-172` 与 `panes.dart:37`）：

- **跨密度成立**：`layout_breakpoints.dart:14-19` → 854×1280=`tablet`、1280×854=`wide`；
- **重建不成立**：`main.dart:157-164`（tablet）与 `:165-172`（wide）产出的树**结构完全相同**
  （`Row[PiRail(version:), Expanded(IndexedStack)]`）；`pages` 在 switch **之前**构造（`:135-142`），
  slot0 是同一 `const EnginePage()`（`:136`）且无 key ⇒ Flutter 3.47.5 `Widget.canUpdate`（`framework.dart:382-384`）命中
  ⇒ **Element 原地复用，`_EnginePageState`（`ui/engine_page.dart:318`）与 `vm`（`:319`）不重建**；
- ⇒ ISSUE-067 的原症状（重建新 VM → 同值不通知 → 回执丢）在**平板引擎页**不可复现；
  手机上成立是因为 `phone`(`Column`)↔`phoneLandscape`(`Row`) 换了根类型（`main.dart:145-156`）；
- ⇒ 平板旋转里**唯一新建的引擎 VM** 是 wide 右列 `EnginePane`（`ui/engine_page.dart:980-981`，挂载 `ui/panes.dart:37`）。
  它才是判别面：首次进 wide 时全局 notifier 已持同一字符串 `上次自检 2.8s ✓`（同值不通知），面板却仍显示
  ⇒ **phase-81 补丁在平板上确实生效**（Lead 用 `evidence/r6_chat_wide_v115.xml` 独立核实面板区 x≥2498 含该串与按钮 `连通性自检（上次自检 2.8s ✓）`）。
- **R5 真机反证（task-5/A）**：展开日志卡后旋转一圈，按钮仍为 `收起日志` ⇒ 与「`_EnginePageState` 未重建」一致。
- **补偿说明（如实）**：`:136` 那行补丁无独有字符串，无法从二进制直接证明在包内；
  **D4（设备实装 apk ≡ 仓库产物逐字节相同）+ 面板行为**构成行为级证明。

### v1.1.6 构建安装与 F1/F2a 真机 PASS

- **构建**（私有副本 `F:\workspace\tb81-build`，`GRADLE_USER_HOME=F:\workspace\.gradle-home-tb`，`JAVA_HOME=…jdk-22`）：
  4 分 07 秒（Gradle `assemblePipocRelease` 245.0s）；产物 70,356,957 B，sha256 `9C47BBB8…D530`；
  `aapt2` = `com.pipocket.pipoc` / **118 / 1.1.6**；证书 `450abf95…10b556`（`evidence2/T6_build_log.txt`、`T6_apk_hash.txt`）。
- **安装**：`install -r --user 0` → `Success`（2.65s）；`versionCode=118`；凭证 3 家保留、会话未删。
- **F1 复验（核心）= PASS**：断网（`svc wifi disable`）制造失败 → 竖屏 `自检失败：请求失败。（原始错误：Connection error.）`
  → 转横（`f10_wide_after_fail.xml`）**仍在** → 转回竖（`f11_portrait_after_fail_back.xml`）**仍在，未回退**；
  旧成功串 `上次自检 2.8s ✓` 全程未复现。**F2a PASS**：`（原始错误：Connection error.）` 上屏（上一轮完全拿不到的根因原文）。
- **成功态跨旋转**：`svc wifi enable` 后三档均 `上次自检 1.9s ✓`（`f18/f19/f20_*`）。
- **F2b 真机不可验证（如实）**：设备 3 家凭证齐全，构造缺 key 需删用户凭证（禁止操作）⇒ 未构造；由单测替代。

### 本轮新发现与 issue 登记（全部已落盘）

| # | 一句话 | 状态 | issue |
|---|---|---|---|
| **F1** | 失败自检被 SP 旧成功回执覆盖（真机复现，跨端同源） | ✅ 已修 + 平板真机复验 PASS | `ISSUE-070` |
| **F2a** | 自检回执 `split('\n').first` 丢 `原始错误：<raw>` | ✅ 已修 + 真机 PASS | `ISSUE-070` |
| **F2b** | `No API key for …`（小写 k）大小写敏感漏匹配 | ✅ 已修（单测）；**真机不可验证** | `ISSUE-071` |
| **F2c** | `410/模型已下架` 落兜底 | ✅ 已修（单测）；**真机未命中** | `ISSUE-071` |
| **F2d** | 网络类错误 hero 与聊天页气泡文案不一致 | ✅ 已修 + **task-15 真机 PASS** | `ISSUE-071` |
| **F3** | 聊天页统计条是独立 SP 读方（失败显旧 ✓；成功后也不刷新） | ⚠️ **未修**（文件归手机侧） | `ISSUE-072` |
| **F4** | ISSUE-034「错误行落盘」实测未达成（引擎日志只记 start/exit） | ⚠️ **待拍板**（改口径 or 扩展日志） | `ISSUE-073` 第一部分 |
| **D-C** | ISSUE-058 修 2「运行态资产过期提示条」构造不出 | ⚠️ **未复现**（有代码级根因） | `ISSUE-073` 第二部分 |
| **F5** | 出厂默认模型 `deepseek/deepseek-v4-flash` 不在目录中 | ✅ **已定性：无功能影响、仅显示不一致**（建议改默认值/回显） | `ISSUE-074` |
| **F6** | 引擎运行中单击会话行**无反应且无任何提示**（静默 no-op） | ⚠️ **未修**（v1.1.6/118 与 v1.1.7/119 均复现） | `ISSUE-075` |
| **F7** | picker 37 项中**没有** `opencode-go/deepseek-v4.1-flash`，但会话 chip 显示它在用 | 🔍 **未定性**（ISSUE-068 同族嫌疑；目录侧 `[未验证]`，**不立 issue**） | （观察） |

**第一轮 F2 失败根因**：设备端**仍未定位**（诊断包该时间点一行都没有，`evidence/D1_selftest_failure_rootcause.txt`；
logcat 定向 grep **0 / 333,860 行**）。高置信推断（**不是结论**）：当时 `defaultProvider=deepseek` 而无该 provider 凭证，
pi 报 `No API key for …`（小写 k），而修前 `friendlyError` 只认大写 `'API Key'` → 落兜底；F2a 之前 raw 又被
`split('\n').first` 丢掉，所以设备上永远捞不到（形状与 F2b 完全吻合，但无原文行可因果绑定）。

### 环境坑（值得进 README/记忆）

1. **私有副本构建必须补 `.dart_tool` + `pubspec.lock`**：任务书的 robocopy 配方 `/XD .dart_tool` 会让副本缺
   `package_config.json` → 被迫 `pub get`，而本机代理失效（下条）→ 构建 EXIT=69
   （`Resolving dependencies... Got socket error trying to find package flutter_lints at https://pub.dev.`）。
2. **本机 `HTTP_PROXY/HTTPS_PROXY=http://127.0.0.1:7897` 已失效**（「目标计算机积极拒绝」），`pub.dev` 不可达；
   解法 = 移植 `.dart_tool`/`pubspec.lock` + `PUB_HOSTED_URL=https://pub.flutter-io.cn`（镜像 HTTP 200）+ 清代理 + **`--no-pub`**。
   另一会话（B11）的等效解法是 `flutter pub get --offline` + `--no-pub`（`_scratch/ph3c_report.md:57-58`）。
3. **`wm user-rotation free` 与 `accelerometer_rotation=0` 不能共存**：先 `free` 再 `settings put … accelerometer_rotation 0`
   会立刻回到 `lock 0`。**平板旋转一律用 `wm user-rotation lock 1/0`**；小米平板上 `settings put system user_rotation 1` **无效**。
4. **`input swipe` 落在日志卡片内部只会滚日志列表自身**（可见行 5→7→8），页面不动；要滚页面必须落在卡片**上方**区域。
5. **`uiautomator dump` 进行中发出的 `input tap` 会被吞掉**：K3 的「点压缩 3 次无响应、对话框停留 227s+」由此造成，
   一度被误判成 stall；改「先 tap → 等 1s → 再 dump」后一次成功（`evidence2/TASK7_REPORT.md` K3-3）。
6. **`mIsInputViewShown=true` 在键盘已收起时仍为 true**（滞后标志），以 `mInputShown` 为准。
7. **构建必须先钉 `JAVA_HOME=C:\Program Files\Java\jdk-22`**：PATH 上的 Oracle JDK 27 会打断 Gradle `jlink`（与 phase-81 同源老坑）。
8. **MIUI 拦 ADB 新包安装**：`INSTALL_FAILED_USER_RESTRICTED` 的真因是 MIUI 安全中心确认框（约 5s 无人点即自动取消）；
   解法 = 后台跑 `adb install` + 前台轮询点「继续安装」。
9. **debug 新包与 release 共存需覆盖 4 个 manifest placeholder**（`fileproviderAuthority` / `termuxPermission` /
   `termuxRunAction` / `termuxInstallAction`），否则撞 `INSTALL_FAILED_DUPLICATE_PERMISSION`
   （flavor 里是硬编码字面量，不随 `applicationIdSuffix` 变）；实测 `buildTypes.debug.manifestPlaceholders` **会覆盖** flavor 同名项。
10. **长等待前必须先把 `screen_off_timeout` 调长并保持亮屏（真机协议教训）**：本轮与 task-16 都被
    **设备真的休眠**坑过——`screen_off_timeout=300000`（5 分钟）下多次长等待后屏幕真的睡了
    （`mWakefulness=Asleep`、`mCurrentFocus=com.android.systemui`、dump 无节点、`uiautomator dump` 报 `could not get idle state`）
    ⇒ **tap 全部落空、在飞请求被 `terminated`**。处置：`input keyevent 224` + `wm dismiss-keyguard` 唤醒，
    并把 `screen_off_timeout` **临时提到 1800000**；**收尾必须还原 300000**（task-16 / task-20 均已还原）。
    ⚠️ 因此「等 compact / 等结算」这类长等待的失败，**必须先排除休眠干扰**再判定。
    **口径更新（2026-09-29 task-22 复核，`_scratch/tb81/evidence5/SLEEP_HYPOTHESIS_REVIEW.md`）**：假设判定为 **部分成立** ——
    **三次 compact abort（3.2–5.2s 内被中止）的「休眠成因」已被证伪**（abort 时 timeout 均为 30 分钟、都落在"醒着"签名上、
    覆盖 abort 的 14s logcat 里电源/唤醒关键字 0 命中、唯一 `kill` 行归小米 `com.xiaomi.aicr` 且晚于 abort 3.0s）；
    **仅 ① 那次 `terminated`（在飞请求 >5 分钟、跨过 5 分钟息屏点）仍「高度可疑、未验证」**；
    反例：① 中屏睡了 157 秒却无 abort（当时无在飞请求）⇒ 休眠不是充分条件。

### 跨会话边界与事实（必须一起看，否则会误判）

- **「两个 118」**：主树 `releases/pipoc-v1.1.6-arm64-release.apk`（手机侧构建，21:46:54，70,357,093 B，
  sha256 `b25076a7…38e281`，`_scratch/ph3c_report.md:60-71`）、平板侧私有副本 118（70,356,957 B，`9C47BBB8…D530`）
  与含 F2d 的验证包 118（70,357,225 B，`CE7629F6…A084`）**同号不同内容、同签名可互相覆盖**
  ⇒ 本轮统一发布为 **1.1.7+119** 消除。
- 手机会话产出：`issues/ISSUE-068.md`（`opencode-go/kimi-k2.6` 已下架 → 410）、`issues/ISSUE-069.md`（手机横屏键盘遮挡 rail，待拍板）、
  `app/lib/app_version.dart`（手机档唯一版本可见位；本平板段落盘时其值为 `v1.1.7`/`119`）。
- **合并态闸门**：Lead 独立复跑 `dart analyze` exit 0、`run-logic-tests.ps1` **19/19** exit 0（`_scratch/tb81/backlog.md:14`）。

### 未验证与已知漂移（如实）

- `[未验证]` **手机侧失败态覆盖路径未复测**（ISSUE-070）；F2b 真机路径未构造；F2c 真机未命中；F2d-2 `unknown model` 无真机样本（task-10/task-15 均确认该场景不报错）。
- `[未验证]` **ISSUE-061 compact「跨供应商对照」维持「不可判定」**：task-7 K3 因 App 主动短路（会话太小）未构成有效对照；
  task-16 与 task-20 两轮共 **3 次 abort**（3–5 秒内被客户端中止，**既非 stall 也非成功**），logcat/诊断包**均无痕迹**
  ⇒ **不得**写成「stall 已解决」或「已对照完成」；进一步定性需 Phase-4 诊断版 APK（**未批准，挂起**）。
  **休眠假设已复核（task-22，判定「部分成立」）**：三次 compact abort 的休眠成因**被证伪**；仅 ① 那次 `terminated`（在飞请求 >5 分钟）
  仍**「高度可疑、未验证」**；反例：屏睡 157 秒且无在飞请求 ⇒ 无 abort（休眠非充分条件）。
- `[未验证]` **`opencode-go/deepseek-v4.1-flash` 是否仍在资产目录里**：picker 37 项中**没有**它，但会话 chip **显示它正在用**
  ⇒ 只能断言「当前 App 的选择器选不到该 id」；**不能由 picker 反推目录**（ISSUE-068 同族嫌疑，未定性）。
- `[未验证]` **会话行点击静默 no-op 的具体静默路径**（`sessions_page.dart:368` 同会话守卫 / pi 回 `success:false` 未校验 / tap 未命中 / 其它）
  与「草稿会话」的相关性；长按菜单「继续此会话」是否同样静默（ISSUE-075）。
- `[未验证]` **F3** 手机横屏是否显示统计条、四栏下刷新时机、修法验证判据（ISSUE-072）。
- `[未验证]` **F4** pi 是否把错误写在别处、非自检失败是否同样不落盘（ISSUE-073 第一部分）。
- `[未验证]` **F5** 「解析/回退」发生在 App 侧还是 pi 侧、「全新安装」对照（ISSUE-074）。
- `[未验证]` **D-C** 未在 release 包复现（release 无 `run-as`）；修法影响面未评估（ISSUE-073 第二部分）。
- `[未验证]` **修前「16 项 FAIL」的原始日志缺失**（`_scratch/tb81/` 内未找到）——落盘时照此标注，不写成已核实数字（ISSUE-071）。
- 第一轮 `r5_logcard_*` 判「不可判定」的原始结论**保留在档**，由 task-5/A 的 PASS 覆盖，不删除。
- 平板会话数：task-7 K4 清理后为 **1 条（仅用户会话）**；task-15 V2 自检又新建 1 条自检会话（`连通性自检… 今天 23:30 · 6 条 · $0.00`）按任务书保留，留给后续统一清理。

### 残余待办

1. **F3**：聊天页统计条独立 SP 读方（`ISSUE-072`）——文件 `app/lib/chat_page.dart` 归手机侧，需协调后修。
2. **F4**：ISSUE-034「错误行落盘」口径待拍板（`ISSUE-073` 第一部分）。
3. **F5**：建议把出厂 `settings.json` 的 `defaultModel` 改为目录中真实存在的 id（或设置页做解析后回显）（`ISSUE-074`）。
4. **D-C**：运行态资产过期提示条需在回前台对账/轮询里重算 `assetsStatus()`（`ISSUE-073` 第二部分）。
5. **ISSUE-061**：跨供应商对照维持「不可判定」（两轮共 3 次 abort、客户端中止且日志无痕）；
   **Phase-4 诊断版 APK 未获批准 ⇒ 挂起**（phase-74 曾撤销）。
6. **ISSUE-075**：会话行点击静默 no-op —— `sessions_page._continue` 的静默守卫 + `SessionManager.switchSession` 不校验
   `r['success']`；**待修**（v1.1.6/118 与 v1.1.7/119 均复现）。
7. **F3 在 v1.1.7 仍存在**（task-19 同屏复现：聊天页统计条旧 `1.9s ✓` vs 引擎面板 `5.6s ✓`）——等手机侧协调后修（`ISSUE-072`）。
8. **v1.1.7 交付后的 APK↔HEAD 对账**（acceptance §6 O1 仍未完全偿还）。
9. **O8 `npm:` 真接上**：未拍板（`issues/INDEX.md` §6 O8）。

### 关联

- 静态：`_scratch/tb81/static/static-issue067.md`、`static-artifacts.md`、`static-version.md`
- 真机：`_scratch/tb81/evidence/SUMMARY.md` + `R1..R7`、`D1_*`、`diag_followup*.txt`；
  `_scratch/tb81/evidence2/TASK5_REPORT.md`、`TASK6_REPORT.md`、`TASK7_REPORT.md`、`A_r5_logcard_rotation.md`、
  `B_issue036_landscape_inset.md`、`C_issue056_hooks.md`、`K1_providers.md`；
  `_scratch/tb81/evidence3/TASK8_REPORT.md`、`TASK10_REPORT.md`、`TASK12_REPORT.md`；
  `_scratch/tb81/evidence4/TASK15_REPORT.md`；
  `_scratch/tb81/evidence5/TASK16_REPORT.md`、`TASK19_REPORT.md`、`K3_RETRY_AND_BC_REPORT.md`（abort ×3 / picker 37 项 / 会话行点击）
- 新 issue：`ISSUE-070`（F1/F2a）、`ISSUE-071`（F2b/F2c/F2d + ISSUE-061 不可判定）、`ISSUE-072`（F3）、
  `ISSUE-073`（F4 + D-C）、`ISSUE-074`（F5）、`ISSUE-075`（会话行点击静默 no-op）
- 任务板与结论：`_scratch/tb81/summary.md`、`_scratch/tb81/backlog.md`

## phase-85（2026-09-29 00:0x–02:3x，平板侧 + 手机侧接管）v1.1.8：F3 落地并真机 PASS + 手机侧接管起步 + 设备清理

> **范围**：平板继续收口 + **手机侧由本会话接管**（`app/lib/chat_page.dart` 归本会话；
> **代码只由 tb-fix 改，tb-docs 不碰 `app/**`**）。
> **版本**：本轮发布 **v1.1.8 / 120**（`releases/pipoc-v1.1.8-arm64-release.apk` 70,357,349 B
> `E5725B7F…A183D42` / `pipog-…` 70,345,517 B `4851899E…3D6637`；见 `releases/VERSIONS-v1.1.8.md`）。
> **纪律**：文档由 tb-docs 落盘；未 `git add/commit`。

### 起因

phase-84 登记的 **F3（`ISSUE-072`：聊天页统计条独立读 SP、失败/成功后都不刷新）** 已由 tb-fix（task-25）
落成补丁并应用到 `app/lib/chat_page.dart`；v1.1.8 构建完成后由 tb-dev（task-26 B）在平板逐条复验。
本段记录**落地结果与七条判据**，并把手机侧接管、ISSUE-068/069 处置、设备清理一并留档。

### F3 落地（tb-fix task-25）

- 改动文件：`app/lib/chat_page.dart`（**+38 / −4**，冻结 sha256 `E1E744CBEFEF94B24B4DC79C5D01F0CC177E3DDAA4822187AF918FE952A5F252`，1654 行）。
- 关键点（file:line 见 `ISSUE-072.md`「已落地 + 已复验」）：`:29` import 共享源；`:242` `initState` 订阅、`:272` `dispose` 解绑；
  `:585-595` `_selfTest()` **同时**写共享 notifier + 本地 + SP（原「待拍板」的同源缺口已补）；
  `:601-625` 监听回调 + 冷启动**仅在进程内无回执时**用 SP 播种（与 `engine_page._loadReceipt()` 的 F1 守卫同规则、`await` 后再查一次）；
  `:627-634` 统计条 **32 字符截断**；`:1324` 调用点改用 `_selfTestBarText`。
- 版本 bump：`app/pubspec.yaml:19` `1.1.8+120`；`app/lib/app_version.dart` `v1.1.8` / `120`。

### F3 真机复验（tb-dev task-26 B，平板 `02888C1205441540`，v1.1.8/120）—— **七条判据全部 PASS**

| # | 判据 | 结果 | 逐字/数值 |
|---|---|---|---|
| 1 | 安装与版本位 | **PASS** | 产物 sha256 与清单一致；`install -r` **Success**（2.7s）；**120 / 1.1.8**；rail `v1.1.8`；关于卡 `PiPocket v1.1.8 (120)`；用户会话 1 条（13 条/$0.04）与「已配置 3 家」保留 |
| 2 | **F3 ①** 断网失败 | **PASS** | hero 逐字 `… · 自检失败：网络不可达或超时 → 检查网络；若用了自定义 Base URL，确认其可访问。（原始错误：Connection error.）`；切聊天页统计条 `自检失败：网络不可达或超时 → 检查网络；若用了自定义 Base…`（**旧 `5.6s ✓` 不再出现**；截断 = **32 字 + `…`**，逐字符核对） |
| 3 | **F3 ②** 联网成功 | **PASS** | hero 与统计条**同为** `上次自检 1.7s ✓`（新值 ≠ 旧 5.6s）；**程序化字符串相等判定 `IDENTICAL = True`** |
| 4 | **F3 ③** 四栏同屏 | **PASS** | 同屏三处同为 `上次自检 1.7s ✓`：聊天统计条 `[2051,1667][2327,1714]` / 引擎面板「已加载」`[2498,847][3165,1117]` / 面板按钮 `[2498,1540][3165,1625]` ⇒ **直接反证 ISSUE-072 里的旧反例（同屏 1.9s vs 5.6s）** |
| 5 | 旋转不回退 | **PASS** | 竖 → 横（3200×2136）→ 竖：统计条恒 `上次自检 1.7s ✓`（不消失、不回退，phase-81 不回归） |
| 6 | 冷启动仍读 SP | **PASS** | `am force-stop` 重开 → 统计条 `上次自检 1.7s ✓`（SP 上次成功值，**非空**） |
| 7 | 32 字符截断的溢出回归 | **PASS** | `logcat -d` **283,828 行**、`overflowed` / `RenderFlex` **0 命中**（宽口径 `overflow` / `FlutterError` / `rendering` 亦 0）；统计条右边界 竖 **2086 < 2136**、横 **2327 < 3200** |

- 模型调用 **2 次**（断网失败 1 + 联网成功 1）；本轮自检会话已删（确认框路径逐字核对 `…2026-09-28T18-16-13-254Z_….jsonl`）；
  终态 `screen_off_timeout=300000`、引擎未运行、网络连通、仅 1 条用户会话（`_scratch/tb81/f3-verify/TASK26B_REPORT.md`、`b9_final_state.txt`）。

### 手机侧接管进度（截至本段落盘）

- 手机侧已由本会话接管；`_scratch/ph-takeover/` 已落 **`BASELINE.md`**（接管前基线：PMA110/Android 16、`com.pipocket.pipoc` **1.1.6/118**、
  `screen_off_timeout=1800000`、4 条会话、`已配置 3 家`、`mWakefulness=Awake`）与 **`ISSUE-069-evidence.md`**（见下）、
  以及 `ISSUE-029-evidence.md`、`O5-evidence.md`、回归截图 `50-reg-*`/`51-reg-*`。
- **手机 v1.1.8 装机回归结论：截至本段落盘时未收到**（tb-build 的 `VERSIONS-v1.1.8.md` §4「手机真机」行当时仍标
  「待 ph-runner 装机回归（task-28）」）⇒ 本小节**不写手机侧结论**。
  **【2026-09-29 已收到，本小节口径作废】**：task-28 / task-30 结果见下 **「手机侧接管结果（task-28 / task-30）」** 小节
  （含 O5 视觉模型 PASS、ISSUE-029/036 PASS、ISSUE-069 量化、ISSUE-076 ~~真实缺陷~~ **已于二轮定位证伪**、ISSUE-077 非缺陷、清理 78 删/10 留、超时还原 1800000）。

### ISSUE-068 / ISSUE-069 处置

- **ISSUE-068**（`opencode-go/kimi-k2.6` 被网关 410）：**未修**；状态行已在 `issues/INDEX.md:201`（手机会话补登），
  候选处置见 `ISSUE-068.md` §7。本段不改其定性。
- **ISSUE-069**（手机横屏键盘遮挡 rail）：**仍「待拍板是否算缺陷」**。三项量化取证要求已写入 `ISSUE-069.md` **§3.1**；
  **`ph-runner` 已产出对应证据** `_scratch/ph-takeover/ISSUE-069-evidence.md`（取证基线为手机 **v1.1.6/118**）：
  - IME 顶边：`dumpsys window` 原文 `Window{… InputMethod}` `mGivenContentInsets=[0,417][0,0]`、`frame=[0,160][3168,1440]`
    ⇒ 不透明键盘像素自 **y = 160+417 = 577** 起；像素级逐列扫描 8 列 **首暗行均 577**；
  - rail 可视区坐标：无键盘/有键盘两次 uiautomator **完全相同**（rail 未移动）——`引擎 [232,388][312,564]`（重叠 0）、
    `会话 [232,588][312,764]`（重叠 176px=44dp）、`聊天 [232,788][312,964]`（176px=44dp）、`设置 [232,988][312,1164]`（176px=44dp）；
  - 重叠量：**528 px = 132 dp = 导航栈 68.0%**；rail 背景可见高度只剩 160→576（417px=104dp）；
    对照同一时刻 **EditText 自适应正常**（`[624,1136][2928,1296]` → `[624,369][2928,529]`，底边 529 = 577−48）。
  - **口径**：以上只是量化事实；**是否算缺陷、要不要修**仍待 Lead/产品拍板（本节与 `ISSUE-069.md` 均不下结论）。
- **INDEX 协调项已闭合**：`issues/INDEX.md:201/:202` 的 ISSUE-068/069 两行**已由手机会话补登**，本会话只核验并在 069 行追加取证交叉引用。

### 设备清理（tb-dev task-26 A，用户已批准）

- `/sdcard` 顶层 `rm -f *.png *.xml` → 删除 **832 个文件**（**676 png + 156 xml**，含 826 个 09-20~09-27 历史积压 + 6 个 phase-79 残留）；
  删除后 `ls *.png|*.xml` 均为 **0**。
- **保留 21 个非 png/xml 文件**（8 pdf / 6 doc+docx / 5 xlsx / 1 mp3 / 1 apk，**全部为用户文档**）；
  `/sdcard` 顶层条目 888 → **56**（文件 853 → **21**，目录 35 未变）；`Download/`、`pi agent/`、`diagnostics/`（保留 6 个旧包）、`DCIM/` 等**未碰**。
- 删前安全核查全部 0 命中（无中文命名、无 `Screenshot_`/`IMG_`/`WeChat` 等用户命名、无 `tb81*`/`tbdev*`）；
  终态：`pm list packages` 仅 `pipoc`/`pipog`（无 `.tbverify`）、`pidof pi` 空、`screen_off_timeout=300000`、`accel=0/user=0`、仅 1 条用户会话
  （`_scratch/tb81/cleanup2/TASK26A_REPORT.md`、`before.txt`/`after.txt`）。

### 真机协议补充（本轮两次踩到，已写入 acceptance §5 首条）

- **每次操作前先核 `mCurrentFocusedWindow`**：本轮两次遇到 App 不在前台（`mCurrentFocusedWindow = com.miui.home`），
  tap 落到桌面/启动器，出现一次「删除会话 bounds 为空」的**假读数**；处置 = `keyevent 224` + `wm dismiss-keyguard`
  + `am start` 拉回前台后再操作（未造成误删，确认框路径已逐字核对）。

### 手机侧接管结果（task-28 / task-30，OPPO PMA110 `3B1647011PA00000`）

> 执行者：ph-runner（手机串号唯一 adb 所有者）。时段：**task-28 02:03–02:34**、**task-30 02:35–03:0x**；
> 起始 **v1.1.6/118** → 结束 **v1.1.8/120**；证据目录 `_scratch/ph-takeover/`。

| # | 项 | 结果 | 关键证据 |
|---|---|---|---|
| 1 | 装 v1.1.8（120） | **PASS** | sha256 `E5725B7F…A183D42` 一致；`install -r` **Success**；**120 / 1.1.8**；`firstInstallTime` 未变（未 `pm clear`）；**会话 4 条**与「**已配置 3 家**」保留；关于卡 `PiPocket v1.1.8 (120)`（`install-v1.1.8.txt`、`dump-25/29-*.xml`、`REPORT.md` §2） |
| 2 | v1.1.8 四页 × 竖横回归 | **PASS** | 引擎/会话/聊天/设置 竖横截图无裁切/重叠；`logcat -d` **7159 行**、`overflowed`/`RenderFlex` **0 命中**（`sheet-*.png`、`logcat-device-dump.txt`、`REPORT.md` §7）。注：release 通常不打印 RenderFlex 溢出，此项只作「无显式报错」证据 |
| 3 | **O5 图片附件模型描述** | **PASS（视觉模型）**；task-28 的 FAIL 已更正 | task-28 在**文本模型** `deepseek · deepseek-v4-pro` 下「看不到图」→ 一度记 FAIL；task-30 换 **`opencode-go/deepseek-v4-flash-vision-exp`**（手机 picker **39 项中唯一带 `vision`**）⇒ 模型逐字母 `Z – Q – 7 – hyphen – M – A – R – B – L – E – hyphen – 4 – 4 – 1 – 9`、三图形**颜色+位置+朝向全对**、连「底部说明行被右边缘裁切」都对 ⇒ **图片通道成立**，「App 未真正发出图片字节」分支**被排除**（`A-O5-vision-evidence.md`、`A-o5-vision-reply.png`、`A-model-ids.txt`）。⚠️ 平板 phase-78 的 O5 PASS 用的是**同一视觉模型但不同设备/探针图** ⇒ 两处**分别标注** |
| 4 | O5 的**次要**发现（文案） | 未修（已登记 `ISSUE-028` 附注） | 文本模型下 App 仍写「（附件：图片 xxx，已作为视觉输入）」且不提示该模型不支持图片 ⇒ 用户可能误判（`A-o5-vision-evidence.md` §判定末条） |
| 5 | ISSUE-029 阶段 2/3 | **PASS** | GUI 选 `/storage/emulated/0/Documents`（App 内浏览器，非 SAF；toast「已设为工作区（引擎下次启动生效）」）→ `/pwd` 气泡 `当前工作区：/storage/emulated/0/Documents` + `上下文 0% · $0.00 · 0 条`（零 token）→ 模型 `read` 相对路径 `ph_probe_note.txt` 成功、答复 `ZQ7-MARBLE-4419`（`ISSUE-029-evidence.md`） |
| 6 | ISSUE-036 横屏 inset | **PASS** | `cur=3168x1440`、`mInputShown=true`/`mImeWindowVis=3`、IME `frame=[0,160][3168,1440]` ⇒ 顶边 **y=577**；EditText `[624,369][2928,529]`（**529 = 577−48**）；无游离白/黑条（`raw-windows-ime.txt`、`06-land-ime.png`） |
| 7 | ISSUE-069 rail 被 IME 覆盖 | **量化取证完成；仍「待拍板」** | rail 可视区 y=160..576（**417px/104dp**）；会话/聊天/设置各重叠 **176px=44dp**，合计 **528px=132dp = 导航栈 68.0%**；键盘前后 bounds 不变（`ISSUE-069-evidence.md`、`REPORT.md` §6） |
| 8 | **ISSUE-076 引擎页滚不回顶部** | ❌ **已证伪（2026-09-29 二轮真机定位；本行结论作废）** | 原 task-28 5 次 + task-30 D1 5 次"无效"不构成缺陷证据：其中 **9 次是手指上滑（= 继续下翻）**，页面当时已到底 ⇒ 无变化属预期；唯一方向正确的 U4（`720,700→2500`）起点实测**落在日志卡内层滚动区** `[148,596]–[1292,1044]`（原记"在日志面板之上"有误）。二轮 A/B（同方向、只改起点）：A 起点在内层 ⇒ 外层**零位移**且**内层日志行改变**（`12:58:18 [ext-ui…`）；B 起点在工作区卡 ⇒ **页面回滚 1513px**，再两次上滑**到顶**（`TT.xml` 9357 B ≡ 启动态顶部）。切页签"不复位" = `IndexedStack` 保活（`TAB1`≡`TAB2`，均 12233 B）。**不需要代码修复**（`no-change`）；残余 UX 摩擦（底部态日志卡占视口 ≈31%，起手其上只滚日志）按用户拍板**归档、不立项、不修**。详见 `ISSUE-076.md`、`_scratch/iss076/REPORT.md` |
| 9 | **ISSUE-077 重启后是否自动拉起** | **已定性：非缺陷（预期行为）** | 对照实验：**Case A（kill 前运行中）2/2 自动拉起**（02:53:28 `pidof pi=24882` → 冷启动后 02:54:01 `25499`；02:54:05 `25499` → 02:54:38 `25765`）；**Case B（先点「停止引擎」再 force-stop）2/2 保持停止**（`D2-autostart-log.txt`、`D2-B1/B2-*.xml`）⇒ task-28 那次属 Case B。**次要发现（文案）**：`engine_active 标记 存在 · 重开自动拉起` 是**静态文案**，停止态也照写（`D2-B1-stopped.xml`）⇒ 不能当判据 |
| 10 | 设备清理 | **PASS** | 删 **78** 个测试残留（`ph1..ph32.png` ×29 + `phdump/toast/w.xml` ×3 + `test-note.md` ×1 + `.trashed-*-dsh_multi*.png` ×45）；四类安全核查全 0 命中；**`/sdcard` 根目录仅剩 10 个用户文档**；`Download/`、`DCIM/`、`Pictures/` 等**未动**（`C-cleanup-evidence.md`、`C-after-root.txt`） |
| 11 | 基线还原 | **PASS** | `screen_off_timeout` **1800000**（接手基线值，非 300000）+ `stay_on_while_plugged_in=15`；⚠️ **顺序坑**：`svc power stayon false` 会把该值写成 **0**，必须在它**之后**再写 15（`B-timeout-restore.md`） |

### 现场记录：adb server 曾被外部结束（来源不明）

- **02:34**：命令回显 `* daemon not running; starting now at tcp:5037` —— adb server 被**外部结束并自动重启**；
  本会话（手机侧）**从未执行 `adb kill-server`**；两台设备（`3B1647011PA00000`、`02888C1205441540`）重启后均**正常在线、无数据损失**
  （`_scratch/ph-takeover/REPORT.md` §顺带发现 4（`:132-133`））。
- **02:38 另一次**：**Lead 报告**该时刻还有一次；本段落盘时在 `_scratch/ph-takeover/` 与 `_scratch/**/*.md` 中
  **未检索到 02:38 的原文行** ⇒ 标 **`[未验证]`（原文待补）**，不作为已核实事实。

### ISSUE-076 二轮定位（2026-09-29，后续会话；设备 v1.1.8/120）：**结论证伪**

> 本会话只做只读真机诊断与**文档更正**（**未改任何源码/资源文件**）。证据 `_scratch/iss076/`（`REPORT.md` + dump/截图）。

**原结论作废**：ISSUE-076「引擎页向下滚动后无法滚回顶部」**不成立** —— 正常手势可一路回顶，
回顶后 uiautomator 指纹与启动态顶部**逐字节相同**（`TT.xml` = 9357 B ≡ 启动态 `A1-engine-top.xml`）。

**两处证据硬伤**（详见 `ISSUE-076.md` 二轮定位节）：

1. 原 task-28 5 次 + task-30 D1 的 U1/U2/U3/U5 共 **9 次是手指上滑（= 继续下翻）**，而页面当时已在底部 ⇒ "无变化"属预期；
   `D1-repro-log.txt:6` 的标签 "scroll-UP attempts" 与同文件坐标（y 全部递减）**互相矛盾**；
2. 唯一方向正确的 **U4**（`720,700→2500`）起点 (720,700) 实测落在**日志卡内层 ScrollView** `[148,596]–[1292,1044]` **之内**
   （原记"起点在日志面板之上"**有误**）。

**二轮 A/B（同方向、只改起点）**：

| 测试 | 手势 | 外层页面 | 内层日志 |
|---|---|---|---|
| A（= U4 原手势） | `720 700 → 720 2500` | **零位移**（日志卡 392 / 工作区 1288 / 供应商 2452 不变） | **滚动了**：`13:50:05 引擎启动…` → `12:58:18 [ext-ui set_editor…` |
| B（起点移到工作区卡 1288..1952） | `720 1500 → 720 2500` | **上滚 1513px**（日志卡 392 → 1905） | — |
| 继续上滑 ×2（起点在日志卡外） | — | **到顶**（`引擎 200 / 引擎已停止 492 / 启动引擎·强制重启 1008`） | — |
| 切页签（会话 → 引擎） | — | 偏移**完全保留**（`TAB1` ≡ `TAB2`，12233 B）= `IndexedStack` 保活，**非缺陷** | — |

**机制**：`engine_page.dart:420` 页面级 `ListView`（无 `ScrollController`）内嵌日志卡的内层 `SingleChildScrollView`
（`:810-816`，折叠 132dp，日志行溢出）；Flutter 手势竞技场把同轴拖动判给内层，Android `ClampingScrollPhysics`
到边界不向父级链式传递 ⇒ 起手点在内层时外层收不到拖动（phase-84 环境坑 #4 同型，本轮拿到"内层位移 + 外层零位移"同帧证据）。
`app/lib` 全目录无自定义 `ScrollBehavior` / `AlwaysScrollableScrollPhysics`，页面级不存在"能下不能上"的机制。

**处置**：`Change Necessity: no-change`（本 issue 不需要代码修复；按原结论改属**改错地方**）。
**残余 UX 摩擦（用户 2026-09-29 拍板：归档、不单独立项、不修）**：底部态日志卡占视口 `848/2712px ≈ 31%`
（**展开日志后扩大到 `1520/2712px ≈ 56%`**），起手点落在其上时只能滚日志、不能滚页面（与 ISSUE-043 同族）。

**展开态补充实测（同日，设备 v1.1.9/121）**：展开后日志卡 `392..2312`、内层滚动区 `[148,596]–[1292,2116]`（1520px）
⇒ 死区 **31.3% → 56.0%**（整卡 70.8%）。A′（起点在内层、内层已在顶部边界）外层**零位移**且内层**也不交还父级**；
A′2/A′3 证内层可滚（`12:47:22 [ext-ui notify]…` ↔ `03:39:36 …`）而外层恒零位移；B′（起点在内层之外的工作区卡）
⇒ 页面**一路回到绝对顶部**（`引擎 200..436`）⇒ 机制一致、页面仍可自由回顶。证据 `_scratch/iss076/E1/E2/EA/EA2/EA3/EB2-*.xml`。
方法学备注：**顶带（y≈250）起手的下滑会拉下通知栏**（ColorOS），取点须避开。

**平板（宽屏/四栏）——结构结论**：`main.dart:136-143` 的 `pages[0] = const EnginePage()`（即含日志卡与内层滚动区的 widget）在**所有密度**复用，
`tablet`（`:158-165`）/`wide`（`:166-173`）只是外壳 `Row[PiRail, IndexedStack]` 与聊天页换 `WideChatRow` 之差
⇒ 平板「引擎」页与手机**同一个 widget、结构同型**；`wide` 独有右列 `EnginePane`（`engine_page.dart:992`）自身只有
`ListView`（`:1034`）、**无** `SingleChildScrollView` ⇒ 该面板不受影响。
`[未验证]` **平板设备级量化未做**（二轮期间平板 `02888C1205441540` 已不在 `adb devices` 中）。

**环境漂移（如实登记，非二轮会话产生）**：手机被 **phase-86 会话**装成中间产物 **1.1.9/121**
（`lastUpdateTime=2026-09-29 14:05:57`；最终交付 **v1.1.10/122 只装了平板**）；引擎进程在跑（`pidof pi=3105`）；
`user_rotation=1` / `accelerometer_rotation=1`（接手基线与 phase-1 均为 `0` / `0`），显示仍竖屏；
`/sdcard` 残留 3 个**非本会话**文件（`d_chat.xml` / `d_nav.xml` 13:48、`lock.xml` 14:05）**未删**。
其 `engine_page.dart` 改动经核**仅 banner 措辞**（5 行），日志卡结构未变 ⇒ 不影响上述结论。

**设备卫生（二轮）**：本会话创建的 `/sdcard` 临时文件已清零；**未** `pm clear` / `uninstall` / 安装任何包；未动用户会话与凭证；
`screen_off_timeout=1800000` 等**未改动**；手机 UI 已尽量还原（日志卡收起、页面滚回底部），
**App 与引擎按接手时的状态留在前台运行**（引擎为他会话所起，本会话未停）。

### 未验证 / 残余待办

- `[未验证]` **手机档（`isPhone=true`，统计条主动隐藏）**：v1.1.8 手机四页回归已 PASS（task-28 §7），但**未专门断言该隐藏位** ⇒ 本项保留未验证。
- ❌ **ISSUE-076（引擎页滚不回顶部）已证伪**（2026-09-29 二轮定位）：页面可正常回顶（`TT.xml` ≡ 启动态顶部）；"直接成因"已定 =
  起手点落在日志卡内层 `SingleChildScrollView` 时被其吃掉手势（外层零位移 + 内层日志行改变同帧证据）；"外层 `ListView` 状态异常"假设被排除。
  **补充已完成**：展开态死区 **31.3% → 56.0%**（机制一致、页面仍可一路回顶）；平板**结构同型**（`tablet`/`wide` 复用同一 `EnginePage`），
  `wide` 独有 `EnginePane` 无嵌套滚动区、不受影响。
  **残余**：`[未验证]` 平板设备级量化（平板掉线未做）；UX 摩擦按拍板**归档不修**。
- **ISSUE-077 已定性为非缺陷**（对照实验：Case A 2/2 拉起、Case B 2/2 保持停止）；仅剩**静态文案误导**（次要，未修，未单立 issue）。
- **O5 手机侧已 PASS（视觉模型）**；次要的「文本模型下附件文案不提示」**未修**（登记 `ISSUE-028` 附注）。
- `[未验证]` **adb server 02:38 那一次外部结束无原文**（只有 02:34 有逐字回显）——见上「现场记录」。
- **ISSUE-029** 的 `SAF 单目录授权`、`会话列表按当前工作区过滤/分组` 仍开放（主动降级/未做）。
- `[未验证]` F3：`_selfTest()`（debug 菜单项）同源写入只做**静态核对**（`:590-595`），未真机点过该 debug 入口。
- **ISSUE-069** 是否算缺陷**待拍板**；取证基线是手机 **v1.1.6/118**（非 v1.1.8）。
- **ISSUE-068** 未修；**ISSUE-075**（会话行点击静默 no-op）未修。
- 既有保留项不变：F4/F5/D-C、ISSUE-061（不可判定、Phase-4 挂起）、F2b/F2c/F2d-2 真机覆盖面、修前「16 FAIL」日志缺失、
  v1.1.8 的「APK ↔ HEAD」全量对账（acceptance §6 O1）。

### 关联

- 落地与复验：`app/lib/chat_page.dart`、`_scratch/tb81/f3/F3.patch`、`_scratch/tb81/f3-verify/TASK26B_REPORT.md`
- 构建与交付：`pipocket/releases/VERSIONS-v1.1.8.md`、`_scratch/tb81/evidence-v118/`
- 手机接管：`_scratch/ph-takeover/BASELINE.md`、`ISSUE-069-evidence.md`、`ISSUE-029-evidence.md`、`O5-evidence.md`；
  **task-30**：`A-O5-vision-evidence.md`、`A-model-ids.txt`、`B-timeout-restore.md`、`C-cleanup-evidence.md`、`D-evidence.md`
- 清理：`_scratch/tb81/cleanup2/TASK26A_REPORT.md`（平板）/ `_scratch/ph-takeover/C-cleanup-evidence.md`（手机）
- issue：`ISSUE-072`（F3，已修 PASS）、`ISSUE-068`/`ISSUE-069`（未修/待拍板）、`ISSUE-075`（未修）、
  **`ISSUE-076`（引擎页滚不回顶部 → **已证伪**，二轮定位）/ `_scratch/iss076/REPORT.md`**、**`ISSUE-077`（重启不自动拉起 → 已定性非缺陷）**

## phase-86（2026-09-29 13:3x–15:1x，平板侧 + 手机侧）六项拍板落地：069 横屏 IME 遮 rail / 075 会话切换反馈 / 073-DC 资产过期条 / 061 诊断面 / O8 内置 npm（v1.1.10/122）

> **用户拍板（本轮范围，不得自行扩大或缩小）**：073-F4 **改验收口径**（不改代码）｜073-D-C **要修**｜
> 061 **批准** Phase-4 诊断面｜**O8 投入**（`npm:` 真接上）｜069 **算缺陷，要修**｜075 **修**｜文档最后做。
> **交付**：**v1.1.10 / 122** —— `releases/pipoc-v1.1.10-arm64-release.apk` 73,747,214 B `5925E93E…4ECBA` /
> `pipog-…` 73,735,398 B `E9A21F36…89EC8`；同签名 `450abf95…10b556`；见 `releases/VERSIONS-v1.1.10.md`。
> **纪律**：Git 变更由 Lead 独占（4 个 subagent 只改各自声明范围内的文件，均禁止 git/add/commit/build/adb）；
> 构建在私有副本；**v1.1.9/121 是同 phase 中间产物、从未交付，已删除并升版为 1.1.10/122**
> （避免 phase-84 专门消除过的「同号不同内容」）。

### 起因

phase-85 留下六项待拍板/待修，用户一次全部拍板。本轮的难点不在单点实现，而在
**四条实现轨并行时保持「一文件一写者」**，以及**闸门必须由 Lead 在非沙箱环境跑**
（4 个 subagent 会话内 `dart analyze` / `dart run` 全被沙箱拒绝：dartdev 分析服务器与
native-assets build hook 都要 piped stdio）。

### 并行四轨（写盘范围零重叠，实测审计零越界）

| 轨 | 独占文件 | 内容 |
|---|---|---|
| `fix-075` | `session_manager.dart`、`ui/sessions_page.dart` + 新测试 | 会话切换/新建校验成功位、同会话提示 |
| `fix-engine` | `engine_service.dart`、`engine_setup.dart`、`engine_log.dart`、`ui/engine_page.dart`(仅提示条)、`settings_page.dart`(限定文案) | 073-DC 重算 + 061 诊断帧 + O8 接线 |
| `fix-069` | `ui/nav.dart`、`main.dart`、`ui/panes.dart` + 新测试 | 横屏键盘遮 rail |
| `o8-assets` | `assets/engine/npm.tgz`、`engine_manifest.json`、`tools/check-engine-npm-tgz.dart` | npm 资产入库 + `assetVersion` 5→6 |

### 闸门（**Lead 在非沙箱环境独立复跑**，不是 subagent 自述）

| 闸门 | 结果 |
|---|---|
| `dart analyze app` | ✅ **No issues found!**（exit 0） |
| `tools/run-logic-tests.ps1` | ✅ **24/24 全部通过**（基线 19 → 24；新增 `rpc_result_guard` / `asset_staleness` / `compact_diag_frame` / `rail_ime_layout` / `npm_asset_contract`） |

> ⚠️ 4 个 subagent **都没能跑成** `dart analyze`（沙箱拒 dartdev 分析服务器：`CreateFile failed 5` +
> `ProcessException: 拒绝访问 (process_win.cc:744)`），`run-logic-tests.ps1` 也全挂（`dart run` 的 native-assets
> hook 要 piped `cmd.exe`，基线用例同样失败）。⇒ 上表是**这批改动的第一次真实类型检查**；
> subagent 提供的「等价替代」（CFE 编译、in-process analyzer、`dart --disable-dart-dev`）只作旁证，不替代闸门。

### 逐项结果

| # | 项 | 结果 | 关键证据 |
|---|---|---|---|
| 1 | **ISSUE-069** 横屏键盘遮 rail | ✅ **真机 PASS** | 键盘态四项 ∩ IME **全 0px**，与实现者预测**逐像素一致**；点击穿透 PASS；无键盘横屏/竖屏回归 PASS |
| 2 | **ISSUE-075** 会话切换静默 no-op | ✅ **真机 PASS**（**归因已更正**） | 同会话 → `已是当前会话`；真实切换 → `已切换到：<标题>` |
| 3 | **ISSUE-073 D-C** 运行态资产过期条 | ✅ 修 + 文案真机可见；⚠️ 回前台重算 release 不可构造 | 首启原文 `设备已装 assetVersion 5、内嵌 assetVersion 6`；`asset_staleness_test` 21 断言 |
| 4 | **ISSUE-061** Phase-4 诊断面 | ✅ **诊断面真机 PASS**；⚠️ **stall 仍不可判定** | `[diag →] type=compact` + `[diag ←] compaction_start/compaction_end/response elapsedMs=10` |
| 5 | **O8** 内置 npm | ✅ **真机端到端 PASS** | `npmCommand` 注入 → `install npm:is-number` 0→1 项 → `list` 有记录 → `remove` 退出码 0 → 回 0 项 |
| 6 | **073-F4** | 用户拍板**改验收口径**（不改代码） | 见 `docs/acceptance.md` 与 `ISSUE-073` |

### ISSUE-069 真机几何（手机 OPPO PMA110，横屏 792dp，`cur=3168x1440`，4px=1dp）

> ⚠️ **观测版本 = v1.1.9/121**（同 phase 中间产物；手机侧装机由 subagent 完成）。本版 v1.1.10/122 只装了平板，
> 手机在验收后从 adb 掉线 ⇒ 手机侧未装 1.1.10。**结论对 1.1.10 仍成立**：`app/lib/ui/nav.dart` 在
> 1.1.9 → 1.1.10 之间**未改动**（1.1.10 只补了 `sessions_page` 成功提示与 `settings_page`/`engine_page` 文案）。

| 项 | 修复前基线 | 实测修复后 | 实现者预测 | ∩ IME |
|---|---|---|---|---|
| 引擎 | `[232,388][312,564]` | `[232,164][312,260]` | `[232,164][312,260]` | **0 px** |
| 会话 | `[232,588][312,764]` | `[232,268][312,365]` | `[232,268][312,365]` | **0 px** |
| 聊天 | `[232,788][312,964]` | `[232,373][312,469]` | `[232,373][312,469]` | **0 px** |
| 设置 | `[232,988][312,1164]` | `[232,477][312,573]` | `[232,477][312,573]` | **0 px** |

- 修复前基线（本轮独立复现）：会话/聊天/设置各被覆盖 **176px = 44dp**，合计 **528px = 132dp = 导航栈 68.0%**。
- IME 顶边 577px（`mInputShown=true`、`mImeWindowVis=3`）；**点击穿透 PASS**：键盘态点「设置」`(272,525)` 真的切页。
- 无键盘横屏回归：四项与基线**逐字相同**；竖屏：走底部 `PiBottomNav`（`x=0..1440, y=2876..3104`，**无 rail**）。
- `logcat -d` 11,332 行，`overflowed`/`RenderFlex`/`FlutterError` **0 命中**。
- **代价（如实）**：IME 态单击目标约 **24dp×20dp**（正常态 44dp），低于 Material 48dp 建议值；无动效，键盘开合瞬间布局跳变（非目标）。

### ISSUE-075 真机 + **归因更正（重要）**

- 代码：`session_manager.dart:20-36`（`_rpcSucceeded`/`_ensureRpcOk`）、`:144-150`（`switchSession` **在同步会话文件之前**校验
  `r['success'] != true`）、`:153-159`（`newSession` 同口径）；`ui/sessions_page.dart:366-380`（同会话 `_toast('已是当前会话')`、
  成功 `_toast('已切换到：$title')`）。
- 真机（平板 v1.1.10/122）：同会话点击 → `已是当前会话`；草稿会话下点历史会话行 → **切换真的成功**（聊天页显示该会话 `13 条 · $0.04`）
  且出现 `已切换到：say a few phrases of greetings in 100 languages in world`。
- **原判据失效**：issue 用「点击前后 dump 字节数完全相同」判静默 no-op，但会话列表的当前态标记是
  **纯颜色高亮 + 左侧 accent 边**（`sessions_page.dart:256-283` 的 `active`），uiautomator dump **看不到颜色**
  ⇒ 原「确认缺陷」的**归因不成立**；真实缺口是「成功后既无文字反馈、也不跳转聊天页」。本版补成功 toast（**刻意不跳页**，
  是否跳页属产品决策）。
- 行为改变（如实）：`renameSession()` 现在失败会抛错 → `_rename` 会 toast「重命名失败」（原先会静默改错却提示成功）；
  `enterWorkspace()` 机制 1 现在能感知 `success:false` → 落回机制 2 重启引擎（与 `session_manager.dart:244` 注释的
  既有设计意图一致，属**修正而非回归**）。
- **同族缺口未修**（如实登记）：`forkFrom` / `cloneSession` / `exportHtml` / `renameSession` 内 `set_session_name` / `renameCurrent`。

### O8 内置 npm（真机端到端）

- 资产：`app/assets/engine/npm.tgz` **3,389,735 B**（npm **11.19.0** 整棵目录含自带 `node_modules`，来源
  `D:\Programs\nodejs\node_modules\npm`，**全程离线未触网**；解压后 1,948 文件 / 13,208,036 B）；
  `engine_manifest.json` `assetVersion` **5 → 6**；`pubspec.yaml:63` 已是目录通配 ⇒ **零改动**。
- 兼容性：npm 11.19.0 `engines.node = ^20.17.0 || >=22.9.0`；设备内嵌 `libnode.so` = **v26.4.0** ⇒ 满足。
- 代码：`engine_setup.dart:51/77-78/208-227`（`extractNpm` → `<support>/npm/`，幂等判据 `bin/npm-cli.js`）、
  `:164/190` 挂进 `extractPi` 两分支；`engine_service.dart:491-517` `_injectNpmCommand`（**只在入口存在时注入**）、`:263` 与
  `_injectShellPath` 同一时机。
- **优雅降级（Lead 集成修正，两轮）**：npm 解压失败**不得连累 pi 安装**（否则漏打 `npm.tgz` 的包会让「安装引擎资产」整体失败、App 完全不可用）；
  降级后果是 `npmCommand` 不注入 ⇒ `npm:` 退回 `spawn npm ENOENT`。
  ① 首版把 `try/catch` 包在**调用点**上，而 `extractPi` 有**两处**调用（marker 命中分支 `:164` 与全量解压分支 `:190`）—— 只包了后者；
  ② **本轮文档核对时由第三方（doc-writer）发现该缺口**，随即改为把降级做进 **`extractNpm` 方法体内** ⇒ 结构性修复，新增调用点自动受保护。
  ⚠️ **如实登记**：该修正发生在 **v1.1.10 构建之后** ⇒ 交付的 v1.1.10 APK 内仍是旧写法（该路径在包内 `npm.tgz` 确实存在时**不可达**，`§npm.tgz 进包核对` 已证），**对本版实际行为无影响**，修正随下一版交付。
- 真机：诊断包 `settings.json` 逐字
  `"npmCommand": ["/data/app/~~…/lib/arm64/libnode.so", "/data/user/0/com.pipocket.pipoc/files/npm/bin/npm-cli.js"]`
  （**该注入只在入口存在时发生 ⇒ 同时证明 `extractNpm` 真机成功**）；
  `pi install npm:is-number` → `packages` **0 → 1 项**；`pi list` 原文 `> pi list / User packages: / npm:is-number /
  /data/user/0/com.pipocket.pipoc/files/pihome/npm/node_modules/is-number /（退出码 0）`；
  `pi remove npm:is-number` → `removed 1 package, and audited 4 packages in 495ms / found 0 vulnerabilities /（退出码 0，耗时 1s）`
  → 回 **0 项**（`audited` 说明 npm 的 audit 真跑了 = 完整可用）。
- 反例登记：`pi remove is-number`（裸包名）→ `No matching package found`（退出码 1）⇒ 移除需完整标识，对话框提示已改。
- 体积代价：APK **+3,389,865 B**（70,357,349 → 73,747,214）。可选瘦身（**未实施**）：删 npm 包内 `docs/`+`man/` 省 548,388 B（-16.2%）。

### ISSUE-061 诊断面：**面已真机验证，stall 仍不可判定**

- 实现：`engine_log.dart:121-149` 纯函数 `diagFrameLine()`（方向 + ISO 时间戳 + type + 原始帧 + 时间差，
  **frame 先过 `redactLine()` 再落盘**）；`engine_service.dart:439-471`（开关/状态，`_diagFrameTypes={'compact','abort'}`）、
  `:268-269`（从 `engine_args.json` 读 `diagCompactFrames`，**默认关**）、`:596-601`（出帧）、`:535-547`（入帧 + `elapsedMs`）、
  `:557-562`（pi 侧 `compaction*` 事件帧）、`:349`（进程退出清 `_diagSentAt`）。
- **验证方式**：诊断版 APK 在**私有副本** `F:\workspace\tb86-diag` 把 `engine_service.dart:269` 强制为 `_diagFrames = true;`
  （**该改动不进仓库**），同 versionCode 122 覆盖安装，事后已装回正式版。
- 真机一次真实 compact（1% 会话，pi 回 `Nothing to compact`）落盘逐字：
  ```
  14:42:46 [diag →] t=2026-09-29T14:42:46.666200 type=compact frame={"type":"compact","id":"r9"}
  14:42:46 [diag ←] t=2026-09-29T14:42:46.669437 type=compaction_start reason=manual
  14:42:46 [diag ←] t=2026-09-29T14:42:46.676686 type=compaction_end aborted=false willRetry=false
              errorMessage="Compaction failed: Nothing to compact (session too small)"
  14:42:46 [diag ←] t=2026-09-29T14:42:46.676830 type=response elapsedMs=10 success=false
  ```
  ⇒ 「请求已发出」与「收到响应帧」可区分且带端到端时间差；**并额外拿到 pi 的 `compaction_start`/`compaction_end`
  生命周期帧**（原 Phase-4 定义只要求请求/响应帧）。
- **未做**：>20k tokens 大会话上的 stall 复现（需 ~10 轮 filler + 相应 credits，本轮按有界原则未执行）
  ⇒ **stall / 跨供应商对照维持「不可判定」，不得写成已解决**（`ISSUE-061`）。
- 注意：`engine_log` 轮转出的 `.log.1` 不在 `tail()`/诊断导出范围内 ⇒ 调查须事发后尽快导出。

### 资产升级链路（assetVersion 5→6，真机走通，顺带验证既有防线）

新包首启出现 `引擎资产已过期：设备已装 assetVersion 5、内嵌 assetVersion 6，停止引擎后点「重装引擎资产」，下次启动生效。`
→ 点「重装引擎资产」→ 进度 `已解压 9808 个文件…` → 过期条消失 → 引擎可启动。
⇒ 同时验证 ISSUE-032 的版本防线，以及 **ISSUE-073 D-C 的文案修复**（修复前此处把**内嵌期望值**误写成「设备 assetVersion」）。
> 升级须知：`assetVersion` 已 5→6，覆盖安装本版后首启必须点「重装引擎资产」才能启动引擎（预期行为）。

### 环境坑（本轮新增，值得进 README/记忆）

1. **Flutter 的 `%APPDATA%\.flutter_settings` 里 `android-sdk` 优先于 `ANDROID_HOME`**（`android_sdk.dart:86-90`）：
   本机该值指向**已不存在**的 `C:\Users\12648\AppData\Local\Android\Sdk`（SDK 已移到 `D:\Android\Sdk`）⇒
   `flutter config --android-sdk D:\Android\Sdk` 才修好；`app/android/local.properties`（gitignored）同步改。
2. **私有副本的 keystore 路径**：`key.properties` 的 `storeFile=../../releases/pipocket-release.keystore` 是相对
   `android/` 解析 ⇒ 副本放在 `F:\workspace\` 下会指向 `F:\workspace\releases\`，需把 keystore 放那里（**不改构建配置**）。
3. 本机 SDK 只有 `platforms/android-37.0`，而项目 `compileSdk = 36` —— 构建照常通过。
4. **PowerShell 函数参数不能叫 `$Args`**（自动变量冲突 → splat 静默失效 → adb 完全不执行且**不报错**）。
5. `uiautomator` 抽 rail 项必须加「最左带」约束（`x2 <= 0.2×屏宽`），否则桌面/非前台时会误匹配同名节点
   （实测桌面图标「设置」被当作 rail 项）；配套必须有 `mCurrentFocus` 焦点检查。
6. `input keyevent 4` 会被 Shell 的 `PopScope` 变成「退到后台」（不是收键盘）；收键盘后要重新拉回前台再取证。
7. **确认类对话框必须先点确认按钮才算发出请求**：本轮在 compact 上踩过 —— 只打开「立即压缩上下文」对话框就以为已发起，
   导致「诊断帧一行都没有」被一度误判为诊断不落盘。判据：`_toast('压缩中…')` 出现才代表流程真的启动。
8. 手机旋转：`settings put system user_rotation 1` 在 OPPO 上**无效**，要用 `wm user-rotation lock 1`；
   而 `wm user-rotation free` 会退回竖屏（竖屏走底部 Tab、rail 不存在 ⇒ 探针「最左带」自然落空）。

### 未验证 / 残余待办（如实）

- `[未验证]` **ISSUE-073 D-C 的「回前台重算」**：release 无 `run-as` 改不了 marker ⇒ 只有代码级 + 契约测试。
- `[未验证]` **ISSUE-061 的 stall 与跨供应商对照**：**维持「不可判定」**；诊断面本身已真机 PASS。
- `[未验证]` **ISSUE-069**：widget 级渲染/命中测试（本机 flutter test 起不来）；不同 IME 高度（极矮带）表现；
  平板/自由窗口无本现象证据；§5 竖屏底部 Tab 被键盘覆盖只有过程观察 ⇒ 本轮**未动** `PiBottomNav`。
  IME 态点击目标 24dp×20dp 低于 Material 48dp 建议（唯一的 UX 取舍，建议列入观感复核项）。
- `[未验证]` **ISSUE-075**：第三类静默路径（tap 未命中 InkWell / pi 侧冲突）；现测试是**源码契约断言**
  （变异验证 2 处实测 FAIL 后还原），非行为测试。
- `[未验证]` **O8**：`git:`/`https:`/`ssh:` 来源仍不可用（ISSUE-047/048 不变）；npm 落盘后的可写性/权限未单独验证。
- **未做**：完整的 APK ↔ HEAD mtime 全量对账（acceptance §6 O1）；本轮只做「源码冻结 drift=0 + 产物 sha256 与落地文件一致」。
- **同族未修**：`renameCurrent` / `forkFrom` / `cloneSession` / `exportHtml` 的成功位校验；`diagCompactFrames` 无 UI 写入入口。
- **设备收尾**：平板测试会话已删（仅剩用户 1 条 13 条会话）、引擎已停、`/sdcard` 顶层 `*.xml`/`*.png` 0 残留、竖屏；
  手机已从 adb 掉线（**终态 v1.1.9/121**，本版 1.1.10 未装到手机）。

### 关联

- 工作件（仓库外）：`_scratch/tb86/runbook.md`（决策/边界/设备矩阵）、`_scratch/tb86/tools/build_release.ps1`（构建配方）、
  `_scratch/tb86/tools/rail_ime_probe.ps1`（rail×IME 几何探针）
- 探针证据：`_scratch/tb86/probe069/rail_ime_134832.txt`（修复前基线）、`rail_ime_142608.txt`（修复后键盘态）、
  `rail_ime_142746.txt`（无键盘回归）
- 设备取证：`_scratch/tb86/device/diag_v1110.txt`（npmCommand）、`diag_061e.txt`（诊断帧）、
  `logcat_tablet_v1110.txt` / `logcat_phone_v1110.txt`
- 交付记录：`releases/VERSIONS-v1.1.10.md`
- issue：`ISSUE-069`（已修 PASS）、`ISSUE-075`（已修 PASS + 归因更正）、`ISSUE-073`（D-C 已修 / F4 改口径）、
  `ISSUE-061`（诊断面 PASS、stall 不可判定）、**`ISSUE-078`（O8 内置 npm，新增）**

---

## phase-87（2026-10-08）— UI-Design-Gemini 22 套主题实装（运行时切换）

### 拍板与范围（用户 2026-10-08）

- **目标**：把 `UI-Design-Gemini/` 的 22 套主题方案实装进 App，**运行时可切换**。
- **底层语言问题**：用户问「可否用 C/C++/C# 实现给应用减负」——结论**否决**：主题是纯数据（颜色/圆角/字体常量），
  换语言不减体积（APK 体积大头是内嵌引擎资产），反而引入 JNI/FFI 与维护成本；决策见根 `DECISIONS.md` D18。
- **深度**：令牌 + 组件特效 + 页面结构改版；**MCP UI（ISSUE-080）阻塞 ISSUE-079，本轮不建死 UI**。

### 实现（代码级）

- 新增 `app/lib/ui/theme_specs.dart`（纯 Dart）：22 套规格（色板/描边/圆角/阴影/字体角色/背景渐变/纹理/按钮风格）；
  取值裁决=主题文档 §二 > §一 > 主索引 > 画廊 CSS，冲突点 `sourceNote` 标注（如 07 文档内深色 token 与 §一/主索引矛盾 → 采浅色）。
- 新增 `app/lib/ui/theme_picker.dart`：22 套分组网格选择器 + 色板预览 + 官方双亮度开关（固定亮度主题如实标注）。
- 新增 `app/lib/ui/theme_effects.dart`：画布渐变/签名纹理 painter（网格/发丝线/扫描线/波点/斜纹/彩屑/斑马警示/
  皮革/极光/透视网格/表盘）、磨砂面板 `PiPaneSurface`（glass/aurora 的 BackdropFilter）、引擎栏「主题签名板」（真实数据，不伪造遥测）。
- `ui/tokens.dart` 升级 v3：`PiTokens` 由规格投影（不再 4 个静态实例）；新增语义槽位
  （brandBg/Fg、navSelected*、segSelected*、userBubble*、titleSerif/bodyMono、cardRadius/btnRadius/...）；
  官方 21/22 双变体走 `_Override`（沿用 v2 warmDark/coolLight 值）。
- `theme.dart`：`ThemeConfig(theme.id + theme.mode)`；旧 `theme.style`（warm/cool）一次性迁移到 21/22；
  固定亮度主题忽略亮度档；`piTitle()` 新增（titleFont/大写/字距/浮雕/巨幅缩放）。
- 页面结构（主索引 §2）：聊天页两行标头（第 1 行会话标题+操作；第 2 行模型/思考 chips + 指标），
  **移除输入框上方统计条**（`PiUsageStatsBar` 类删除）；引擎栏工作区卡与按钮之间加主题签名板；
  会话栏保持纯会话索引（原实现无底部工作区块）；设置页「外观」入口改为 22 套选择器。
- `isWarm` / `PiStyle` 二分清零（`grep isWarm|PiStyle|PiTokens.radius` 在 `app/lib` 归零）。

### 闸门与真机证据

- `dart analyze`（app 目录）**0 问题**；`tools/run-logic-tests.ps1` **26/26 通过**
  （新增 `test/logic/theme_specs_test.dart`，26 断言：22 套唯一性/色值/对比度/亮度一致/默认映射/旧键迁移/官方锚点）。
- **字体资产（用户拍板允许加资产）**：11 族 OFL 字体入库（Plus Jakarta Sans / Inter / Space Grotesk / Orbitron /
  Syne / Outfit / Manrope / Cinzel / Newsreader / Righteous / VT323 / IBM Plex Mono），中文走 Noto fallback；
  许可 `assets/fonts/OFL-*.txt`；源文件归档 `_scratch/fonts-2026-10-08/`。
- **交付 v1.1.11 / 123（C7 已执行）**：版本三处同步（`pubspec.yaml` / `app_version.dart`）；
  双 flavor 重打并**覆盖 `releases/`**——pipoc 75,261,202 B sha256 `358de7ce…33ee`；
  pipog 75,249,322 B sha256 `af429147…cdab`；签名 `450abf95…10b556`（同证书）；
  交付记录 `releases/VERSIONS-v1.1.11.md`；代码提交 `375fee63`（工作区 = 该提交，drift 0）。
- **真机（Xiaomi Pad 7S Pro，serial `02888C1205441540`，平板横屏四栏）— A11 逐套检验**：
  22 套主题逐套切换 + 截图 22 张（`_scratch/theme-verify-2026-10-08/a11_*.png`）；
  3 张「主题签名板」拼图 + 1 张 22 宫格总览**逐张复核**：身份与编号逐一对上、无溢出/错位；
  04 Space Grotesk / 12 Newsreader / 13 Cinzel / 16 Righteous / 19 IBM Plex Mono 字体生效；
  pipog 官方深色 **22 DARK** 生效（双亮度）。acceptance §12 登记。

### 未验证 / 残余（如实）

- `[未验证]` **手机侧（OPPO PMA110）**：用户 2026-10-08 拍板「等醒了再弄」⇒ 本轮仅平板；
  手机侧 22 套主题截图与回归未做（TODO A11 保留手机侧项）。
- `[未验证]` **MCP UI（ISSUE-080）**：阻塞 ISSUE-079（内嵌 pi 0.87.1 无 mcp.json）；用户已拍板按优先级解决
  （先换引擎 1.0.4，再落 MCP UI）。
- `[未验证]` 逐主题「像素级还原」不承诺（按令牌级 + 签名特效验收）。

### 关联

- 设计来源：`UI-Design-Gemini/00-MASTER-INDEX-DESIGN-SYSTEM.md` + 22 篇规格 + `interactive-gallery.html`
- 证据：`_scratch/theme-verify-2026-10-08/`（22 套逐套截图 `a11_*.png` + 3 张签名板拼图 + 22 宫格总览 + `make_sheets.py`）；
  早期 `_scratch/theme-impl-2026-10-08/`（选择器/流程截图 + ui dump）；字体源 `_scratch/fonts-2026-10-08/`
- 交付记录：`releases/VERSIONS-v1.1.11.md`；验收：`docs/acceptance.md` §12；节点提交 `375fee63`
- 决策：根 `DECISIONS.md` D18；进度：根 `CHANGELOG.md` 2026-10-08 条；残余：根 `TODO.md` A11（手机侧）/A12（MCP）。

---

## phase-88（2026-10-08）— pi 引擎换代 1.0.4（ISSUE-079）+ MCP UI 首版（ISSUE-080）

### 拍板与顺序（用户 2026-10-08）

- 「A12 按优先级解决」⇒ 先解硬前置 **ISSUE-079**（引擎 0.87.1→1.0.4、assetVersion 6→7），再落 **ISSUE-080**（MCP UI）。
- MCP 首版口径：OAuth 只「复制 URL + pi 尝试拉起浏览器」；项目级 `.pi/mcp.json` **只读**；不暴露 CLI 兜底（D19）。
- 手机侧复验由用户决定「等醒了再弄」⇒ 本轮全部结论仅平板。

### ISSUE-079 实现

- 取包：`npm install --prefix F:\workspace\pi-104\pkg @earendil-works/pi-coding-agent@1.0.4 --omit=dev --ignore-scripts`
  （121 包 / 117.8 MB 原始）；`dist` 17.5 MB，bundle 可独立跑 `--version`/`--help`。
- 裁剪装配：以 bundle 静态引用（`openai`/`@google/genai`/`@aws-sdk`/`quickjs-wasi`/`photon-node`/`pi-tui`/
  `supports-color`…）为根算依赖闭包（99 包 / 85 MB），剔除 `@esbuild`、`@types`、`*.map`、`*.md`、docs/test →
  **95 包 / 43.1 MB**；`tar -czf pi.tgz` → **9,224,210 B**（比 0.87.1 的 12,414,480 B 更小）。
- 清单：`engine_manifest.json` = `{"assetVersion": 7, "piVersion": "1.0.4"}`；`models-store.json` 改 `{}`。
- **字段漂移实测**（1.0.4 本地探针，无凭证）：
  - `get_session_stats` **不再返回 `contextUsage`**（只有 `tokens`/`cost`）⇒ 新增 `EngineService.percentFromStats()`
    （旧字段优先，否则 `tokens.total / get_state.model.contextWindow`，取不到则占位）——`chat_page._refreshStats`
    与 `engine_page.refresh` 两处改用它。
  - `prompt`/`steer`/`follow_up` 响应新增 **`data.disposition`**（1.0.4 `rpc-mode.js` 逐字 `success(id,"prompt",{disposition})`；
    `rpc-client.js` 注释：`handled` = 不会起 run、别等 `agent_settled`）⇒ `chat_page._handledNoRun()` 落地（`_send`/`_selfTest`）。
  - 兼容矩阵：`switch_session{sessionPath}` = true、`set_model{provider,modelId}` 参数解析正确（`model` 则解析成 undefined）；
    `compact`（小会话）返回 `Nothing to compact`、`fork/clone/export_html` 的失败均为**参数/状态**而非「未知命令」。
  - settings 键 `shellPath/npmCommand/httpIdleTimeoutMs/compaction.*/defaultThinkingLevel/enabledModels` 在 1.0.4 全在。
- `_ensurePiHome`：`models-store.json` 由「每次启动无条件覆盖」改为 **write-if-missing**（1.0.4 起该文件是 pi 自管商店）。

### ISSUE-080 实现（首版）

- 新增 `app/lib/mcp_config.dart`（纯 Dart）：`parseMcpList`（`pi mcp list --json` → `McpServer`）、
  `buildMcpAddArgs`（stdio/http/env/header/exposure/description）、`extractLoginUrl`、`mcpConfigNames`、`mcpExposures`。
- 新增 `app/lib/mcp_manager.dart`：`list/add/remove/login/logout/projectConfig`，全部经 **`EngineService.runCli`**
  （一次性 CLI 通道，AGENTS §5.1）；失败保留原始输出。
- 新增 `app/lib/ui/mcp_page.dart`：列表卡片（名称/暴露/作用域/状态/工具/原始错误）+ 新增 stdio/HTTP 对话框 +
  删除确认 + 登录（复制 URL）+ 退出登录 + 项目级只读 + CLI 原文；设置页新增「扩展与生态 → MCP 服务器」组与导航项。
- 新增 `app/test/logic/mcp_config_test.dart`（纯 dart，20+ 断言）⇒ 逻辑测试 **27/27**。

### 闸门与真机证据（平板 `02888C1205441540`）

- `dart analyze`（app）**0 问题**；`tools/run-logic-tests.ps1` **27/27**。
- 双 flavor 构建 + **覆盖 `releases/`**：pipoc 72,139,034 B sha256 `5923c317…c404d`；pipog 72,127,158 B sha256 `56692bf2…95909`；
  签名同 `450abf95…10b556`；体积 −3,122,168 B。交付记录 `releases/VERSIONS-v1.1.12.md`。
- 真机：装 v1.1.12 → 横幅「设备 assetVersion 6 / 内嵌 7」→ 点「重装引擎资产」（进度「已解压 1600 个文件…」）→ 横幅消失 →
  强制重启 → 设置「关于」卡实时 **`pi 1.0.4`**；聊天 prompt 往返 `ok104on104`；
  **bash 工具卡**（`{ "command": "echo hello-pocket-99" }` + ✓ + 输出回执）；MCP 页：`pi mcp list --json` 退出码 0 →
  **UI 新增** `demo-ui`（stdio `/system/bin/sh`）→ 卡片如实显示 `codemode/全局/failed` + 原始错误（60s 连接超时）→
  **UI 删除** → 空列表（设备无残留）。证据目录 `_scratch/engine-104-2026-10-08/`。

### 未验证 / 残余（如实）

- `[未验证]` **手机侧**（OPPO PMA110）：用户要求延后；本轮全部结论仅平板。
- `[未验证]` **1.0.4 上的 compact 回执 / 图片附件 / codemode 真机脚本 / 七项会话操作全量**（TODO B12）；
  codemode 属「App 默认工具集 8 项不含它」的降级态（ISSUE-079 风险表已预告）。
- `[未验证]` **MCP 的 HTTP 新增、OAuth 复制、进程级启停**（TODO B11）：离线无可用 MCP/OAuth 端点；
  首版「启停」以 `exposure=hidden` 表达。
- **UI 自动化坑（登记）**：`adb shell input text` 会弹 IME，对话框因此上移——必须先按「键盘态坐标」定位字段；
  且 `input keyevent 4/111` 会**直接关掉对话框**（丢输入）。MCP 页 `mcp list` 会真连服务器，
  失败态需等 ~60s 超时（卡片与日志随后刷新）。

### 关联

- 交付：`releases/VERSIONS-v1.1.12.md`；验收：`docs/acceptance.md` §13；决策：根 `DECISIONS.md` D19
- 证据：`_scratch/engine-104-2026-10-08/`（换装/关于卡/工具卡/MCP 页/新增/删除截图）
- 资产暂存：`F:\workspace\pi-104\`（pkg 原始安装树、pi-apk 装配树、pi.tgz、probe*.mjs、assemble.js/closure.js）
- issue：`ISSUE-079`（已修 PASS，残余 B12）、`ISSUE-080`（首版落地，残余 B11）

---

## phase-89（2026-10-08）— 设计稿组件级对齐第一期（v1.1.13 / 125）

### 起因（如实）

用户验收后指出「**当前 UI 与设计方案对比存在大量错误问题**」。复核确认：此前 phase-87 只做到
「令牌 + 背景/纹理特效 + 部分结构」，把 `00-MASTER-INDEX` §2 明写的**组件级形态**（团队按键 / MCP 工具卡 /
引擎栏动作组 / MCP 三页 / 14 组设置树 / 每套主题的显著组件）以「像素级还原不承诺」为由排除
⇒ **是本方的范围收缩疏漏**，不是用户误解。本轮按设计稿与 22×10 渲染图逐项整改。

### 实现（代码）

1. **顶栏**（`ui/chat.dart` + `chat_page.dart`）：第 1 行新增 `👥 智能体团队 (N)`（`_showTeamSheet`，
   三角色 = 主调度/工具执行/自检探针，状态取真实运行态）；路径在手机窄屏也显示；第 2 行指标改为设计顺序
   `上下文 x% · $y · n 条`；移除顶栏里的自检回执（设计里它在引擎栏）。
2. **工具卡**（`PiToolCallCard`）：`mcp__<server>__<tool>` 拆为 `[MCP] server · tool`；徽标改「耗时 ✓」；
   折叠态加一行结果摘要。
3. **引擎栏**（`ui/engine_page.dart` + `mcp_manager.dart`）：`mcpConfigured`（pihome/mcp.json 快读）+
   `mcpActive`（`pi mcp list --json` 惰性探测，state 正常数）；已加载卡片显示 `MCP 活跃节点 ×N`。
4. **主题签名组件层**（新增 `ui/theme_signature.dart`，`PiSignatureStrip` + `PiFacts`）：18 种形态枚举
   （bento/swiss/glass/brutal/giant/flat/elev/soft/oled/hero/glossy/chapter/kpi/dense/memphis/win95/vu/mono）
   映射 22 套主题；接入引擎栏签名板（`PiThemeBoard.facts`）与手机设置页顶部。**数据全部真实**，
   设计稿里的「18.4% / 28 次 / 0.18ms」等演示遥测一律不落实现（趋势改为真实阈值下的 GROW/WATCH/ACT）。
5. **MCP 三页重做**（`ui/mcp_page.dart`）：hub（标题「MCP 服务器管理」+「＋ 添加 Server」+ 卡片形态
   名称/`命令:`或`URL:`/`暴露策略:`/状态徽标 + http 徽标；项目级只读与 CLI 原文收进「诊断信息」折叠区）；
   drawer（`showModalBottomSheet`，字段逐字对齐：服务器标识 / 执行命令（Command）/ 命令行参数（Args）/ 工具暴露等级；
   主按钮「保存并重启引擎生效」→ 真实 `stop()+start()`）；oauth（`_OAuthDialog`：🔑 + 设备码大号展示 +
   复制验证码 + 打开浏览器）。
6. **原生能力**（`MainActivity.kt`）：新增 `pipocket/storage.openUrl` → `ACTION_VIEW` 拉起浏览器；
   Dart 侧 `McpManager.openInBrowser`，失败降级为「链接已复制」。
7. **设置页两级树**（`settings_page.dart`）：取消「仅 ≥1000dp 才双栏」的限制 ⇒ 手机竖屏也渲染左导航
   （128 / 200 / 248 三档宽度 + 窄档小字号）；分组标题改「MCP 协议生态」；手机/竖屏顶部插入签名模块条。
8. **稳定性**：`McpManager._run` 加**双层超时**（`runCli` 自身 kill + `Future.timeout`）——
   真机出现「CLI 未返回 ⇒ 页面 `_busy` 永久置灰、按钮点不动」。

### 真机证据

- 平板：顶栏两行（团队 3/路径/指标）✅；工具卡 `bash · {…} · 0.0s ✓` + 摘要 ✅；
  引擎栏签名板 **01 便当 / 17 Win95 标题栏 / 20 VU 表头** 三形态 ✅；MCP hub + 添加菜单 + drawer ✅。
- 手机（新装 v1.1.12 → v1.1.13）：顶栏两行 ✅；**设置两级树** ✅；顶部签名模块（PiPoC CHAPTER 01）✅；MCP hub ✅。
- 证据目录：`_scratch/design-gap-2026-10-08/`、`_scratch/phone-2026-10-08/`。

### 未验证 / 残余（登记 TODO A13）

- `00-MASTER-INDEX` §3 的 **220 张渲染图未逐张比对**（本轮按 §2 + 各主题签名列整改）。
- 其余 15 种签名形态未逐套真机截图（同一代码路径，已验 3 种）。
- OAuth 真实端点未验（离线无 OAuth MCP）。
- 手机端 MCP 页置灰问题已加护栏，**待复验**。
- `*_tablet_portrait` / `*_phone_landscape` 两类视口未逐屏核对。

### 关联

- 交付：`releases/VERSIONS-v1.1.13.md`；验收：`docs/acceptance.md` §14；决策：根 `DECISIONS.md` D20
- 设计依据：`UI-Design-Gemini/00-MASTER-INDEX-DESIGN-SYSTEM.md` §2/§3、22 篇主题文档、`renders/`

---

## phase-90（2026-10-08）— 设计稿组件级对齐第二期（v1.1.15 / 127）

### 方法

`UI-Design-Gemini/renders/` = **10 类视口 × 22 套风格 = 220 张**。本轮以 **bento 全套 10/10** 为基准逐张比对
（`tablet_wide_4pane` / `tablet_wide_engine` / `tablet_portrait` / `phone_landscape` /
`phone_portrait_{chat,engine,settings,mcp_hub,mcp_drawer,mcp_oauth}`），抽出可实施差异后整改；
其余 21 套为「同结构 + 各自签名形态」，未逐张比对（残余登记 TODO A13）。

### 结构补齐（代码）

1. **引擎页首屏 = 主题签名 KPI 条**（`PiSignatureStrip` 提到引擎页 children 首位）——设计稿三个视口都有。
2. **会话右栏的「风格特色组件」改为签名条**（原先 `PiThemeBoard` 主题身份板与运行时卡信息重复）；
   `PiThemeBoard` 变为孤儿类 ⇒ 已删除（`theme_effects.dart` 只留背景/纹理层）。
3. **签名模块支持「标题 / 大值 / 副行」三行结构**（`_tile(sub:)`）：`assetVersion 7`、`内置工具集`、
   `当前工作区`、`已连接` 等副行全部取真实值；`PiFacts` 增加 `assetVersion`。
4. **平板四栏第 2 行指标改带标签胶囊**（`PiChatTopBar.chipsMetrics`）：`上下文 0%` / `$0.00` / `0 条`；
   手机竖屏保持 `0% · $0 · 0 条` 纯文本（两种视口写法不同，按稿区分）。
5. **工具卡**：平板徽标 `执行成功 · 0.0s ✓`（手机 `1.7s ✓`）；MCP 卡正文加 `入参: {…}` 行。
6. **会话栏右上角**由纯图标改为「＋ 新建」文字按钮（`PiPrimaryButton`）。

### 真机缺陷（两个，均已修并复验）

1. **release 整页空白**：`PiSignatureStrip` 用 `Row(crossAxisAlignment: stretch)`，而它挂在 `ListView`
   （高度无界）⇒ build 期抛 unbounded height；**release 不画红屏**，引擎页内容区全白。
   去掉 stretch 后正常。已写 `LESSONS.md` **L24** + `TROUBLESHOOTING.md` Runbook「release 版整页空白」。
2. **手机 MCP 页按钮置灰**：根因不是代码超时，而是**手机资产仍是 assetVersion 5**（v1.1.9 时代残留）
   ⇒ `pi mcp list` 永不返回。手机侧重装资产（设备 5 → 内嵌 7）后页面恢复，「添加 Server」菜单可弹出；
   `McpManager._run` 的双层超时护栏保留为防御（防再次出现「点了没反应」）。

### 交付与版本

- 先出 v1.1.14/126，构建后即发现缺陷 1 ⇒ **升版重建 v1.1.15/127**，并删除被取代的 v1.1.14 产物
  （同一版本两个哈希会破坏「逐字节哈希」对账纪律）。
- pipoc 72,176,402 B sha256 `30904b04…0c3c`；pipog 72,164,530 B sha256 `9020f75e…39fc`；两机均已覆盖安装。

### 未验证 / 残余

- 其余 21 套风格 × 10 视口 = 210 张渲染图未逐张比对。
- 18 种签名形态实测 4 种（便当 / Win95 / VU / 章节）。
- OAuth 真实端点未验。
- 手机端未跑完整工具调用回归（本轮只验到 MCP 页可操作 + 引擎页渲染）。

### 关联

- 交付：`releases/VERSIONS-v1.1.15.md`；验收：`docs/acceptance.md` §15；规则：[LESSONS.md](../../LESSONS.md) L24、
  [TROUBLESHOOTING.md](../../TROUBLESHOOTING.md)「release 版整页空白」；待办：根 `TODO.md` A13

---

## phase-91（2026-10-08）— 手机侧全量回归收尾（v1.1.16 / 128）

### 为什么这一轮才做

v1.1.15 之前手机资产停在 **assetVersion 5**（v1.1.9 时代残留），`pi mcp list` 永不返回、MCP 页按钮置灰，
手机侧根本不具备「完整回归」的条件。v1.1.15 修掉资产后，本轮把手机侧整条链路一次跑完。

### 结果（全部真机）

| 项 | 结论 | 证据 |
|---|---|---|
| 引擎启动 | ✅ 运行中（按钮变「停止引擎」，pi 1.0.4 / assetVersion 7） | `phone-2026-10-08/22_crop.png` |
| 完整工具调用 | ✅ `echo phone-ok` → 工具卡 + 回执 + 助手回复 | `phone-2026-10-08/25_crop.png` |
| 工具卡窄屏写法 | ✅ `0.0s ✓`（原误用平板写法 `执行成功 · 0.0s ✓`） | `phone-2026-10-08/33_crop.png` |
| MCP UI 新增 | ✅ 抽屉填写 → 卡片「连接失败」+ 原始 60s 超时错误 | `phone-2026-10-08/30_crop.png` |
| MCP UI 删除 | ✅ 确认框 → 空列表（无残留） | `phone-2026-10-08/31/32_crop.png` |

### 代码改动（1 处）

`chat_page.dart` 工具卡 `dense:` 由 `metrics.compact` 改为 `metrics.compact || 宽度 < 700`
（判定同 `layout_breakpoints.dart`：宽度 < 700 ⇒ `PiDensity.phone`）⇒ 手机竖屏用窄写法、平板四栏用宽写法，
与两种视口的设计稿各自一致。

### 多风格结构抽样

把 `13-executive-dashboard` / `17-vaporwave` 的 `tablet_wide_4pane` 与 bento 基准并排比对：
**四栏结构完全同构**（会话栏(＋新建) / 聊天两行标头 / 工具卡 / 引擎栏「运行时·已加载(MCP 节点 ×N)·工作区·签名条·四按钮」），
差异只在主题 chrome（令牌 / 背景特效 / 签名形态）⇒ 220 张渲染图的剩余工作性质 = **逐套 chrome 核对**，
不是结构性缺口（登记 TODO A13 第三期）。

### 关联

- 交付：`releases/VERSIONS-v1.1.16.md`；验收：`docs/acceptance.md` §16；待办：根 `TODO.md` A13
- 证据：`_scratch/phone-2026-10-08/`（22~33）、`_scratch/design-gap-2026-10-08/styles_4pane.png`

---

## phase-92（2026-10-08）— 18 种主题签名形态逐套真机扫描（无代码改动）

### 做法

用主题选择器把 18 种形态逐套切到真机，截取**引擎页首屏签名 KPI 条**区域，拼成 4 张对照图后逐张复核。
设备：手机（主，坐标已标定）+ 平板（坐标漂移，见下）。

### 结果：**18 / 18 形态真机 PASS**

新增验证的 10 种：`swiss`(02 0 圆角+网格底) / `glass`(03 半透) / `brutal`(04 粗描边+硬投影) /
`giant`(05 超大字号) / `flat`(06 零投影) / `elev`(07 多层软阴影) / `soft`(08 双向微阴影枕垫) /
`oled`(09 真黑+磷光绿读数) / `glossy`(11 光泽药丸) / `memphis`(16 贴纸+斜纹+2×2)。
另有 4 种（`hero`/`kpi`/`dense`/`mono`）同批确认，此前 4 种（`bento`/`win95`/`vu`/`chapter`）已在 v1.1.13/v1.1.15 确认。

### 过程发现（坐标纪律）

- 手机选择器 2 列网格：未滚动行距 ≈328px（列 x 376/1058，首行 y 1074）；一次 1500px 上滑后
  13=(376,1224)、14=(1058,1224)、22=(1058,2780)；`外观` 导航 ≈(260,2329)，`选择主题` ≈(1060,900)，`✕` ≈(1312,530)。
- **平板坐标因新增「MCP 协议生态」导航项而漂移**（左导航列实际在 x≈500–900，rail 在 x≈20–150），
  旧坐标 (304,·) 落在两者之间的空白 ⇒ 平板扫描失败，改由手机完成。**登记为经验：导航项增删后必须重新标定坐标。**

### 关联

- 证据：`_scratch/signature-sweep/README.md`（含 18 形态对照表与拼图清单）
- 验收：`docs/acceptance.md` §17；待办：根 `TODO.md` A13（第三期：220 张渲染图逐张 + OAuth）

---

## phase-93（2026-10-08）— 用户实测四类 UI 问题修复（v1.1.18 / 130）

用户带批注截图（v1.1.12，仅用于指明区域）反馈四类问题，逐条落地：

### 1. 底边被系统导航条遮挡（红圈）——**根因级修复**

`main.dart` 的 body 是 `SafeArea(top: true, bottom: false, ...)`：页面内容一直画到系统导航条下方，
又没有任何 `viewPadding.bottom` 补偿 ⇒ 平板三键导航条压住最后一排按钮（聊天右栏的「停止引擎」、
引擎页/设置页底部），且滚不到底。修复：**背景仍全屏铺满，页面内容让出 `MediaQuery.viewPadding.bottom`**。
验证：`_scratch/ui-fix-2026-10-08/04_pane_bottom.png`（四按钮全在导航条上方可点）、`02_bottom_s.png`（引擎页底）。

### 2. 当前会话缺少设计稿同款突出显示（黄圈）

对照 `bento_tablet_wide_4pane.png` 的会话栏裁切（`render_sessions.png`）：设计为**卡片** +
当前项**左侧强调条** + 主题高亮底 + 卡片内「工作区 · <cwd>」行。
实现：会话由透明行改卡片；当前项 = `dark ? bgBubble : accentSoft` 底 + 强调描边 1.4 + **左侧 5px 强调条**
（`Stack` + `Positioned`，避开「无界高度里用 `CrossAxisAlignment.stretch`」的 L24 陷阱）+ 加粗标题 + 工作区行。
验证：`05_crop.png` / `07_crop.png`。

### 3. 聊天页引擎栏「完全错误」（绿圈）

对照 `render_enginepane.png`：设计为「运行时 / 已加载(`MCP 节点 ×N`) / 工作区 / **主题签名条** / 四按钮」。
用户截图（v1.1.12）里的**主题身份板**（PiPoC 暖白典雅 + 色板 + pi版本/Node/工具/上次自检）**已于 v1.1.15 删除**；
本版真机复核现网结构与设计一致（`01_chat_s.png`、`04_pane_bottom.png`）。

### 4. 表头数据条（引擎页 + 设置页）

引擎页 v1.1.15 已有；本版把设置页签名条从「仅手机（宽度<1000）」放开到**所有宽度**。
验证：`08_top_s.png`（平板设置页顶 = PiPoC 章节条 + 会话 5）。

### 5. 紫圈（图标未按主题深色处理）——**未复现，回问用户**

顶栏图标走 `PiIconButton` → `PiTokens.text2`（主题感知）；浅色 PiPoC 与深色 PiPoG 实测对比正常
（`09_header.png`：白标题 + 浅灰图标）。**不猜、不假装修好** ⇒ 登记 TODO A14，请用户在 v1.1.18 截图上指认。

### 版本与闸门

- v1.1.17/129 为中间构建（会话配色继续调整后即被取代，产物删除），最终 **v1.1.18/130**
  （pipoc 72,176,630 B sha256 `c38110a2…25fb`；pipog 72,164,758 B sha256 `22b3cd26…f3bb`），两机已安装。
- `dart analyze` 0 问题；逻辑测试 27/27。

### 关联

- 交付：`releases/VERSIONS-v1.1.18.md`；验收：`docs/acceptance.md` §18；待办：根 `TODO.md` A14
- 证据：`_scratch/ui-fix-2026-10-08/`（含设计稿裁切 `render_sessions.png` / `render_enginepane.png`）







---

## phase-94（2026-10-08）— PiPoC 方案像素级对齐（v1.1.20 / 132）

用户要求像素级复刻并以 PiPoC 为样例批注，本轮按 `renders/pipoc_*.png` 逐条整改：

1. **官方方案专属签名形态 `telemetry`**：`theme_signature.dart` 新增遥测三格条
   （标题行 `<方案名> 遥测` + 右上 `N 智能体活跃`；三格 RPC 延迟 / APP 内存 / MCP 生态），
   `pipoc`/`pipog` 由 chapter/mono 改映射到 `telemetry`。数值**真实测量**：
   `EngineViewModel.rpcMs`（`rpc()` 往返 Stopwatch）、`rssMb`（`ProcessInfo.currentRss`）、
   MCP 活跃/配置数；设置页在同一次 `_loadSignatureFacts` 里测 `get_state` 往返。
2. **芯片**：`MCP 服务 ×N`（引擎页）/`MCP 节点 ×N`（引擎栏）改强调色实底 + 白字，为 0 不渲染；
   `信任已开启` 移到卡片标题行右侧。
3. **运行时行**：`maxLines:1 + softWrap:false + 值右对齐`（修折行）。
4. **输入区贴底**：底边距 14→4，回底入口移到输入框上方。
5. **头部/rail**：团队胶囊 + 强调色方块徽标（`file_copy_outlined` 复制图标）；rail 图标圆角方块容器。
6. **设置导航**：`MCP 协议生态` 加 `NEW` 徽标 + `(1.0.4)` 副行。

- 交付：v1.1.19/131 为中间构建（产物删除），最终 **v1.1.20/132**，两机已安装。
- 闸门：analyze 0；逻辑测试 27/27。
- 口径：演示遥测不落实现（D20）——RPC 延迟/内存/MCP 显示真实值（388–849ms / 354–358MB / —）。

### 关联

- 交付：`releases/VERSIONS-v1.1.20.md`；验收：`docs/acceptance.md` §19；决策：根 `DECISIONS.md` D20
- 证据：`_scratch/pixel-2026-10-08/`（`compare_chat.png`、`cmp_engine.png`、`03_top.png`）


---

## phase-95（2026-10-08）— 修「聊天输入框未贴底」（v1.1.21 / 133）

- 用户实测：聊天页输入框没有贴底。对照 pipoc_tablet_wide_4pane.png 确认属实：
  真机输入框下方多出 ≈ 一个系统导航条高度的空白。
- 根因：**底部让位被算了两遍**。v1.1.18 为修「最后一排按钮被导航条盖住」，在 main.dart body 外层
  加了 Padding(bottom: MediaQuery.viewPaddingOf(context).bottom)；而聊天页输入区自身还有一层
  SafeArea（默认再消费一次 MediaQuery.padding.bottom）⇒ 输入框被上推 2× 导航条高度。
- 修复：chat_page.dart 输入区那层改为 SafeArea(top: false, bottom: false, child: …)；
  底部让位只保留全局一处（引擎页/设置页无嵌套 SafeArea，不受影响）。
- 验证：_scratch/pixel-2026-10-08/composer_gap_fixed.png（上=渲染图 / 下=真机）——
  输入框与提示行之下只剩系统导航条；引擎页/设置页底部仍可点（v1.1.18 修复未回退）。
- 交付：pipoc 72,180,578 B sha256 4d9980ff…1388；pipog 72,168,706 B sha256 2c549e05…b5a0。

---

## phase-119（2026-10-09）— F2 工具暴露管理（ISSUE-082；v1.2.1 / 190）

- 用户指令「完全了解项目进度，先进行F2」；承接 2026-10-09 的真机实验定案（MCP **4 级** exposure + `toolExposure`）。
- 源码回源（本机解包 `pi.tgz`，`_scratch/pi-dist-inspect-2026-10-09/`）：
  `core/mcp-servers.js:37-39,126-136,141-159`（4 值 + `codemode-deferred` 别名 + 精确名/通配式解析顺序 + 校验）；
  `extensions/mcp/config.js:36,64-82,123-147,181-193`（两级文件 + 覆盖型条目 + 写回语义 + 缩进保留）；
  `extensions/mcp/cli.js:212-225,369-376`（**无** `--tool-exposure`；`list --json` 的 `toolExposure` 是反推值）。
- 实现：`mcp_config.dart` 纯函数（`McpFileEntry`/`mcpFileEntries`/`setMcpExposureIn`/`setMcpToolExposureIn`，
  失败闭合）；`settings_manager.dart` 归口（只写全局文件）；`ui/mcp_page.dart` 暴露策略抽屉
  （服务器级 4 级 + 工具级覆盖增改删，保存直写 + 重启引擎）；`McpServer.overridePath` 支持「有项目级覆盖 ⇒ 只读」。
- 闸门：`dart analyze` 0；逻辑测试 **28/28 文件**（`mcp_config_test` +44 断言）；单包构建 `√ Built … (68.9MB)`；
  产物 72,229,526 B sha256 `CB074D30…086B7B`（与 v1.2.0 不同）；平板覆盖安装数据保留。
- 真机：新增探针 HTTP 服务器 → 抽屉改 `deferred` + 覆盖 `special_tool=hidden` → 保存重启后卡片
  `deferred · 工具级覆盖 ×1`；**`pi mcp list --json` 回显 `"exposure":"deferred"` + `"errors":[]`**（pi 校验通过）；
  重开抽屉覆盖仍在（持久）；保存按钮变 disabled（`_dirty` 正确）。验完删除探针服务器（回到未配置）。
- 坑：**软键盘弹出时 `uiautomator dump` 坐标与截图错位 ≈320px** ⇒ 有 IME 时必须截图量测互校。
- 交付记录 `releases/VERSIONS-v1.2.1.md`；证据 `_scratch/f2-verify-2026-10-09/README.md`。

---

## phase-120（2026-10-09）— F3 会话命令面补齐 `/import` + `/tree`（ISSUE-083；v1.2.2 / 191）

- 回源（`_scratch/pi-dist-inspect-2026-10-09/`）：`core/slash-commands.js:5,9` 有 `tree`/`import` 两个内置命令；
  RPC 33 命令表**没有**同名命令，但有 `get_tree` / `get_entries` / `get_fork_messages` / `fork` / `switch_session`；
  **`navigateTree` 只经 `commandContextActions` 给扩展**（`modes/rpc/rpc-mode.js:240-248`）⇒ TUI 的「就地切分支」不可达。
- 实现：`session_files.dart`（纯 Dart：`parseSessionHeader` / `importTargetPath`（slug + 重名 -2…）/ `summarizeSessionTree` +
  `sessionTreeText`）；`session_manager.dart`（`importSessionFile`：校验 → 落位 sessions 目录 → `switch_session` → 工作区链路同步；
  `treeOverview`）；`local_commands.dart` + `chat_page.dart`（两条零 token 本地命令）。
- 闸门：`dart analyze` 0；逻辑测试 **29/29 文件**（新增 `session_files_test`，46 断言）；单包构建；
  产物 72,237,550 B sha256 `5486018E…818874`（与 v1.2.1 不同）；平板覆盖安装数据保留。
- 真机：`/tree` 空会话 `2/1/0/2`；导入手工构造的含分叉 fixture ⇒ `/tree` `4/2/1/3/1`、会话上屏（3 条）、`$0.00`；
  `/import` 不存在文件 ⇒ 可读回执；跨工作区导入（header.cwd=`/sdcard/Download`）⇒ 头部路径与回执「（已同步）」均命中；
  会话列表置顶可见；验完删除探针会话 + `/sdcard` fixture（设备还原）。
- 坑（可复用）：`adb shell input text` 的空格必须写 `%s`；平板导航是左侧 rail（x≈95）而非手机底部导航（y≈2924）；
  `input keyevent 66` 可当发送键。
- 交付记录 `releases/VERSIONS-v1.2.2.md`；证据 `_scratch/f3-verify-2026-10-09/README.md`。

---

## phase-121（2026-10-09）— F4 资源管理 UI（ISSUE-084；v1.2.4 / 193）

- 回源（`_scratch/pi-dist-inspect-2026-10-09/`）：技能 `<pihome>/skills/**/SKILL.md`（含 SKILL.md 的目录即根；
  name `^[a-z0-9-]+$`、description 必填）、提示模板 `<pihome>/prompts/*.md`（非递归、名称=文件名、frontmatter
  description/argument-hint）、主题 `<pihome>/themes`（消费方 TUI ⇒ 对 RPC 宿主生效性 UNKNOWN）。
- 实现：`resource_catalog.dart`（从 pi `get_commands` 分拣 skill/prompt；主题文件名→条目，**传 dir 才给路径**）+
  `ui/resources_page.dart`（三节清单 + 原文抽屉 + 空态 + 主题节标注）+ 设置页「扩展与技能」组入口。
- 闸门：`dart analyze` 0；逻辑测试 **30/30 文件**（新增 `resource_catalog_test`，39 断言）；单包构建；
  产物 72,248,402 B sha256 `6536A7FF…73FCC4`；平板覆盖安装数据保留。
- 真机：经设置页 `skills`/`prompts`/`themes` 路径列表注入 `/sdcard` 样例（release 包无 `run-as`，私有目录从 adb 不可达）
  ⇒ 资源页 1/1/1 逐条对应、原文抽屉可读、清空后空态正确；验完列表回 0 项 + 样例删除（设备还原）。
- **真机发现并修复的缺陷**：v1.2.3 主题条目跨目录时回落成 `<pihome>/themes/…` **假路径**（文件实际在
  `/sdcard/Download/f4themes/`）⇒ `themeEntriesFrom(..., dir:)` 按实际目录填路径，未传 dir 则 `path=null`；
  v1.2.3/192 作废为**中间构建**、产物删除（处置同 v1.1.14/126）。
- 交付记录 `releases/VERSIONS-v1.2.4.md`；证据 `_scratch/f4-verify-2026-10-09/README.md`。

---

## phase-122（2026-10-09）— F5 输出侧图片渲染（ISSUE-085；v1.2.5 / 194）

- 回源定范围（功能书 §6.1:588-592 + `_scratch/pi-dist-inspect-2026-10-09/`）：分类器 = codemode 内
  `models.classify()`；图像 = codemode 内 `models.generateImages()`；虚拟模型 = 扩展 API `registerVirtualModel()`
  ⇒ 三者 App 侧不可直接做（只消费结果）⇒ 真缺口 = **输出侧图片渲染**（输入侧 attach.dart 早已具备）。
  图片块形状：`{type:"image",data,mimeType,note?}`（`tools/…/read.js:27,38,105`）。
- 实现：`chat_reducer.dart`（新增 `PiImagePart`/`ChatBlock.images`；content `case 'image'`；历史 + 实时两条工具结果路径
  都提取图片；`contentText` 刻意不加 `[图片]` 占位——它参与用户回显去重）；`ui/chat.dart` 新增 `PiImageStrip`
  （限高、失败可见、>8MB 只说明、点图放大）；`PiToolCallCard` 增 `images`（折叠态可见）；`chat_page.dart` 接块分派与用户气泡附图。
- 闸门：`dart analyze` 0；逻辑测试 **30/30 文件**（`chat_reducer_test` +16 断言）；单包构建；
  产物 72,280,826 B sha256 `70440E1E…D9F5F`；产物复核（双次哈希 + zip 校验）按 AGENTS §5.2 新规执行；平板覆盖安装数据保留。
- 真机 A/B（**零真实调用**：假 key + 设备本地 mock，让 pi 真调 `read` 读 PNG ⇒ 真实 image 块会话，再用 F3 的 `/import` 导入）：
  v1.2.4 只见 `Read image file [image/png]` 文本、无图；v1.2.5 图片渲染 + caption + 放大；`$0.00` 全程未变。
- 设备已还原：两个探针会话删除（用户会话逐条仍在）、`/sdcard` fixture 删除、工作区切回、mock kill、临时件清理。
- 交付记录 `releases/VERSIONS-v1.2.5.md`；证据 `_scratch/f5-verify-2026-10-09/README.md`。

---

## phase-123（2026-10-09）— F6 Pi Packages 选型 + 安全评估（ISSUE-086；v1.2.6 / 195）

- 安全评估（回源 `_scratch/pi-dist-inspect-2026-10-09/`）：落点 `<agentDir>/npm`（与 `auth.json` 同处私有目录，
  `package-manager.js:1730-1741`）；`install … --prefix … --legacy-peer-deps` **无 `--ignore-scripts`**（`:1525`）⇒
  安装即执行依赖包脚本；扩展在 pi 进程内加载（`:1506-1509`）⇒ 与引擎同权限；包类型 extensions/skills/prompts/themes。
- 选型：按「真实缺口 / 数据包 vs 代码包 / token 增量 / D16 / 沙盒可行性」五判据逐条给结论 —— **本批不预装任何第三方包**；
  三项列「待评」（`pi-web-access`、`rpiv-ask-user-question`、`rpiv-todo`）⇒ RESEARCH **R17** + **U14**。
- 代码（唯一改动）：`settings_page.dart` 安装确认框加四行安全提示 + 按钮「我已了解，安装」。
- 闸门：`dart analyze` 0；逻辑测试 30/30；单包构建；产物 72,280,350 B sha256 `0641E481…486B6`；
  **产物复核按 AGENTS §5.2**（双次哈希 + zip 校验）；平板覆盖安装数据保留。
- 真机：确认框逐字显示四行提示（截图 + uiautomator 结构）；**点取消退出、未执行安装**（`packages` 仍 0 项、无 node 进程）。
- 交付记录 `releases/VERSIONS-v1.2.6.md`；证据 `_scratch/f6-verify-2026-10-09/README.md`。

---

## phase-124（2026-10-10）— A5 会话类 RPC 成功位 + A1 真机收尾（v1.2.7 / 196）

- **A5（ISSUE-075 同族）**：`exportHtml` / `forkPoints` / `forkFrom` / `cloneSession` / `renameCurrent` 五处补
  `_ensureRpcOk`（`export_html` / `get_fork_messages` / `fork` / `clone` / `set_session_name`），**先校验后副作用**；
  修掉「导出/克隆/分叉/改名失败仍弹成功」「forkPoints 失败被说成没有可分叉消息」五类假成功。
  调用点本来就有 catch+toast/snackbar ⇒ 未改 UI。契约测试 +19 条断言，全量 30/30。
  真机（停引擎）：克隆「克隆失败：引擎未运行」、导出「导出失败：引擎未运行」；验证后引擎恢复。
- **A1（ISSUE-068 收尾）**：空会话首条实跑成功（`A1CHECKOK`，无 410）；出厂默认留空已生效；
  根因复核 `model-resolver.js:40` = `"opencode-go": "kimi-k3"` ⇒ 内置默认表过期根因随换代消除；**1 次真实调用 <$0.01**。
- 闸门：analyze 0；逻辑测试 30/30；单包构建；产物 72,280,498 B sha256 `6CE5DA19…B839AE`（双次哈希 + zip 校验）；平板装机 1.2.7。
- **设备状态（如实）**：A11 手机侧 22 套主题复核做到「主题 02」即被用户取走手机 ⇒ 手机实装 v1.2.6、主题停在 02，
  03–07 那批是否已应用 = **UNKNOWN**，待回退到 21 并续做。


---

## phase-125（2026-10-10）— ISSUE-087 工具卡失败态徽标（+ A12 残余/B11 引擎级验证；v1.2.8 / 197）

- **方法（零成本，L36 再复用）**：设备本地 **stdio MCP 服务器**（`server.mjs`，只暴露 `echo_text`）+ 假 key mock 驱动工具调用；
  配置写在**临时 agent 目录**的 `mcp.json`（**不碰用户 MCP 配置**），再用 F3 的 `/import` 把真实会话回放到 App。
- **引擎级结论（FACT）**：`exposure=direct` ⇒ pi 走完 `initialize → notifications/initialized → tools/list → tools/call`（回执 `MCPMOCK:A12PROBE`）；
  `exposure=hidden` ⇒ 仅 `initialize`，**不再 list/call**，模型调用得到 `Tool … not found` + `isError:true`
  ⇒ **B11「进程级启停」语义坐实**（hidden = 从模型可见面移除，不是杀进程）⇒ ISSUE-080 该条残余关闭。
- **App 侧（FACT）**：真实工具名 `mcp__mcpmock__echo_text` 渲染为 `⚡ [MCP] mcpmock · echo_text` + **`入参: { "text": "A12PROBE" }`**。
- **顺带挖出真缺陷 ISSUE-087（FACT）**：那份 `isError:true` 的会话卡片徽标却是绿色「执行成功 · 0.0s ✓」——
  `ChatBlock.isError` 被 reducer 正确记录，但 **UI 从不读它**（`ui/chat.dart` 的 `_badge()` 硬编码成功分支、`chat_page.dart` 未传参）。
  修复：`PiToolCallCard` 增 `isError`，失败分支在成功分支前渲染 `执行失败 · <secs> ✗`（`t.errText`/`t.errBg`）；页面传 `isError: b.isError`；
  新增 `tool_error_badge_test.dart`（11 条契约断言）⇒ 逻辑测试 **30 → 31 文件**。
- **真机 A/B（FACT）**：同一 hidden 会话 v1.2.7 显示「执行成功 ✓」⇒ v1.2.8 显示「**执行失败 ✗**」；direct 会话仍「执行成功 ✓」（无回归）。
- 闸门：analyze 0；逻辑测试 31/31；单包构建；产物 72,280,418 B sha256 `8651422E…CD1B26`（双次哈希 + zip 校验）；平板装机 1.2.8。
- 设备还原：4 个探针会话删除（用户会话仍在）、`/sdcard` fixture 删除、mock kill、临时件清理、工作区切回。
- 交付记录 `releases/VERSIONS-v1.2.8.md`；证据 `_scratch/a12-mcp-probe-2026-10-10/`。


---

## phase-126（2026-10-10）— ISSUE-088 带附图重复气泡修复 + B12 图片附件真机 + F5 图像生成能力判定（v1.2.9 / 198）

- **用户授权花费**（「可以花钱，继续」）；本轮**真实调用 2 次**（各 <$0.01），其余零成本。
- **先决侦察（零成本，FACT）**：临时 agent 目录 + 三家**假 key** + RPC `get_available_models` ⇒ 35 模型能力矩阵：
  `type` **全部 `chat`**（**无 `image`/`classifier`**）⇒ **F5 的 codemode 图像生成/分类器受「能力/凭证」阻塞，不是预算**；
  视觉模型清单与 `inputLimits.images.resize`（max 2000×2000 / **4.5 MB** / jpegQuality 80）一并拿到。
- **B12 图片附件 PASS（FACT）**：`+` → 文件选择器 → 芯片 → 发送 → 视觉模型回复**图内文字**
  （两轮分别回 `MCP mcpmock · echo_text`、`0:54 10月10日 周六`，均只存在于附图内）；用户消息图片渲染成缩略图 + caption。
  顺带证实设置页「附件输入已排期到批次3」的文案**过时**（入口早已可用）。
- **ISSUE-088（真机发现）**：带附图消息出现**两条气泡**。根因 = 回显去重是**精确文本比对**，而 pi 会追加
  `[Image: original … ]` 归一化注记 ⇒ 失配 ⇒ 引擎那条被当新消息吸收。
  修复 = `_matchPendingEcho()`（精确优先；仅在追加段为 `[Image: …]` 时前匹配）+ 7 条断言（含 2 条负例）；31/31 全绿。
  **A/B**：v1.2.8 双气泡 ⇒ v1.2.9 单气泡。
- 闸门：analyze 0；31/31；单包构建；产物 72,280,750 B sha256 `2903E147…8765D5`（双次哈希 + zip）；平板装机 1.2.9。
- 交付记录 `releases/VERSIONS-v1.2.9.md`；证据 `_scratch/paid-round-2026-10-10/`。


---

## phase-127（2026-10-10）— B15 compact 诊断开关 UI 化 + A3 收尾（v1.2.10 / 199）

- **B15**：`SettingsManager.setDiagCompactFrames()`（写 `engine_args.json` **顶层键**、关删除、不碰 `args`）+
  「设置 → 压缩与重试」开关（注明重启引擎生效）⇒ 用户在 App 内即可开诊断面（此前 release 版 adb 不可写 ⇒ A3 卡死）。
- **过时文案更正**（设置→图片）：删掉「附件输入属 ISSUE-010 余项、批次3后排期」（B12 已证可用），改为如实说明 + 收图上限。
- **测试**：新增 `diag_switch_test.dart`（13 条跨层契约断言）⇒ 逻辑测试 **32/32**。
- **A3 收尾（FACT）**：合成 30.6k token 会话经 `/import` 导入 → 手动压缩 → 引擎日志诊断帧给出
  **请求→首帧 12.68 ms**、**请求→完成 7,206 ms（7.2 s）**；**未复现 stall**。对照 v1.2.9 无诊断面时 App 侧完全无痕
  ⇒ 解释 ISSUE-061「abort 无痕」。**未做**：跨供应商对照、abort 样本、response 帧的 `elapsedMs`。
- 闸门：analyze 0；32/32；单包构建；产物 72,281,154 B sha256 `6157A7A5…249A`（双次哈希 + zip）；平板装机 1.2.10。
- 花费：本批 2 次真实调用（各 ~30.6k 输入）≈ **$0.004**，远低于 $0.1 上限。
- 设备还原：诊断开关关回 OFF、**自动压缩复原 ON**（中途误点已修正）、引擎强制重启使配置生效、探针会话与 25 个临时文件删除。
- 交付记录 `releases/VERSIONS-v1.2.10.md`；证据 `_scratch/a3-diag-2026-10-10/`。


---

## phase-128（2026-10-10）— ISSUE-089 脱敏漏口修复 + A3 另一半（v1.2.11 / 200）

- **ISSUE-089（FACT）**：真机跨供应商对照时，Kimi 429 与 opencode-go 429 的**原始错误文本**进了引擎日志/诊断帧/诊断包 ——
  里面带 `org-038d…`、`<ak-fcqugx…>`、`wrk_01M2…`，而旧脱敏只认 `sk-`/`Bearer`/JSON 凭据字段。
  修复：token 前缀族扩至 `sk|ak|pk|rk|api|key|tok|token`、新增平台标识符规则（`org|wrk|acct|…`，只留前缀）、`<id>`⇒`<***>`；
  测试 +11 断言（含 3 条负例）⇒ 32/32。
- **真机验证（FACT）**：导出诊断包 36,574 字节，三处真实标识 **0 泄露**、打码形态齐备。
- **A3 另一半（FACT）**：跨供应商 —— deepseek **成功 7,206 ms**；moonshotai-kimi **807 ms 429 余额不足**；
  opencode-go-qwen **1,039 ms 429 月度上限**；**中止样本** —— `aborted:true` / `Compaction cancelled`，**7,078 ms**，
  且**中止第一次有痕**（历史「abort 无痕」的可解释原因 = 诊断面未开）。
- **两条自我更正**：诊断帧**有** RPC response 行且**带 `elapsedMs`**；qwen 那次**确实发过请求**（是日志视图滞后）。
- 闸门：analyze 0；32/32；单包构建；产物 72,281,410 B sha256 `D39FDF5D…25F2`（双次哈希 + zip）；平板装机 1.2.11。
- 花费：≈$0.005 以内（1 次成功压缩 + 1 次中止；两次 429 未计费）。
- 设备还原：诊断帧 OFF、自动压缩 ON、探针会话 4 个删除、107 个临时文件清理、引擎重启。
- 交付记录 `releases/VERSIONS-v1.2.11.md`；证据 `_scratch/a3-cross-2026-10-10/`。


---

## phase-129（2026-10-10）— ISSUE-090 会话统计状态条 + 统计面板（v1.2.12 / 201）

- **需求**（用户附三张截图）：聊天输入框底部、与「Enter 发送 …」**同一行**加状态条，点开显示会话统计面板。
- **口径**（回源 `dist/modes/interactive/components/footer.js`）：用量按 `usage` 累加；缓存命中 = `cacheRead/(input+cacheRead+cacheWrite)`；
  时延类（模型用时/TTFT/TPS）**只能实时观测**（pi 不落时长）⇒ 历史会话显 `—`。需求截图自带算术已核：
  `1,296,748+401,350,400+688,483 = 403,335,631`、`401,350,400/402,647,148 = 99.7%`。
- **实现**：新纯模块 `usage_metrics.dart`（36 断言）；`chat_reducer` 加 `usage`/`liveStats` + 计时钩子 +
  **新增 `tool_execution_start` 处理**；`PiComposer.statsBar`（与 hintLine 同行）；`chat_page._statsBar()/_openStatsPanel()`。
- **真机（FACT）**：历史会话 `4 轮 · 52 步 · —` + `1.6M tok · 缓存命中 95.2%`，面板 1,621,621 tok 算术自洽；
  实时会话（1 次真实调用）`1 轮 · 1 步 · 4 tok/s`，模型用时 1 秒 / TTFT 802 毫秒 / TPS 4 tok/s；空会话全 0/—。
- 闸门：analyze 0；逻辑测试 32 → **33 文件**；单包构建；产物 72,292,054 B sha256 `87F9375B…8A78`（双次哈希 + zip）；平板装机 1.2.12。
- 花费：**1 次真实调用 ≈ $0.0002**（面板自证）。
- 设备还原：测试会话删除、搜索框清空、61 个临时文件清理。
- 交付记录 `releases/VERSIONS-v1.2.12.md`；证据 `_scratch/stats-ui-2026-10-10/`。


---

## phase-130（2026-10-10）— ISSUE-090 收口（手机副串 + 步口径）+ A10 横屏补测（v1.2.13 / 202）

- **ISSUE-090 收口（FACT）**：① 手机窄屏也显示副串 —— 改为**短副串** `1.6M tok · 95.2%`（省标签不省数值），
  新纯逻辑 `LiveStats.stripSecondaryShort` + 面板标签「轮次 · 步数（模型推进）」；② 「步」口径写进 UI（仍未与 pi TUI 逐字对齐，UNKNOWN）。
- **A10 补测（FACT，无代码改动）**：横屏视口 **2014 px**；折叠内层 280 px（112 dp）⇒ 死区 **13.9%**；
  **展开**态内层可见 **424 px**（内容 950 px = 380 dp，被视口截断）⇒ **可见 21.1% / 内容 47.2%**；
  行为判据：卡外起点回顶 ⇒ **4 锚点精确回到顶态**（1050/1545，两次复现）⇒ 「可正常回顶」成立（折叠态）。
  **未取得有效样本**：展开态行为判据（展开动作本轮未生效）、Test A（起点在卡内 ⇒ 外层零位移，两次起点都在卡外）。
- **踩坑回写**：横屏屏高 2136，沿用竖屏 `y=2400` 的 swipe 终点会越界触发 **home 手势**把 App 滑到桌面
  ⇒ 制造「一直回不到顶」的假象；与 ISSUE-076 方法学①同源，横屏下再次踩到。
- 闸门：analyze 0；33/33；单包构建；产物 72,292,154 B sha256 `9F8F67F9…137D`（双次哈希 + zip）；平板装机 1.2.13。
- 花费：**零真实调用**。
- 交付记录 `releases/VERSIONS-v1.2.13.md`；证据 `_scratch/a10-landscape-2026-10-10/`。


---

## phase-131（2026-10-10）— A6 立项：ISSUE-091「prompt 级失败不落引擎日志」（v1.2.13 / 202；无代码改动）

- **A6 完成（FACT）**：把 ISSUE-073 第一部分那条 `[未验证]` 用**本次会话的真实实验**补齐并**正式立项为 ISSUE-091**：
  - ① provider 429（Kimi 余额不足 / opencode-go 月度上限）在**诊断面关闭**时，完整 400 行引擎日志**零** compact/error 行；
  - ② 同一失败在**诊断面开启**时**只**以 Phase-4 诊断帧出现（`compaction_end … errorMessage=…` + `response … error=…`）；
  - ③ App 侧 RPC 失败（引擎未运行）本就不该落盘（App 抛异常上屏）。
- **新边界（本条是本次新增价值）**：诊断面 `_diagFrameTypes` **只覆盖 `compact`/`abort`**
  ⇒ **普通对话的 provider 失败即使开着诊断面也没有任何落盘路径** ⇒ 用户导出诊断包拿不到提示。
- **候选处置（未拍板）**：A 扩诊断帧类型到对话级失败（推荐先议：`response(success:false)` + `message_end(stopReason=error)`，
  小且复用 ISSUE-089 的脱敏；需按「仅失败帧」门控）；B 引擎日志记 prompt 级失败（与既有口径混流）；C 保持现状但写进用户文档。
- **阻塞 = 需要用户拍板**；代码侧无技术阻塞（`_diagFrameTypes` 就在 `engine_service.dart`）。
- **无代码改动 ⇒ 无版本变更**（当前交付仍 v1.2.13 / 202）；证据见 ISSUE-091 §6。


---

## phase-132（2026-10-10）— A10 补齐两个空白格（v1.2.13 / 202；无代码改动）

- **关键更正**：日志卡**一直是展开态**（展开跨重启保留）—— 上一轮「展开失败」是**标记文本识别错**（判据写成了 `收起日志`）。
  改用**内层卡高度判形态**（424 = 视口截断的展开态 / 280 = 折叠态 / 950 = 卡完整可见的展开态）后取得有效样本。
- **展开内层实测 = 950 px = 380 dp**（到底态直接量到）⇒ 「日志卡固定 dp」结论**由推导升为实测**。
- **Test A 成立（FACT）**：起点取到底态卡内 bounds `[308,134][3083,1084]`、swipe `(1696,656)→(1696,956)` ⇒
  **外层锚点与到底态全同 = 外层零位移** ✓。半个判据如实留白：该位置内层**无滚动空间**（950 px 全可见）⇒「内层真的滚了」未复现。
- **Test B 第三次复现**：卡外起点回顶 ×10 ⇒ 锚点精确回到顶态（`1050`/`1545`）⇒ **回顶在展开态同样成立**。
- 无代码改动 ⇒ 无版本变更；证据 `_scratch/a10-landscape-2026-10-10/a10-part5.ps1` + 各步 dump。


---

## phase-133（2026-10-10）— A12 残余补验：HTTP 通道 + OAuth 登录（v1.2.13 / 202，无代码改动）

- **方法（零成本，可复用）**：host 侧最小 **Streamable HTTP MCP 服务器** + **`adb reverse tcp:8899 tcp:8899`** ⇒
  设备侧获得真实 HTTP MCP 端点；**不碰用户 MCP 配置**（只写 `/data/local/tmp/u9probe/agentH/`），假 key + mock provider 驱动工具调用。
- **HTTP 通道（FACT）**：pi 1.0.4 走完 `initialize(protocolVersion=2025-11-25, capabilities={roots:{}}) → notifications/initialized
  → GET /mcp（405，**可容忍、非必需**）→ tools/list → tools/call（带 `_meta.progressToken`）→ DELETE`；
  会话文件 `MCPHTTP:A12PROBE` + `isError:false`。**配置形状**：`{"mcpServers":{"n":{"url":…,"exposure":"direct"}}}`（HTTP 无 `type` 字段）。
- **hidden 同语义（FACT）**：只 `initialize` + `DELETE`（无 initialized/list/call）；会话文件 `not found` + `isError:true`
  ⇒ **HTTP 与 stdio 的启停语义一致**。
- **OAuth（FACT）**：401 + `WWW-Authenticate(resource_metadata)` → RFC 9728 / RFC 8414 发现 → DCR 注册 →
  pi 打印 **PKCE(S256) + loopback redirect + state + resource** 授权 URL（随后 `OAuth callback timed out`，探针无浏览器回调，符合预期）。
  **App 侧印证**：`mcp_manager.dart:82` = `mcp login <name> --timeout 90`（Dart 120s 上限）+ 注释「复制授权 URL 兜底」+ `openInBrowser` ⇒ 设计匹配 pi 的阻塞行为。
- **未验证**：App UI 点击链路（需写用户 `mcp.json`，按纪律不做）；OAuth 成功态；实时链路。
- 无代码改动 ⇒ 无版本变更；证据 `_scratch/a12-http-2026-10-10/`（服务器脚本、host 日志、两份会话文件、设备侧探针脚本、README）。


---

## phase-134（2026-10-10）— A11 手机侧 22 套主题复核收官（v1.2.13 / 202，无代码改动）

- **手机升级**：OPPO PMA110 由 v1.2.6 / 195 覆盖升级到 **v1.2.13 / 202**（同签名、数据保留；关于卡实测 `PiPocket v1.2.13 (202) · pi 1.0.4 · node 26.4.0`）。
- **逐套截图（FACT）**：01–22 共 **22 张**，每套都走「dump 现算瓦片坐标 → 点按 → 关闭选择器 → 截图」（脚本找不到瓦片会打 FAIL，本轮 22/22 全 OK）。
- **自动化复核（FACT）**：`review_themes.py` → 非白比 16.0%–100%（**无空白页**）、**21 个互异主色签名** ⇒ PASS。
- **身份核对（FACT）**：选择器瓦片 `content-desc` 自带「编号/名称/明暗/英文名」⇒ **22/22 对上**；
  其中 13 套另有「应用后设置页 `App 主题（当前：X）`」直接证据。暗色 09/14/17/18/20 的非白 100% 且均值色与主题名一致。
- **还原（FACT）**：主题已还原为 **21 = PiPoC 暖白典雅**（设置页字段复检 ✓）。
- **未做（如实）**：拼图 / 22 宫格总览（平板那轮有）；「令牌 vs 渲染」差异清单（可选深化）；
  9 套的「应用后」字段当轮未同屏 ⇒ 其身份属**构造性证据**（瓦片 desc 定位）。
- 无代码改动 ⇒ 无版本变更；证据 `_scratch/a11-phone-themes-2026-10-10/`（README 含 22 行身份表 + 复核脚本）。


---

## phase-131（2026-10-10）— 平板端全量交付闭环：A19 残余收口 + 三处「实底强调块」按稿整改 + 功能面零成本回归（v1.2.14 / 203）

- **用户拍板（开工前）**：范围 = **C 全量交付闭环**（UI 残余 + 功能面复测 + 重打包覆盖 `releases/` + 十文档同步）；
  **有代码改动才升版出包**；花费**限定零成本**；三处实底强调块**按稿改**（先引擎栏徽标 + 22 暗变体，再批工具卡徽标）；徽标文案**保持「运行中」**。
- **A19 残余四笔（FACT）**：
  ① **18 aurora 已结案**（motif/glow 表现差异，不改码，回源 `ui-plan-18/README.md:63-73`）；
  ② **19 的「页头底 Δ40」定性 = `PiMotif.hazard` 顶部 56dp 警示斜纹带**（`theme_effects.dart:141-146`）在聊天页头透出，
     稿 4pane 未表现 ⇒ **机有/稿无 = chrome 差异**，非令牌缺陷；**20 = Δ6（公差内）**；
  ③ **22 pipog 暗变体**全元素比对完成（rail/pane/页头/输入/引擎栏页头 Δ0；发现 3 处不符 → 整改，见下）；
  ④ **选择器标定表**落盘（22 卡坐标 + 分段控件 438–478px）；并**更正**旧口径：分段控件坐标恒定，
     真实原因是「选中非官方主题时该控件被禁用」，非「滚动导致坐标失效」。
- **新发现并修复（三处同族 + 22 单色胶囊）**：稿里「π logo / 模型键 / 状态徽标（引擎栏『运行中』、工具卡『执行成功』）」
  是**同一套实底强调语义**（该套 `accent` + 对比字；官方 PiPoG = 白底黑字），实现却分走 `accent` / `okSoft` / `okSoft`。
  证据：稿侧 22 套扫描 **19 套 = 该套 accent**（04/15 为套内专色、22 白底）；工具卡 4/4 抽检命中。
  修复 = `tokens.dart` 注释扩充 + 新增 `chipBg`（`pipog && dark ⇒ #383838`），`engine_page.dart:1148-1161`、
  `chat.dart:729`、`chat.dart:1136-1162/1244-1262` 四处换用 `brandBg/brandFg/chipBg`；
  契约测试 `tool_error_badge_test` 随规则更新。**不变量**：非 pipog 主题三值等价 ⇒ 其余 20 套取值逐字节不变。
- **真机复验（FACT，P3→sRGB）**：19 徽标 Δ213→**Δ0**；20 Δ140→**Δ3**；21 Δ127→**Δ0**；22 徽标 Δ223→**Δ2**、
  模型键 Δ207→**Δ0**、胶囊 Δ25→**Δ0**；21/19 模型键·思考键·指标胶囊 **Δ0（无回归）**；21 工具卡徽标 → accent **Δ0**。
- **功能面零成本回归（FACT）**：`/tree` 空会话 `2/1/0/2`；`/import`×2（MCP 工具卡 + 图片）**跨工作区同步**成功；
  工具卡 `[MCP] mcpmock · echo_text` + **入参条** + 输出渲染；失败态 `执行失败 ✗` 不回归；
  ISSUE-090 统计条实时 `1 轮 · 3 步 · 4 tok` / 历史 `4 轮 · 52 步 · 1.6M tok · 95.2%`；
  会话七项菜单齐全 + 删除会话成功；MCP hub 页可达（空态正确）；**B15 诊断开关读写可用**（`false→true→false`，已还原关）；
  资源页三节渲染。**零真实调用**（除 §方法学第 6 条登记的 1 次意外调用，会话已删）。
- **整页走查（FACT）**：横/竖 × 引擎/会话/聊天/设置 + 6 个设置子页 + 资源页 = **24 张非白比全部 > 0**，无整页空白。
- **闸门**：`dart analyze` 0 / 逻辑测试 **33/33** / 单包前台构建 `√ Built 68.9MB` / 产物**三处同哈希**
  （releases = 构建镜像 = 设备拉回 base.apk `55278AE7…BA75`）+ 双次读取 + `zipfile.testzip()` / 装机 **1.2.14**。
- **新立项**：**ISSUE-092**（引擎栏「工作区」卡跨工作区操作后不刷新 = 显示陈旧，重启自证；+「切换会话是否应同步工作区」的 UNKNOWN）——**需拍板**。
- **设备还原（FACT）**：3 个探针会话删除、`/sdcard` fixture 清零、工作区切回 `pi agent/default`、主题 = **21 PiPoC 暖白典雅**、
  自动压缩/自动重试 ON、诊断帧 OFF、自动旋转恢复。
- 证据：`_scratch/tablet-closeout-2026-10-10/README.md`（总账）+ `shots/` + `crops/` + `tools/`；交付记录 `releases/VERSIONS-v1.2.14.md`。


---

## phase-132（2026-10-10）— ISSUE-092 修复：**切换会话即同步工作区** + 引擎栏「工作区」卡随之刷新（v1.2.15 / 204）

- **用户拍板**：「解决现有，问题切换会话应同步工作区」⇒ B 选 (a)，并一并修 A（卡片刷新）。
- **问题（FACT）**：① 跨工作区操作后引擎栏「工作区」卡保留启动时旧值（重启才正确）；
  ② `sessions_page._continue → SessionManager.switchSession` 只发 RPC、不同步工作区，而 pi 的 `switch_session`
  采用**目标会话头行 `cwd`** 重建 runtime ⇒ 页头工作区与引擎实际 cwd 可能不一致。
- **修复（4 文件）**：
  ① `session_files.dart` 新增纯函数 `workspaceToSync(headerCwd, currentPath)`（缺失/空白/同值 ⇒ null）；
  ② `session_manager.switchSession()` 在**成功位校验后、`sessionChanged++` 前**调 `_syncWorkspaceForSession(path)`
     （读目标会话头行 cwd → 写 `WorkspaceManager.setCurrentPath` + `EngineService.cwdOverride` + `_enteredPath`）
     ⇒ 单点覆盖会话列表点选 / 克隆分叉前切换 / 重命名流程；
  ③ `importSessionFile` 回执判据改用**切换前**的工作区（否则新同步逻辑会让「（已同步）」永远不显示）+ 幂等兜底；
  ④ `ui/engine_page.dart` 订阅 `sessionChanged`，新增 `refreshWorkspace()`（只重取工作区 + 该工作区会话数），`refresh()` 复用。
- **闸门**：`dart analyze` 0 / 逻辑测试 **34/34**（新增 `session_workspace_sync_test`：9 条纯函数 + 23 条接线契约）/ 单包构建 `√ Built 68.9MB` /
  产物三处同哈希 `383DBD30…0F84` / 装机 1.2.15。
- **真机 A/B（零成本；每阶段断言方向 + 归一化尾两段）**：① `/cd` default ⇒ 页头/卡片均 `pi agent/default` ✅；
  ② `/cd` Download ⇒ 均 `0/Download` ✅；③ **工作区 = Download 时切到 `pi agent/default` 组会话 ⇒ 两处同变 `pi agent/default`** ✅（修复判据）；
  ④ 还原 ✅（`op18`；目视 `op15_03_switch_to_default.png`）。
- **残余（未计 PASS）**：引擎**进程实际 cwd** 无零成本回读手段；`renameSession` 跨工作区瞬时双切未取样；手机侧未装机。
- 证据：`_scratch/tablet-closeout-2026-10-10/README.md` §10 + `shots/op17_*/op18_*.png`；交付记录 `releases/VERSIONS-v1.2.15.md`。


---

## phase-133（2026-10-10）— 批次 A：真实付费 API 真机验证（A3 compact / 真实 E2E / 视觉附件；v1.2.15 / 204，**无代码改动**）

- **用户批准**：批次 A + 花费上限 **$0.10**。**实际花费 ≈$0.02**（App 会话卡口径：2× compact `$0.01` / 30.6k compact `<$0.01`，
  4 次小调用各 `<$0.01`）。全部探针会话与 `/sdcard` 夹具已清理。
- **① 真实对话 E2E（PASS）**：新建会话 → 模型 `deepseek · deepseek-flash` → `reply with exactly PA1OK` ⇒ 助手逐字 `PA1OK`；
  **ISSUE-090 统计条真实值** `1 轮 · 1 步 · 9 tok/s · 1.8k tok · 缓存命中 86.6%`。
- **② 真实工具调用 E2E（PASS）**：`Run this exact bash command…echo PA2TOOLOK` ⇒ 工具卡 `bash` + **`执行成功 · 0.0s ✓`（accent 实底）**
  + **入参条** `{ "command": "echo PA2TOOLOK", "timeout": 60 }` + 输出 `PA2TOOLOK`；统计条 `2 轮 · 3 步 · 5.5k tok · 缓存 89.3%`。
- **③ 视觉附件（先失败后成功）**：文本模型 `deepseek-v4-pro`（`input:["text"]`）下附图 ⇒ 模型回「I can't read the image」**（图未送达）**；
  切 `deepseek-flash`（`input:["text","image"]`）后同一附件 ⇒ 回复图内唯一串 **`PA3VISIONOK`** ⇒ 视觉贯通。⇒ **新立项 ISSUE-093**（附图不校验模型能力，需拍板）。
- **④ A3 compact（核心判据达成）**：**30.6k → `elapsedMs=4482`（4.48 s）**、**≈63k（2×）→ `elapsedMs=4702`（4.70 s）**，
  两者 `success:true`；请求→`compaction_start` 均 **~10 ms** ⇒ **未复现 stall**，延迟对上下文规模未表现超线性。
  同一诊断包内的历史帧（对照）：v4-pro 30.6k **7,206 ms 成功**；429 失败 807/1007/1039 ms；**`aborted:true` 7,078 ms**；空会话短路 **5 ms**。
  **INFERENCE**：v1.2.9 那次「≥11 分钟无回执」**不可复现**（同夹具 v1.2.10 亦 7.2 s）⇒ 归因不明；**UNKNOWN**：stall 原始触发条件仍未定位（缺当时诊断面证据）。
- **方法学（新回写 LESSONS L45）**：① `adb input text` **不支持 CJK**（含中文提示词静默发不出）；② MIUI 文件选择器按**文件名**找更稳；
  ③ **关面板不要按 BACK**（会退出 App，本轮踩中一次）。
- 无代码改动 ⇒ **无版本变更**（当前交付仍 v1.2.15 / 204）。证据 `_scratch/paid-batch-a-2026-10-10/README.md`。


---

## phase-134（2026-10-10）— ISSUE-093 修复（文本模型附图提示 + 一键切视觉模型，v1.2.16 / 205）+ 批次 B 真实失败态/中止取证

- **用户拍板**：ISSUE-093 选 **方案 A**；批次 B（真实失败态与中止映射，≤$0.02）。
- **ISSUE-093 修复（代码）**：`attach.dart` 新增纯函数 `modelSupportsImages`（**缺 `input` 字段 ⇒ 保守判不支持**）/`findModel`/`visionModels`（同 provider 优先）；
  `composePrompt(..., imagesSupported:)` 文案如实（不再无条件说「已作为视觉输入」）；`chat_page._pickAndAttach` 在**图片**附件通过体积/类型闸口后调
  `_guardImageCapability`，弹三选一（**切换到支持图像的模型** / 仍然添加 / 取消），切换走 `set_model` + 回读 `get_state`。
  **真机（FACT）**：v4-pro + 附图 ⇒ 弹窗 ✓；取消 ⇒ 不添加 ✓；一键切换 ⇒ 模型键变 `deepseek-flash` 且附件保留 ✓；
  发送 ⇒ 回复图内唯一串 **`PA3VISIONOK`** ✓（1 次真实视觉调用 ≈$0.001）。
- **闸门**：`dart analyze` 0 / 逻辑测试 **35/35**（`attach_test` +21 断言、新增 `vision_fallback_test` 20 条约）/ 单包构建 `√ Built 68.9MB` / 产物双读 + zip + 镜像一致 / 装机 **1.2.16**。
- **批次 B（真实付费，≈$0.003）**：① **402 余额不足**（`moonshotai-cn · kimi-k3`）⇒ 错误卡 `⚠ 402 · 余额不足` + 可执行动作 ✓（未计费）；
  ② **真中止**（长输出流式中点停止键）⇒ 标题 `⚠ 已中止` ✓ 但**正文落兜底 `请求失败。`**，明细 `原始错误：Request was aborted`
  ⇒ **B4 判据「正文不落兜底」真机未达成**（新证据，待拍板改文案）；③ 引擎被停 ⇒ 聊天页 `引擎未运行 · 点击前往引擎页启动` ✓（正文无中断标记）；
  ④ `httpIdleTimeoutMs` 超时样本**未跑**（残余）。
- **设备还原（FACT）**：5 个探针会话删除（残留 0）、`/sdcard/pa3pic.png` 删除、自动旋转恢复、引擎保持运行。
- 证据：`_scratch/paid-batch-a-2026-10-10/README.md` §8；交付记录 `releases/VERSIONS-v1.2.16.md`。


---

## phase-135（2026-10-10）— B4 修复（中止不落兜底，v1.2.17 / 206）+ 批次 C 端到端（codemode / tool_search）

- **B4（用户拍板「现在就修」）**：`chat_reducer.friendlyError()` 加 **abort/取消类分支**
  （`aborted`/`cancelled`/`canceled`/`terminated`/`已中止`/`已取消`）⇒ 正文改
  「已按你的要求中止，本次回复不完整 → 可直接重发，或继续提问从当前上下文接着走。」；`friendly_error_test` **+16 断言** ⇒ 逻辑测试 **35/35**。
  **真机（FACT）**：中止后错误卡 = `⚠ 已中止` + 上述可执行正文 + `原始错误：Request was aborted`，**不再出现兜底 `请求失败。`**（`shots/pb6_02_aborted.png`）。
- **批次 C（FACT，<$0.01）**：设置 → 内置工具按**行主序**开 `codemode`(+ 第 5 行左) 与 `tool_search`（第 5 行右）
  ⇒ 快照 `[T,T,T,T,T,F,F,F,F,F]` → `[T,T,T,T,T,F,F,F,T,T]` → 重启引擎：
  ① **codemode**：工具卡入参 `{"code":"return await tools.bash({ command: \"echo CODEOK\", timeout: null });"}` → 输出 **`CODEOK`**
  ⇒ **模型发起 → 脚本内真调 bash**（F1/U9 一直缺的端到端证据）；② **tool_search**：真实回执「No matching tools found. The bash tool is already loaded…」。
  还原：两开关回 F + 引擎重启。
- **闸门**：`dart analyze` 0 / 逻辑测试 **35/35** / 单包构建 `√ Built 68.9MB` / 产物双读 + zip + 镜像一致 / 装机 **1.2.17**。
- **残余**：`httpIdleTimeoutMs` 超时样本（两次定位失败，第二次误触桌面图标已恢复）；steer/followUp 抽样；中止正文「已中断」标记未定。
- 证据：`_scratch/paid-batch-a-2026-10-10/README.md` §9；交付记录 `releases/VERSIONS-v1.2.17.md`。


---

## phase-136（2026-10-10）— ISSUE-094 修复：冷启动后「导出 HTML」报 `Bad state: 当前没有会话文件`（v1.2.18 / 207）

- **发现（批次 D 真机 A/B，v1.2.17）**：A 冷启动直点引擎栏导出 ⇒ `导出失败：Bad state: 当前没有会话文件`（会话列表也无「当前会话」高亮）；
  B 先切一次会话再导出 ⇒ `已导出 …/pihome/exports/<id>.html` ✓ ⇒ 判据 = `currentSessionFile` 只有 switch/new 会写（`session_manager.dart:155,192,201`）⇒ **冷启动后无人写**。
- **修复**：`session_manager` 新增公开 `syncSessionFile()` + `applyState(data)`（用已有回执、**非空才写**）；
  `chat_page._refreshState()` 调 `applyState(data)`（**零额外 RPC**）；`ui/engine_page.refresh()` 调 `syncSessionFile()`；
  新增 `session_file_sync_test.dart`（9 条接线契约）⇒ 逻辑测试 **36/36**。
- **真机（FACT，v1.2.18）**：冷启动直点导出 ⇒ 错误从 App 侧 `Bad state:` 变为引擎侧 `Nothing to export yet…`（说明 `sessionFile` 已有值、请求真的发出）；
  冷启动 → 发一条消息 → **不切会话**导出 ⇒ `已导出 …2026-10-10T05-21-45-119Z_01a12442….html` ✓。
- 闸门：analyze 0 / 测试 36/36 / 单包构建 68.9MB / 产物三处一致 / 装机 1.2.18。证据 `_scratch/paid-batch-a-2026-10-10/README.md` §10.1。

---

## phase-137（2026-10-10）— ISSUE-095 修复：重命名会话在 UI 上完全不可见（v1.2.19 / 208）

- **发现（批次 D「重命名/克隆/分叉逐项」，v1.2.17）**：重命名对话框**字段回读证明输入生效**（清空→空、输入→`PD-RENAMED3`），
  但点确认后卡片标题不变。根因（代码 + engine bundle 对读）：`listSessions()` 的 title **只取首条用户消息**（`session_manager.dart:86-110`），
  聊天页 `_sessionTitle` 同样（`chat_page.dart:153-162`）；而 pi 的 `set_session_name` → `appendSessionInfo(name)` **真的落盘**
  （`{"type":"session_info",…,"name"}`，`getSessionName()` 从后往前取最后一条），`get_state` **本来就回 `sessionName`** —— App 全都没用。
- **修复**：`session_files.dart` 新增纯函数 `sessionNameFromLines` / `sessionNameFromTail`（**最后一条非空**、坏行跳过、截断首行丢弃）；
  `listSessions()` 头部顺带收集 + **扫不到只读尾部 16KB**（不整份读），`title` = **名字优先**，结果加 `name`；
  `chat_page` 新增 `_sessionName`（来自 `get_state`）、`_sessionTitle` 名字优先、重命名成功后**立刻 `_refreshState()`**；
  新增 `session_name_test.dart`（14 条）⇒ 逻辑测试 **37/37**。
- **真机（FACT，v1.2.19）**：① 上一轮改的名字 `PD-RENAMED3` 在新版**列表**立刻可见（旧版恒显示首条消息）；
  ② 打开该会话，**聊天页顶栏** = `PD-RENAMED3` ✓ ⇒ 反证 **rename RPC 一直是成功的**，缺的只是 UI 显示。
- 闸门：analyze 0 / 测试 37/37 / 单包构建 68.9MB / 产物三处一致 / 装机 1.2.19。证据 `_scratch/paid-batch-a-2026-10-10/README.md` §10.2。


---

## phase-138（2026-10-10）— A9 补齐：会话列表「只看当前工作区」开关（默认关，v1.2.20 / 209）

- **核对（FACT）**：分组早已实现（`ui/sessions_page.dart:141,245,323` 渲染「工作区 · <cwd>」组头 + 当前会话强调条）；**过滤未实现**。
- **实现**：`session_files.dart` 新增纯函数 `filterSessionsByWorkspace`（`onlyCurrent=false` ⇒ **原样返回同一实例**；`true` ⇒ 只留 cwd 与当前工作区逐字相同者；
  当前工作区空/未知 ⇒ **不过滤**）；`ui/sessions_page.dart` 新增 `_onlyCurrentWs`（**默认 false**，SP key `sessionsOnlyCurrentWorkspace` 持久化）、
  搜索行右侧开关（关 = `全部工作区`，开 = `当前工作区 N/M`）、`_reload()` 在搜索后按 `WorkspaceManager.instance.currentPath()` 过滤；
  新增 `session_workspace_filter_test.dart` **14 条**（9 纯函数 + 5 接线契约）⇒ 逻辑测试 **38/38**。
- **真机（FACT，v1.2.20）**：默认 `全部工作区` 7 条 / 3 组头 → 打开 `当前工作区 6/7` 6 条 / **1 组头**（异工作区被剔除）→ 关回 7 条 →
  **开 → 重启 App 仍为开（持久化 ✓）** → 复原默认关；探针与误产生的空会话已删（剩 5 条用户会话）。
- 闸门：analyze 0 / 测试 38/38 / 单包构建 `√ Built 69.0MB` / 产物三处一致 / 装机 1.2.20。
- **残余**：组头可能不连续（列表按 mtime 排序、分组只看相邻 ⇒ 7 条 3 组头；与本次改动无关，改法待拍板）；搜索与过滤是「与」关系（未与用户确认）。
- 证据：`_scratch/paid-batch-a-2026-10-10/README.md` §13；交付记录 `releases/VERSIONS-v1.2.20.md`。


---

## phase-139（2026-10-10）— A9 余项（组头连续化 + 过滤空态/一键出口）+ B16（诊断面扩到对话级失败，方案 A）｜v1.2.21 / 210 → **v1.2.22 / 211**

- **用户指令**：「先把平板继续做完」⇒ 接手 TODO 里平板剩余项，先做 A9 余项与 B16。
- **A9 余项（FACT）**：新增纯函数 `orderSessionsByWorkspace`（簇顺序 = 簇内最新会话先后、簇内保持 mtime 降序）⇒
  **组头连续化**：真机 7 卡 / **2 个组头**（不再 `default/Download/default` 三段）；空态新增三分支文案 +
  **「显示全部工作区」一键关过滤**（真机点它后开关回 `全部工作区` ✓）；测试增至 **25 条**。
- **B16 方案 A（FACT）**：`prompt` 只记时刻不落「→」行；入帧落 `success:false` 的 response / `message_end` 失败 / `error` 事件；
  新增纯函数 **`messageEndFailed(frame)`**（读 `message.stopReason` / `message.errorMessage`，与 `chat_reducer` UI 口径一致）。
  **首版踩坑**：v1.2.21 读的是**顶层** `stopReason` ⇒ 黑洞代理造出的真失败**一条帧都没落**；修正后 v1.2.22 真机取证
  **4 条 `message_end` 失败帧**（`stopReason:"error"` + `errorMessage:"Connection error."`，usage 全 0 ⇒ **零计费**），
  且**正常对话零新增帧**（新包 429 行中 `[diag]` 40 行 = 历史 36 + 本轮 4）。
- **方法论**：① 出帧为空先怀疑**判据字段位置**（换数据源对照 UI 口径）；② **IME 遮挡**下 uiautomator 坐标点不到控件
  （本轮点到键盘把查询变成 `DLONLYy`）⇒ 安全收键盘 = 先 `dumpsys` 确认 IME 显示、发一次 BACK、**前后断言前台包名**；
  ③ `input text` 空格在部分布局会截断（三条失败探针标题只剩 `reply`）。
- 闸门：analyze 0 / 逻辑测试 **39/39** / 单包构建 `√ Built 69.0MB` / 两版产物双读 + zip + 镜像一致 / 装机 **1.2.21 → 1.2.22**。
- 证据：`_scratch/paid-batch-a-2026-10-10/README.md` §15；交付记录 `releases/VERSIONS-v1.2.22.md`（含 1.2.21 中间版登记）。


---

## phase-140（2026-10-10）— B14 降级取证 + B5/B6 设备级取证（debug+release 签名试验包）→ ISSUE-096（v1.2.23/212）、ISSUE-097（v1.2.24/213）

- **用户指令**：「先把平板继续做完」⇒ 接手 B5/B6/B14 与相关缺陷。
- **使能件（方法学）**：造 **debug 但用 release 密钥签名**的试验包（仅镜像里把 `buildTypes.debug.signingConfig` 指向 release）
  ⇒ 可 `install -r` **保数据**覆盖官方包 + 可 `run-as` 读私有目录。试验包**不入 `releases/`**。
- **B5（FACT）**：`engine_active` marker 时机 —— 启动写入 ISO 时间戳；**用户点「停止引擎」⇒ marker 被删除**；
  再启动 ⇒ 重写新时间戳；**杀引擎 + force-stop + 重开（未点启动）⇒ 引擎 pid 自动出现**（`autoResumeIfNeeded()` 生效）。
- **B6（FACT）**：`run-as kill -9 <引擎 pid>` ⇒ +2s 进程消失、**+8s 新 pid**（退避 1s/2s/4s）、引擎卡 **`已自愈 1 次`**（0→1）、marker 保留。
- **B14（FACT）**：删 `<support>/npm` + 空 `npm.tgz` 试验包 ⇒ **引擎可启动**（pid 7806）+ `settings.json` 前后 **sha256 逐字节相同**
  ⇒ 本次启动**未注入/未改动 `npmCommand`**（两项验收达成）。B14 原始形态（漏打 npm.tgz 的**新装机**）为免清用户数据未复现，已如实登记。
- **ISSUE-096（发现并修，v1.2.23/212）**：入口缺失时旧实现**直接 return** ⇒ 留下**指向不存在文件**的陈旧 `npmCommand`
  （pi 会 spawn 悬空路径，而非承诺的 `spawn npm ENOENT`）。修法：只清「本 App 写过的那条」。
  真机：`npmCommand` 由路径变 **None**、`npm-cli.js` 仍缺失、引擎照常启动（pid 8829）。
- **ISSUE-097（发现并修，v1.2.24/213）**：`extractNpm()` 只在 `extractPi()`（用户点「安装引擎资产」）里跑
  ⇒ 已装机后 `<support>/npm` 丢失**永不自愈**（引擎照跑、npm 静默失效、UI 无提示）。修法：`start()` 在 `_injectNpmCommand` **前**
  补一次幂等 `extractNpm()`。真机：`npm 命令（npmCommand）` 从「默认」恢复为 `…/npm/bin/npm-cli.js` 路径。
- 闸门：analyze 0 / 逻辑测试 **40/40**（+`npm_degrade_test` 12 条）/ 单包构建 69.0MB / 两版产物双读 + zip + 镜像 +
  v1.2.24 **设备拉回同哈希** / 装机 1.2.23 → 1.2.24。证据 `_scratch/paid-batch-a-2026-10-10/README.md` §16。


---

## phase-141（2026-10-10）— A13 按稿补绘：18 极光发光 + 04/15 徽标套内专色（v1.2.25 → **v1.2.28 / 217**）

- **用户指令**：拍板「按稿补绘」（P1 18 aurora glow + P2 04/15 徽标专色）。
- **04/15 徽标专色（FACT，v1.2.25 起）**：稿实测 04 = `#FFDC33` 亮黄 + 黑字、15 = `#5D6C30` 深橄榄 + 白字（对照 pipoc/swiss = 各自 accent）；
  `tokens.brandBg/brandFg` 由「pipog 特判 + accent」扩为四值 switch。真机：15 的 π logo `#606838`（对稿 **Δ≈9 ≤10 ✓**）、04 亮黄 ✓。
- **18 极光发光（FACT，v1.2.28 定稿）**：稿卡缘外约 **12px 青晕**（贴边 `#00373C`）、主键贴边 `#00F998`、**危险键无外晕**（实测红色只在键内）。
  根因三条：会话卡是自建 decoration 且**选中卡置空阴影**、aurora **无 `btnShadow`**、原值（`#00D9F5` α25% blur35 spread−5）真机量不到。
  落地：spec 按稿值 + `glowCards`（仅 aurora）+ 选中卡不再置空。真机增量：卡 `(+9,+20,+27)`、主键 `(+32,+110,+40)` ⇒ **存在且与稿同量级**。
- **判据口径修正（FACT）**：18 号主题画布是 **mesh 渐变**（贴卡 `#13222C`）而稿是平色 `#0C101D` ⇒ **背景本身 Δ≈38**，
  故**绝对色 Δ≤10 在该主题不可达**；只能用「发光增量向量」比较（本轮 Δ=28，同量级）。**残余**：是否把画布改平色以对齐稿，待拍板。
- **调参序列（如实登记）**：v1.2.25（晕量不到）→ v1.2.26（过强 +15/+36/+48）→ v1.2.27（过弱 +4/+5/+10）→ **v1.2.28 定稿**。
- 闸门：analyze 0 / 逻辑测试 **41/41**（+`theme_fidelity_test` 15 条）/ 单包构建 ×4 / 产物双读 + zip + 镜像一致 / 装机 1.2.25→1.2.28。


---

## phase-142（2026-10-10）— A7 全补：可点节点语义补齐（**v1.2.29 / 218**）

- **用户指令**：拍板「A7 全补」（P5 选项 A 的加强版 ⇒ 不限于那 7 个，把同类控件一并补）。
- **审计口径修正（FACT）**：`hint` 计入「可朗读」—— 两处 `EditText`（composer / 会话搜索框）**带 hint**，TalkBack 会朗读 ⇒ **不重复加标签**；
  真正无标签的是 **1 个 `View`（聊天「＋」附件键，连 hint 都没有）+ 4 个 `Switch`**。
- **落地**：`PiSwitch` 新增可选 `semanticLabel`（设置页 `_switch(title,…)` 与工具开关两处传名）；会话「只看当前工作区」开关补标签；
  聊天圆钮 helper 新增 `semanticLabel`（＋/发送/停止生成三个键）。共 3 文件 5 处，无视觉改动。
- **真机复扫（FACT）**：4 页 **79 可点 / 无标签 0（0.0%）**（此前 73 / 7 = 9.6%）。
- **未做（如实）**：本机无 TalkBack ⇒ **未做端到端朗读复核**；焦点顺序未单独设计。
- 闸门：analyze 0 / 逻辑测试 **42/42**（+`a11y_semantics_test` 15 条）/ 单包构建 / 产物双读 + zip + 镜像一致 / 装机 1.2.29。


---

## phase-143（2026-10-10）— A8 换实现：SAF 选目录 → 递归拷贝进 App 专属工作区（**v1.2.30 / 219**）

- **用户指令**：拍板「A8 尝试其他实现办法」。
- **结论（FACT）**：工作区必须是真实路径（引擎是子进程、裸 FS I/O；内容 URI 对 `open()`/`spawn` 无效，`dir_picker.dart:3-11`）
  ⇒ 「SAF 单目录授权」不能按字面实现，可行替代 = **把 SAF 选中的目录拷成真实路径**。
- **落地（零新依赖）**：Kotlin `Action_OPEN_DOCUMENT_TREE` + `takePersistableUriPermission` + `DocumentsContract` 递归拷贝到
  `<appExternal>/imported/<源目录名>/`（后台线程、上限 5000 文件、同名整目录替换）；Dart `importDirectoryViaSaf()`（走既有 picker 通道）
  + 目录浏览器**未授权横幅**里的入口「免授权：导入系统目录」与二次确认（明示一次性拷贝/不同步/整目录替换/上限）。
- **真机 E2E（FACT，平板，全程未授 all-files）**：`appops --uid deny` 构造未授权态 ⇒ 入口出现 ⇒ SAF 选
  `Download/saf-import-test` ⇒ 拷贝结果 `{a.txt,b.txt,sub/c.txt}` 完整、内容逐字正确、大小一致 ⇒ 回 App 工作区已切换 ✓；
  负例（force-stop 选择器）= 取消且不建目录 ✓。**现场恢复**：权限复原、`/cd` 切回 `pi agent/default`、清测试目录与会话（剩 5 条用户会话）、引擎运行、`accel=1`。
- 闸门：analyze 0 / 逻辑测试 **43/43**（+`a8_saf_import_test` 23 条）/ 单包构建 / 产物双读 + zip + 镜像一致 / 平板 + 手机均装机 1.2.30。
- 残余：大目录无进度条；导入目录不进「最近」；手机侧未复跑导入 E2E。


---

## phase-144（2026-10-10）— A13 按稿补绘第二批（bento/neubrutalism/skeuomorphic）+ 设备侧色彩空间更正（**v1.2.31 / 220**）

- **用户指令**：「继续」⇒ 执行收敛出的三套补绘。
- **改码（三处，全部有实测判据）**：bento accent `0xFF1E56D0`→**`0xFF0054D8`**（旧值 ≈ 稿未转换直读 `#1C54D0`）；
  neubrutalism 遥测三格 `#FFDE59/#5CE1E6/#FF66C4`→**`#FCDC30`/`#00E4E8`/`#FC54C8`**；
  skeuomorphic 条带渐变 `[warn@30%, bgRaised]`→**实色 `#63381C → #522C14`**。测试 `theme_repaint_test` 11 条 ⇒ 逻辑测试 **44/44**。
- **真机终验（两侧都 P3→sRGB，Δ≤10）**：bento **Δ0.0**；neubrutalism **0.0/0.0/4.0**；skeuomorphic **0.0/0.0/5.7/9.8** ⇒ **三套全部 PASS**。
- **方法论更正（FACT，第二个自我更正）**：真机截图是 **Display-P3**（代码常量→截图像素 = sRGB→P3：黄 B+37、蓝 R+34；
  中性色不变故长期未发现）⇒ §25/§26 的「高饱和元素系统性偏浅」「候选缺失大色块」**作废**。
  更正后三布局覆盖率**中位 96%**（原 93%）：skeuomorphic 96/100/97、neubrutalism 100/96/95、glass/vaporwave/aurora/dense ≥95–100%；
  **仅 bento 仍 88/74/88**。规则入 LESSONS **L54**。
- 闸门：analyze 0 / 44/44 / 单包构建 / 产物双读 + zip + 镜像一致 / 平板装机 1.2.31。


---

## phase-145（2026-10-10）— A8 残余：导入进度反馈（**v1.2.32 / 221**）

- **用户指令**：「继续」⇒ 执行 A8 体验残余（大目录进度 + 导入目录进「最近」）。
- **改码**：Kotlin 同通道**双向**回推进度（每 25 个文件，UI 线程 `invokeMethod("importProgress")`）；
  Dart `WorkspaceManager.onImportProgress` + 幂等处理器；`dir_picker` 显示不可点掉的「正在导入…／已拷贝 N 个文件」（300ms 刷新，结束取消 timer 并解除回调）。
- **验证**：契约 17 条 ⇒ 逻辑测试 **45/45**；装机后 App 正常运行（v1.2.32 / 引擎运行 / 5 条会话）。
- **「最近」**：**实测已满足**（dump 见 `最近 = default / saf-import-test / Download`）⇒ 先前登记有误（`setCurrentPath` 已写 `_kRecent`）。
- **未取证（如实）**：**进度弹窗真机截图未拿到** —— SAF 选择器在残留态下导航三次未到「允许」，App 未回前台。**下一步**：清选择器状态后重跑；并建议给 `ACTION_OPEN_DOCUMENT_TREE` 加 `EXTRA_INITIAL_URI`（同时改善 UX 与自动化确定性）。


---

## phase-146（2026-10-10）— A8 进度反馈最终版 + `EXTRA_INITIAL_URI` 实验证伪回退（**v1.2.33 / 222**）

- **改码**：与 v1.2.32 相同的进度反馈（原生每 25 文件回推 + 不可点掉的进度弹窗）；**回退**了 v1.2.32 里加的
  `EXTRA_INITIAL_URI`（本机 MIUI DocumentsUI 不理会该 extra —— root URI 与文档 URI `primary:` 两种形式都停在选择器根层级、
  按钮显示「无法使用此文件夹」）⇒ 只留注释 + 契约断言（`不再挂 extra`、`回退留痕`）防复活。
- **闸门**：analyze 0 / 逻辑测试 **45/45**（契约 16 条）/ 单包构建 / 产物双读 + zip + 镜像一致 / 装机 1.2.33；
  App 回归：v1.2.33、引擎运行中、5 条用户会话、`accel=1`。
- **进度弹窗真机取证：未取证（如实）**。根因（FACT，证据 §29）：本机树选择器在根层级只暴露工具栏/表头为带标签节点，
  内容条目标签 `clickable=false`、可点容器无文本；坐标点击也不导航 ⇒ **节点式自动化不可达**；`EXTRA_INITIAL_URI` 又无效。
  导入链路本身在 v1.2.30 已有完整真机 E2E（§23）⇒ 功能未受影响，仅**弹窗截图**缺证据。
- **人工验证路径**（写进了 [VERSIONS-v1.2.33.md](../releases/VERSIONS-v1.2.33.md) §5）：导入数百文件的目录即可看到进度弹窗。


---

## phase-147（2026-10-10）— A13 色彩管线复核更正（稿直读）+ skeuomorphic VU 表盘按稿（**v1.2.34 / 223 → v1.2.35 / 224**）

- **起因（FACT）**：复核「bento engine 缺 `#0050D8`」时发现 v1.2.31 把**设计稿也做了 P3→sRGB**（二次转换）。
  三条逐字节控制实验（稿原像素 vs 规格 hex）：bento hero `#1E56D0`、neubrutalism 三格 `#FFDE59`/`#5CE1E6`/`#FF66C4`、
  skeuomorphic 面板基体 `#3A2312` ⇒ **稿是 sRGB，只转真机截图**（v1.2.30 设备侧读数本来就对）。
- **更正（v1.2.34 起，`theme_specs.dart`/`tokens.dart`/`theme_signature.dart`）**：bento accent → `#1E56D0`；
  neubrutalism 三格 → 稿值；04 徽标 → `#FFDE59`；15 徽标 → `#606C38`；aurora 主键晕 → `#00F5A0`；
  skeuo 面板渐变 → `#5A3821→#3A2312→#341F10`。**v1.2.35 追加**：skeuomorphic VU 表盘 `#F7F3E8` +
  指针 `Color(t.spec.error)`（`#D01414`）+ 刻度/小字 `#3A2312`（按稿/规格「VU Meter Face」「VU Needle」）。
- **设备复核（FACT，qv1–qv5）**：qv2 对稿 Δ = 2.8 / 3.7/2.2/3.6 / 3.7 / 4.0 / 5.0（面板）/ 独立对照 5.7 ⇒ 全部 ≤10；
  qv3 剖面 Δ≈1/5/3（旧版中带 Δ≈30）；qv5 `#F7F3E8` 命中 26,179 px ⇒ VU 修复在设备上生效。
- **覆盖率重算（qq5）**：3 布局 × 22 套 **中位 100%、最低 86%、无 <90% 主题** ⇒ 原「候选收敛」作废。
- **闸门**：analyze 0 / 逻辑测试 **45/45** / 单包构建 / 产物双读 + zip + 镜像一致 / 装机 1.2.35；
  **三处同哈希** `118D02C9…CF9D6FD`（72,330,606 B）；构建/提交 = `dbb879c`。
- **中间构建**：v1.2.34 / 223（产物被覆盖、未入 `releases/`，登记 `VERSIONS-v1.2.34.md`）。
- **教训**：LESSONS **L56**（同一转换不能既当目标又当标尺；判编码先查 ICC profile + 规格 hex 逐字节对照）+ AGENTS §5.3。
- **残余**：aurora 卡面晕为增量向量近似；bento 日志块「稿蓝 / 规格深」维持规格（改 `codeBg` 需拍板）；手机侧未复装本版。


---

## phase-148（2026-10-10）— A13 bento 日志块按稿 + A3 压缩停止键（**v1.2.36 / 225**）

- **前置（用户拍板）**：A13 残余「bento 日志/思考块 = 稿 hero 蓝 vs 规格深色」选**按稿**；A3 残余「压缩期间无停止按钮」选**现在就做**。
- **改码**：① `theme_specs.dart` bento `codeBg: #1E56D0` / `codeHead: #1C4FC0`（稿逐点采样；文字走亮度自适应）；
  ② `chat_page.dart` 新增 `_compacting`（finally 复位）+ 压缩中输入区停止键可见（`streaming: _streaming || _compacting`）+
  `compactFailureText()` 把 `Compaction cancelled` 映射为「已取消压缩（上下文未改动）」；`ui/chat.dart` `PiComposer.stopSemanticLabel`。
  停止走既有 `abort` RPC（pi 1.0.4 `rpc-mode.js:327` → `session.abort()` → `abortCompaction()`）。
- **真机（FACT，零计费黑洞代理）**：bento 日志卡众数 `#1C54D0`（对稿 Δ2.8）；压缩 t=2.3s 出现 `停止压缩`
  → 点击 ⇒ `已取消压缩（上下文未改动）` + 停止键回屏为「发送」。
- **闸门**：analyze 0 / 逻辑测试 **46/46**（+`compact_stop_test` 12 断言）/ 单包构建 / 产物双读 + zip + 镜像一致 /
  三处同哈希 `7CA6D310…F57EB200`（72,330,910 B）/ 装机 1.2.36；设备还原（5 条会话、代理/超时/主题/旋转复原）。
- **残余**：真实 provider 压缩未复跑；「上下文未改动」未做字节级 diff；手机侧未复装。

---

## phase-149（2026-10-11）— 手机侧 TODO 收尾轮（**无版本变更**；手机 = v1.2.36 / 225）

- **触发**：用户「完成所有手机端 TODO list」；手机 `3B1647011PA00000` 接入（PMA110 / Android 16 / 1440×3168）。
- **前置复核（FACT）**：手机已运行 v1.2.36/225；`releases` / 设备拉回 `device_base.apk` / 构建镜像 **三处同哈希**
  `7CA6D310…F57EB200`（72,330,910 B）。手机 `screencap` = **sRGB**（PNG `srgb` 标记 + 两锚点 `#1E56D0`/`#D4AF37` Δ0）
  ⇒ 手机比色走「稿直读 + 真机直读」，**不套平板 P3→sRGB**（本轮独立复核，LESSONS L58）。
- **完成（FACT）**：
  ① A11 残余：5 页冒烟（非白 0.1773–0.3483）+ about 卡 `PiPocket v1.2.36 (225)`；
  ② **A13③**：7 视图 × 22 套 = **154 张** + `COMPARE.md` 154 行；正确管线身份复核 **22/22 canvas Δ0**（17 pane Δ4）；
     渐变套（03 glass 38.6% / 17 vaporwave 56% / 18 aurora 85.5% / 20 skeuo 87.8%）低覆盖定性为表现层差异；
  ③ A17：hub `MCP 服务器管理` + `添加 Server` 对稿一致；
  ④ B7：判据①②③ PASS；④ 横屏团队面板不渲染自检行（6 dump + 5 次面板内滚动）⇒ ISSUE-072 手机横屏残余 N/A；
  ⑤ §7：F1/F3/F4/F5/F6 逐项取证 + A9 过滤开关（`当前工作区 8/8`）+ B16 诊断开关（`false→true→false`）；
      `/import` 跨工作区同步复现 ISSUE-092；F5 图片渲染 `image/png`；
  ⑥ B8：ISSUE-066 helper 逐字 **PASS**；ISSUE-065 清除语义阻塞于新立项 **ISSUE-098**；
  ⑦ A8：手机 E2E **明确放弃自动化**（入口仅未授权时渲染；`appops set`/`pm revoke` 均 SecurityException；系统选择器不可自动化）；
  ⑧ 设备还原：主题 21（canvas Δ0）/ 工作区 `pi agent/workspace` / 扩展 0 项 / 代理空 / 探针会话与夹具已删 / 旋转息屏复原。
- **新立项（FACT）**：**ISSUE-098** —— `pi-apk/package.json` 声明 `jiti@2.7.0` 但 `pi.tgz`/`npm.tgz` 未打包；
  pi 1.0.4 扩展 loader（`jiti-loader.js: export { createJiti } from "jiti"`）在 **.ts/.js 都**报 `Cannot find module 'jiti'`
  ⇒ 引擎崩溃循环（自愈 3 次后判异常）；移除扩展登记可恢复（实测）。
- **证据**：`_scratch/phone-closeout-2026-10-10/README.md`（总报告 §0–§12）、`COMPARE.md`、`IDENTITY-RECHECK.md`、
  `diag/`、`jiti-probe/`、`spots1.txt`、`spots2.txt`、`f6b.txt`、`restore.txt`、`tools/*.py`、acceptance §55。
- **残余（UNKNOWN）**：手机侧 B4/093/094/095/096/097/A3 停止键未逐项重跑；A8 进度弹窗截图（人工）；ISSUE-098 未修。

---

## phase-150（2026-10-11）— ISSUE-098 修复轮（**v1.2.37 / 226**）+ 团队协作前置打通

- **触发**：用户问「pi-subagents 能否在本项目实现真正的团队协作」⇒ 侦察（R18）发现硬前置 = ISSUE-098；用户拍板 **B**
  （放开 L1 前台委派 + L2 团队页；L3 后台/worktree 不做，见 D24）。
- **修法（FACT）**：`pi.tgz` 重打包补 `pi-apk/node_modules/jiti@2.7.0`（按上游布局；本机 pi 的 jiti 位于
  `@earendil-works/pi-coding-agent/node_modules/jiti`）+ `engine_manifest.json` assetVersion **7 → 8**；未改 Dart 逻辑。
  本机 A/B（同一 pi 1.0.4 bundle，`probe_pi104_jiti.mjs`）：原样 ⇒ `Cannot find module 'jiti'`（require stack
  `jiti-static-loader-E6ANQD5T.js`，与手机端同哈希）；补 jiti ⇒ 扩展加载成功。
- **交付物**：APK `pipocket-v1.2.37-arm64-release.apk`（72,760,962 B，sha256 `23334D3A…0FE231`）；
  三处同哈希（镜像 = releases = 平板拉回 `base.apk`）；`dart analyze` 0；逻辑测试 46/46；构建 `√ Built (69.4MB)`。
- **真机验证（平板，零 token）**：资产重装（横幅消失 / hero `引擎已停止` / marker 8）→ 登记 `uidemo2.ts`（回读 1 项）
  → 启动 **`引擎运行中`、无崩溃**、`扩展命令 ×3` → `/uidemo2` ⇒ 卡片 `标题：TITLE-MARKER-7788` + confirm 弹层（是/否）
  → 点「否」走 cancelled → 清理（登记 0 项 / 删夹具 / 清 composer / 停引擎 / IME 恢复）。
  零计费核对：`上下文 0% · $0.00 · 0 条`。
- **团队协作前置实证**：同一新资产直接加载 `pi-subagents@0.77.0` ⇒ `get_commands` 19 条（17 subagent）、stderr 空
  ⇒ **不必先升引擎**；`/subagents-doctor` 经 RPC 执行成功（零模型调用）。机制/边界见 `RESEARCH.md` R18；
  可行性报告 `_scratch/pi-subagents-recon-2026-10-11/README.md`。
- **本轮踩坑（已入 LESSONS L62）**：① 资产更新判据不能用 KPI 卡的内嵌 `assetVersion`（那是 APK 内 manifest）
  —— 必须看**横幅「设备已装 assetVersion N」**是否消失；② 平板 IME（讯飞/Sogou）会把 `adb input text` **和**逐字符
  `input keyevent` 都合成拼音 ⇒ 需 `ime disable` 后再输入（事后恢复）；③ 语义合并的卡片节点 bounds 覆盖整卡 ⇒
  点中心无效，要点**按钮实际区域**；④ Flutter confirm 弹层按钮是 **是/否**（不是 确定/取消），且弹层会挡住 rail。
- **残余（UNKNOWN）**：手机侧 v1.2.37 待接入补装（`3B1647011PA00000` 本轮未接入）；ISSUE-065 的
  `setStatus/setWidget` 卡片行未观测到（标题行正常）；「依赖清单 ↔ tgz 成员」对账脚本未落地。

---

## phase-151（2026-10-11）— 团队协作 L1 打通（**v1.2.38 / 227**，assetVersion 9）

- **目标**（D26 阶段 1）：设备端装 `pi-subagents` → 零成本体检 → **1 次真实 scout**。
- **装包（FACT）**：App 内 `安装` 对话框（字面输入 `npm:pi-subagents`，对话框 2 回显 `install npm:pi-subagents` + 安全提示）
  ⇒ `added 7 packages, audited 10 packages in 3s`、`found 0 vulnerabilities`；`pi list` = `User packages: npm:pi-subagents`
  （落 `/data/user/0/com.pipocket.pipoc/files/pihome/npm/node_modules/pi-subagents`，退出码 0）。IME 用后即恢复。
- **扩展加载**：重启引擎 ⇒ `运行中`、**扩展命令 ×21、技能 ×2、工具 ×10**。
- **零成本体检**：`/subagents-doctor` 经 RPC 执行（诊断包证据：`setStatus subagent-slash running…` → 清除；`setWidget subagent-async`）。
  ⚠️ **pi 1.0.4 的 RPC 通道不把扩展命令的报告作为聊天消息回吐**（本机 1.1.0 探针有 message 帧、设备无）⇒ App 只弹
  「该输入已由扩展处理」SnackBar；报告文本不上屏（L2 团队页需自建展示面）。
- **异步路径（预期失败）**：默认 `async:true` ⇒ `[pi-subagents] async spawn failed: spawn node EACCES`
  （Android 无 `node` 可执行 + 私有目录 SELinux 拒 exec）⇒ 与 D26 的「L3 不做」一致。
- **第二层缺包（ISSUE-099，FACT）**：显式 `async:false` 前台路径报 `Cannot find module 'chalk'`（pi 未打包的 `dist/cli/args.js`）。
  资产 `node_modules` 是裁剪闭包（58 包/31.3MB），dist 代码仍 import 若干裸模块。
  修法：脚本 `repack_pi_asset.mjs` 静态求引用集 + 传递闭包 → 补 17 个可运行包（跳过类型/可选原生）⇒ tgz 9.21→**11.48MB**、**assetVersion 9**；
  本地 6 个 dist 入口 `import` 全 OK + 扩展加载复验通过。
- **真机验收（平板，唯一计费步骤已授权）**：重装资产（横幅消失、marker=9）→ 引擎 `运行中` → 提示词
  `Call the subagent tool now. Use agent scout and set async to false…`（193 字符面）⇒
  **工具卡 `subagent 执行成功 · 0.0s ✓`**、**子会话 `subagent-scout-5133c329-…-1`（今天 08:39 · 11 条 · <$0.01）**、
  父会话原文「The scout agent reported the following MARKER strings:」+ 三标记命中；
  成本 `1 轮 · 2 步 · 7.4k tok · 缓存 94.6% · $0.01`；诊断包含 `setWidget subagent-fleet-status`。
- **闸门与产物**：`dart analyze` 0；逻辑测试 46/46；`√ Built (71.7MB)`；产物 `E5570375…F845B1`（75,143,826 B）双读 + testzip 通过 + 与上版不同；平板 1.2.38/227。
- **设备还原**：探针会话 7 个全部删除、`scout-fixture/` 删除、引擎运行中、IME 恢复（讯飞 FlyIME）。
- **本轮踩坑（LESSONS L63）**：① `adb shell input text` 遇 `(`/`)`/`'` **整体失败**（0 字符；长度/`.`/`/`/`:` 正常）；
  ② IME 反复开关会让 **Flutter 输入连接失效**（keyevent 与 input text 都不落字）⇒ 必须 `force-stop` 重拉后再注入；
  ③ 单禁当前 IME 不足（回退到其它中文 IME 仍合成拼音）⇒ 采用「重拉 + 禁当前 IME」配方并复读校验；
  ④ 含空格的路径在 `adb shell` 里必须显式加引号（否则 `rm -rf` 静默失败——夹具残留被我发现并补删）。
- **残余（UNKNOWN）**：手机侧 v1.2.38 待接入补装；`async:false` 目前靠提示词显式要求（阶段 2 需固化）；
  扩展命令报告文本在 pi 1.0.4 不上屏（L2 待建展示面）；依赖对账脚本尚未纳入常规流程。

---

## phase-152（2026-10-11）— 团队协作阶段 2：移动端口径固化（**无版本变更**）

- **目标**（D26 阶段 2）：普通说法（「用 scout 看看…」）默认走**前台委派**，并给成本设边界；**不改 APK**。
- **机制回源（FACT）**：`async` 只能来自 **agent frontmatter**（`agents.js:1961-1967` → `defaultAsync`）或调用方入参；
  `subagents.agentOverrides` 解析器**不接受 async**（`agents.js:760-889`）；扩展 config（`asyncByDefault`/`toolActivation`/spawn caps）
  落 `<agentDir>/extensions/subagent/config.json` = **App 私有目录**（release 下 adb 不可写）。
  ⇒ 设备侧唯一可行杠杆 = **工作区项目作用域文件**（`.pi/agents/*.md`、`AGENTS.md`、`.pi/settings.json`）。
- **交付物**（已推到平板工作区）：6 个 project agent（builtin 原文 + `async: false`）、`AGENTS.md`（硬约束 + 纪律 + **激活步骤** + 成本护栏）、
  `.pi/settings.json`（`thinking=false` + `modelScope.agents.<name>.allow=["inherit"]`）；生成脚本 `gen_project_files.mjs`。
- **首次失败与止损（FACT，代价 $0.06）**：第一版提示词只说「Use the scout agent…」，模型**跳过装载器**、自己用 bash/read 做完侦察
  ⇒ `31 步 · 377.5k tok · $0.06` 且**零委派**；我用「停止生成」止损。
  根因：pi-subagents 对新会话先暴露**装载器 `subagents_enable`**（缓存友好），不调用它就没有 `subagent` 工具。
  ⇒ 在 `AGENTS.md` 写明「先激活、再 `subagent({async:false})`」并把「自调侦察工具 ≤2 次」写进护栏。
- **修正后验收（FACT，唯一计费步骤 $0.01）**：提示词**未提 async** ⇒ 模型原文「I'll activate the subagent tool and launch a read-only scout.」，
  工具卡 **`subagent 执行成功`**，`one.txt → FX2-MARKER-ONE-1122` / `two.txt → FX2-MARKER-TWO-3344`，
  成本 `$0.01 · 1 轮 · 3 步 · 13.7k tok · 缓存 69.7%`（自调侦察工具 1 次）。
- **我引入的配置错误（已修，零成本核验）**：`.pi/settings.json` 的 `modelScope.agents.<name>` 需**对象**（`{allow:[…]}`），
  我首版写成数组 ⇒ 诊断包 `Failed to refresh advertised agents: … invalid 'modelScope.agents.scout'; expected an object`；
  按 `model-scope.js:130-137,158-163` 修正后重启引擎，**新时间段无 stderr 报错**。
- **设备还原**：探针会话全删、`fx2/` 删除、工作区 = 用户文件 + 本轮交付文件、引擎 `运行中`。
- **残余（UNKNOWN）**：spawn/fan-out 全局上限与 `toolActivation=eager` 受限于私有 config（靠指令 + 护栏兜底）；
  多样本依从性未做；手机侧项目文件待补推。

---

## phase-153（2026-10-11）— 团队协作阶段 3：App 团队页（**v1.2.41 / 230**；v1.2.39/228 与 v1.2.40/229 为中间构建）

- **目标**（D26 阶段 3）：委派**运行态 / 结果 / 成本 / 停止**上屏；入口走 UI 冻结下的增量（复用既有「智能体团队」胶囊与面板）。
- **数据面决策（FACT）**：pi 1.0.4 的 RPC 不回吐扩展命令文本；扩展 run artifacts 在 App 私有路径且格式随版本变
  ⇒ 采用 **`subagent` 工具卡**（`args`/`output`/`seconds`/`runningTool`/`isError`/`aborted`）。
- **实现**：新增纯逻辑 `app/lib/team_runs.dart`（不 import flutter）+ 逻辑测试 `team_runs_test.dart`（23 断言）；
  `chat_page.dart::_showTeamSheet` 增加 `委派运行 · <摘要>` 列表（点行 ⇒ 结果弹窗）、页脚成本与移动端边界；
  角色视图保留；面板可滚动、最高 78% 屏高；空态提示触发说法。
- **停止动作两版（FACT，值得记住的返工）**：
  ① 首形态（v1.2.40）把「停止」放在**仅运行中的行** ⇒ 真机两轮**均不可达**：pi 的事件顺序是先 `message_end`
  （权威终稿重建块、`runningTool` 归 false）再 `tool_execution_end`（`app/lib/chat_reducer.dart:347-349`），
  子代理真正执行期间卡片已非「运行中」。
  ② 现形态（v1.2.41）= **面板级「停止本轮生成」**，判据 = 页面 `_streaming`（真实可达）+ 状态字 `本轮进行中（可停止）`；
  点击 = 关面板 + 既有 `_stop()`（`abort`，不新增 RPC）。
- **闸门**：`dart analyze` 0；逻辑测试 **47/47**（46 + 新文件）；`√ Built (71.7MB)`；产物 `66288FC7…CE30`
  （75,149,118 B）**三处同哈希**（镜像 = releases = 平板拉回）；与 v1.2.38/39/40 均不同。
- **真机验收（FACT，平板；唯一计费步骤 $0.01）**：`/fx3` 夹具 ⇒ 工具卡 **`subagent 执行成功`**，
  入参 `{"agent":"scout","task":"Recon ./fx3 read-only…","async":false}`，结果 `FX3-MARKER-ALPHA-7788`/`BETA-9900`，
  成本 `$0.01 · 2 步 · 8.9k tok · 缓存 95.2%`；团队页显示 **`委派运行 · 成功 1`** + 行 `scout … 成功` +
  结果弹窗（完整子代理输出）+ 页脚 `本会话花费 $0.01 · 上下文 0%`；角色视图未回归。
- **停止终验（FACT）**：streaming 中开面板 ⇒ `本轮进行中` + 「停止本轮生成」可点 ⇒ 点击后 **streaming 结束**
  （`停止后仍在 streaming = False`），工具卡转终态 `subagent 执行失败 ✗`（pi 把中止上报为失败）。
- **设备还原**：探针会话（含子会话）全删、夹具删除、工作区 = 用户文件 + 阶段 2 交付文件、IME 恢复。
- **残余（UNKNOWN）**：steer 未做（只对异步有意义，Android 异步不可用 = L3 不做项；面板写明边界）；
  中止后卡片显示「失败」而非「已中止」（pi 上报口径，要改需 reducer 按用户主动 abort 覆盖 —— 候选）；
  跨会话/历史运行聚合、per-run 子会话费用拆分未做；手机侧 v1.2.41 待补装。

---

## 断档登记：phase-154 → v1.4.3（2026-10-11 起，**本表未逐 phase 登记**）

> **登记原因（FACT）**：本表最后一条 phase 段是 **phase-153（v1.2.41 / 230，2026-10-11）**。
> 其后 **phase-154 起至 v1.4.3 / 252（2026-10-21）** 的过程明细**没有**在本表逐条登记 —— 这是纪律漏项，如实记录，**不补写、不虚构**。
> 同一批工作的**权威记录**在下列文件里，查这一段请以它们为准：

| 覆盖内容 | 权威来源 |
|---|---|
| v1.2.42 → v1.4.3 的版本要点、闸门数值、产物哈希、装机结论 | 工作区根 [CHANGELOG.md](../../CHANGELOG.md)（单一权威源）与 `releases/VERSIONS-v1.2.4x…v1.4.3.md` |
| 真机验收结论（phase-154 … phase-157 有章节） | [acceptance.md](acceptance.md) §60–§63 |
| 代码层证据 | `pipocket` git log（HEAD = `edc2768`，**v1.4.x 改动仍在工作树未提交**） |

> **口径提醒**：本表头部写「已同步到 phase-147」属历史值；实际表体到 phase-153、`acceptance.md` 到 phase-157。
> 引用「项目进度到哪」时，**版本口径看根 CHANGELOG，验收口径看 acceptance.md，过程口径看本表**——三者当前不同步，已登记为本表已知缺口。

---

## v1.4.4 / 253（2026-10-28）：会话批量多选（平板）

- **需求**（用户 2026-10-28）：会话页与聊天窗左侧会话列需要会话批量多选；用户拍板四项操作全要、长按进入、构建并装机验证。
- **实现**：新增 `session_selection.dart` 纯状态机 + `session_selection_test`（先 RED 后绿，12 断言）；
  `ui/sessions_page.dart` 接入长按多选、全选/取消全选、底部操作条（删除 / 导出 ZIP / 克隆 / 加前缀重命名 / 单选中更多）；前缀保留尾空格（首建后修复重建）；
  `SessionManager.renameSession` 补 `_ensureRpcOk` 成功位（引擎拒绝不再假成功）。
- **闸门**：`dart analyze` 0；逻辑 **56/56**；APK **77,876,582 B** / sha256 `60c6f7c4…7eca2c`；
  平板 2026-10-29 00:09:58 覆盖装（`firstInstallTime` 未变）；设备回拉 `base.apk` = 镜像 = `releases/`；**零模型调用**。
- **真机**：四项批量操作 + 全选/取消全选 + 单选中「更多」菜单 + 整页布局全 PASS；
  含当前会话的批量删除、流式中途批量操作登记 **UNKNOWN**；手机端未装 v1.4.4。
- **证据**：`_scratch/batch-select-2026-10-28/`；交付记录 `releases/VERSIONS-v1.4.4.md`。

---

## takeover stabilization（2026-11-20）：R10/R9/R12 本地闭环与设备 UNKNOWN

- **基线/分支**：从 `main@7182ed947b97aba909dd39858d0ac0455b53262f` 创建 `fix/takeover-stabilization`；未提交、未推送。
- **R10（FACT）**：`_stopInternal` 对 preparations 快照执行剩余预算内的有界等待并复查；当前基线新增用例 RED 为“准备未完成”，修复后 focused 33/33。reviewer 独立 runtime 135/135。
- **R9（FACT）**：stop/restart/forceReset deadline 移入 lane；marker固定1秒、FGS固定3秒。lane排队与FGS 1200ms 两条当前基线 RED 转绿，focused 35/35；reviewer 使用 PowerShell 7 独立 runtime 137/137。慢/挂起 marker、restart/forceReset 同等排队计时仍 UNKNOWN。
- **R12（FACT）**：input controller 移交 `_InputDialog` State；当前基线 widget RED 为退场动画访问已 dispose controller，修复后提交结果正确。累计 reviewer runtime 138/138、逻辑58/58（1382断言）、analyze0。
- **构建（FACT）**：Flutter `.home` 两次失败后，Gradle `:app:assembleDebug` 一次成功。候选 `com.pipocket.pipoc.debug / 1.4.4-debug /253`，141,823,075 B、SHA256 `C41C6BE780E5EF8F0B81D2F45E05947F2777B7AE12F163EA27C9C8B954147B26`；ZIP/ARM64/Android Debug证书通过，镜像 local.properties 逐字节恢复。
- **安装（FACT）**：第二次 Android CLI 安装成功，同包同哈希 MainActivity 启动，聊天页无红白屏、资产就绪、引擎未运行；正式包未覆盖。
- **设备门（UNKNOWN）**：Flutter run/attach 未取得目标 isolate，DDS canary 未执行，R10/R9/R12 设备探针零覆盖，不是产品 FAIL；真实PID/FGS/marker、设备APK三方哈希、正式 release 仍未验证。Flutter宿主已退出、UI恢复，未写入probe配置。
- **证据**：根 `docs/pi-1.5-handoff/lead/takeover-stabilization-2026-11-20/`；issues ISSUE-100/101/102。

