# ISSUE-056 扩展钩子上屏：RPC `extension_ui` 桥 + 扩展加载可见性 + 斜杠命令转发

> 起因：2026-09-24 核查「桌面 pi 0.87.1 vs APK 内嵌 0.85.1」功能差时确认——
> `extension_ui_request`/`extension_ui_response` 这套子协议**自 0.85.1 起就完整存在**
> （ISSUE-006 在桌面实测过往返），但 `grep extension_ui app/lib` **零命中**，App 侧一行实现都没有。
> 同时 App 全量代码没有任何地方传 `--no-extensions`，也就是**扩展发现默认就是开的**。
> 结果：引擎侧扩展可以问用户，客户端不答 → `ctx.ui.select/confirm/input/editor` 原地挂住。
> 0.87.0 那批新边界（`context_with_system`、`turn_end`、`agent_before_settle`）只有在
> 「扩展能加载 + 客户端能应答」之后才对用户有意义。本 issue 就补这两块地基。
>
> 定位：**这是地基，不是功能**。做完本 issue 不新增任何面向用户的亮点，
> 但它是后续所有扩展/skill 深度用法（含 PRD §5「扩展」那格）的前置。

## 【做什么】

### A. 传输层 —— `app/lib/engine_service.dart`

1. `_onLine()`（`:355`）的分派里，在现有 `type == 'response' && id != null` 之后加一条
   `extension_ui_request` 分支，转给桥对象，**不要**进 `_events` 广播（避免页面级订阅漏处理）。
2. 新增 `final _extUi = ExtensionUiBridge();` + `Stream<ExtUiRequest> get extensionUi => _extUi.stream;`。
   service 层不碰 `BuildContext`，只解析与排队。
3. 新增 `Future<void> replyExtensionUi(String id, Map<String, dynamic> payload)`：
   `{'type':'extension_ui_response','id':id, ...payload}`，payload 三选一 —— `value` / `confirmed` / `cancelled:true`。
   走独立 `stdin.writeln`，**不要复用 `rpc()`**（`_pending` 的键是自增 `r${seq}`，pi 侧 UUID 不撞，
   但我们回的是 stdin 帧、不是命令响应，套 `rpc()` 会永远等超时）。
4. `stop()`（`:394`）与 `_scheduleAutoRestart()`（`:278`）里调 `_extUi.cancelAll()`，
   把所有未回执请求回 `cancelled:true`（见「已知坑 3」）。
5. 请求/应答原文经 `EngineLog.append()` 落盘，沿用 ISSUE-034 的排查约定。

### B. 纯逻辑桥 —— 新文件 `app/lib/extension_ui.dart`（可脱离 Flutter 单测）

6. `sealed class ExtUiRequest` + 9 个方法（`select` `confirm` `input` `editor` 需回执；
   `notify` `setStatus` `setWidget` `setTitle` `set_editor_text` 发了就行）。
   `static ExtUiRequest? parse(Map<String,dynamic> frame)`：未知 `method` 返回 `null`，不抛 ——
   与 `chat_reducer.dart` 的容错风格一致（升级后 pi 加新 method 不能把 App 整崩）。
7. `class ExtensionUiBridge`：`pending` 表、`handle(frame)`、`cancelAll()`、`isDialog(method)`、输出流。
   **这块是本 issue 的全部测试靶子**。
8. `Map<String,String> statusText`（按 `statusKey` 聚合，缺省 `statusText` = 清除该键）与
   `Map<String,ExtWidget> widgets`（缺省 `widgetLines` = 清除；`widgetPlacement` 支持
   `aboveEditor`/`belowEditor`；只接受字符串数组，组件工厂忽略）。

### C. 呈现层 —— `app/lib/extension_ui_host.dart`（新）+ `main.dart` + `chat_page.dart`

9. `main.dart` 的 `MaterialApp`（`:56`）加 `navigatorKey: rootNavigatorKey`。
   对话框是**引擎侧阻塞等待**的，用户此刻可能停在会话页/设置页/引擎页；
   挂在页面级订阅（`chat_page.dart:185` 的 `_svc.events.listen`）上会出现「页面没建 → 没人回 → agent 卡死」。
   所以 `extension_ui_host.dart` 挂到 `MaterialApp.builder`，全 Tab 可达。
10. 按 method 分派：`select` → 复用现成 `showModalBottomSheet<String>` 模式（`chat_page.dart:417/:473/:756` 三处同款）；
    `confirm` → `AlertDialog`；`input`/`editor` → 复用 `:843/:885` 的文本输入对话框（`editor` 要多行 + `prefill` 预填）。
    全部带「取消」出口 → 回 `cancelled:true`（扩展侧 select/input/editor 收到 `undefined`，confirm 收到 `false`）。
11. `notify` → `ScaffoldMessenger`，按 `notifyType` 分 info/warning/error 三色（沿用 `chat_page.dart:812` 风格）。
    `set_editor_text` → 直接写聊天输入框的 `TextEditingController.text`。
    `setWidget` → 输入框上方插文本块（复用统计条那块布局）。`setStatus` → 统计条加一段 key/value。
    `setTitle` → Android 无终端标题栏：存进引擎页「扩展状态」卡显示，不要静默丢弃。

### D. 加载路径与可见性 —— `settings_manager.dart` / `settings_page.dart` / 引擎页

12. `--extension <绝对路径>` 的通道**现成可用**：`engine_service.dart:196` 把 `namedArgs` 原样拼成
    `[key, value]` 放在 `--mode rpc` 之前，`setEngineNamedArg`（`settings_manager.dart:135`）无需改动。
    要加的是设置页「启动参数」类（`settings_page.dart:609` 附近）里的**多行「扩展文件」区**：
    路径列表 + `dir_picker.dart` 选文件 + 一行明文告警（扩展与 pi 同权限）。
13. 设置页加「禁用扩展发现」开关 → `setEngineFlag('--no-extensions', on)`，
    并写清默认状态（当前默认=开）。
14. 引擎页显示「已加载 N 个扩展 / M 个 skill」，数据源就是 D15 的 `get_commands`。
    不做这条的话，用户按 ISSUE-049 那套 push 了文件却毫无反馈，会退化成 ISSUE-032 那种
    「代码明明改了、行为没变」的难查坑。
15. 项目信任确认：首次检测到扩展/skill 时弹一次「以下扩展可读取本 App 内的 API Key，是否信任」，
    对齐 pi 自己的 `--approve` 语义；选择结果落 App 侧（不写 pi 的 settings.json）。

### E. 把命令真正点得出来 —— `local_commands.dart` 政策修正

16. `local_commands.dart:1-15` 的硬约定是「以 `/` 开头的输入永远不会发给模型，未命中只回帮助」；
    而 `docs/rpc-commands.md#get_commands` 明确「Run one through the `prompt` command by prefixing its name with `/`」，
    `source` 取值为 `extension`/`prompt`/`skill`。**现状是 App 把 pi 侧命令自己拦掉了**，
    `pi.registerCommand()` 注册的命令在手机上永远跑不起来。
17. 新增 `Future<List<CommandInfo>> getCommands()`（包 `{'type':'get_commands'}`），
    引擎启动 / `new_session` / `switch_session` 后刷新缓存；`chat_page` 输入框做 `/` 自动补全
    （`name` + `description` + `sourceInfo.scope` 标出 user/project 来源）。
18. 改「未命中」分支：先查 `getCommands()` 缓存，命中 → 发 `{'type':'prompt','message':'/name args'}`；
    不命中 → 保留现有本地帮助。加空格转义那条路（`local_commands.dart` 已写明）行为不变。
    ⚠️ 这条改的是「一条 `/` 输入到底花不花钱」的既有承诺，文案与测试都要同步（见 F20）。

### F. 测试与文档

19. 新 `app/test/logic/extension_ui_test.dart`（纯 dart，自动被 `tools/run-logic-tests.ps1` 收录）：
    9 种帧解析 × 需/不需回执 × 未知 method 容错 × `cancelAll()` 清空 `pending` ×
    `setStatus`/`setWidget` 的「缺省字段 = 清除」语义。
20. 增补 `app/test/logic/local_commands_test.dart`：`/xxx` 命中 `get_commands` 缓存时不再被本地吞掉；
    前导空格转义仍原样发出。
21. 文档同步：`docs/PRD.md` §5「扩展」那格由映射表落成实现说明；`docs/acceptance.md` 记一次真机扩展往返
    （夹具用 pi 包内 `examples/extensions/rpc-demo.ts` 改一份，能同时覆盖 select/confirm/notify/setWidget）；
    `docs/install.md` 增「如何放一个本地扩展」；本 issue + `issues/INDEX.md` + `docs/progress.md`（`phase-56`）。

## 【验收标准 checkbox】

- [x] **A/B 单测**：`tools/run-logic-tests.ps1` 全绿（新增 extension_ui 用例 + 原有用例零回归），runner 退出码 0
- [x] **夹具扩展**：`fixtures/uidemo.ts`（phase-59，OPPO）+ `_scratch/uidemo2.ts`（phase-79，平板补验）注册 `/uidemo` `/uidemo2`，依次调 select/confirm/input → notify/setStatus/setWidget（+ setTitle/set_editor_text）
- [x] **加载可见性**：扩展放进工作区 `.pi/extensions/` 或经设置页登记后启动引擎，引擎页显示扩展与命令数，`/` 补全出现 `/uidemo2`（phase-59 OPPO + phase-79 平板）
- [x] **命令转发**：输入 `/uidemo2` → 真机发出 `prompt` 帧（对话框链启动），不再回本地帮助文案；全程零 token（phase-79 复验）
- [x] **对话框应答**：`confirm` 选「是」与「否/取消」两条路都走通 —— 扩展分别收到 `true` / `false`，agent 不卡（phase-59 走「是」，phase-79 平板补「否」：`confirm 返回 false`）
- [x] **跨 Tab 可达**：phase-79 确定性复现——夹具延迟 4 秒再弹窗，发送后切到引擎页，对话框照常出现（`_scratch/ext1.png`）
- [x] **fire-and-forget 上屏**：`notify` 三色、`set_editor_text` 落输入框（phase-79 实测 `EDITOR-MARKER-8899`）、`setStatus/setWidget/setTitle` 回显与清除（**v1.1.3 修复 v2 回归后实测**）
- [~] **不挂住**：取消路径与「停引擎清空落点」已验证；**「请求未答时点停止引擎」真机不可达**（模态全屏 barrier + release 无 run-as），单测兜底
- [x] **禁用开关**：「禁用扩展发现」/「自动发现扩展」关闭后重启引擎不再加载（phase-62 已在平板 PASS）
- [x] **零回归**：不带任何扩展时，聊天/工具卡/压缩/会话切换全流程与基线一致
- [x] **安全告警落地**：D15 信任弹窗 + 设置页文案写明「扩展可读 `auth.json` 明文 Key」（phase-61/62）
- [x] 文档同步（本 issue + INDEX + PRD §5 + acceptance + progress + install）


## 【被什么阻塞】

**本 issue 无硬阻塞**（`extension_ui` 协议 0.85.1 就有，可在当前资产上做）。三条前置要在开工时定：

- **钩子验收需引擎 ≥ 0.87.0**：`context_with_system`、`turn_end`/`agent_before_settle` 边界、
  `cache_warming_decision` 都是 0.86/0.87 引入。内嵌资产仍是 0.85.1 →
  建议先立一条引擎资产升级 issue（换 `pi.tgz` + **bump `assetVersion`**，ISSUE-032 纪律），本 issue 在其后收尾。
- **资产缺包别名（真机验证项）**：`pi-apk/node_modules/@earendil-works/` 只有
  `chord / pi-agent-core / pi-ai / pi-telemetry / pi-tui`，**没有 `pi-coding-agent`**。
  官方扩展模板首行 `import type { ExtensionAPI } from "@earendil-works/pi-coding-agent"` 靠 jiti 擦除类型能过，
  但任何**值导入**解析不到。修法：资产里放一个几行的 re-export shim 指向 `pi-apk/dist/index.js`。
  ⚠️ 我本机没有验证过 jiti 在安卓沙盒里的实际解析链，开工第一步就要拿真机扩展实测确认。
- **安全策略需用户拍板**：pi 文档明示扩展与 Pi 同权限、可读 prompt/工具调用/文件/凭证/会话历史，
  而 `PI_CODING_AGENT_DIR` 就是含明文 `auth.json` 的 App 私有目录。
  本 issue 只做「本地已有文件 + 显式信任确认」，**不做任何在线安装**。

## 协议依据（`docs/rpc-extension-ui.md`，0.87.1 包内）

| method | 需回执 | 响应字段 | 备注 |
|---|---|---|---|
| `select` | ✅ | `value` / `cancelled` | 可带 `timeout`，超时由引擎侧自动按 `undefined` 解决 |
| `confirm` | ✅ | `confirmed` / `cancelled` | 可带 `timeout` |
| `input` | ✅ | `value` / `cancelled` | 示例无 `timeout` → 客户端不回就**永久等** |
| `editor` | ✅ | `value` / `cancelled` | 同上，带 `prefill` |
| `notify` | ❌ | — | `notifyType`: info/warning/error，缺省 info |
| `setStatus` | ❌ | — | `statusText` 缺省 = 清除该 `statusKey` |
| `setWidget` | ❌ | — | `widgetLines` 缺省 = 清除；只支持字符串数组 |
| `setTitle` | ❌ | — | Android 无终端标题，改存 App 内显示 |
| `set_editor_text` | ❌ | — | 直接写聊天输入框 |

RPC 模式下 `ctx.mode == "rpc"` 且 `ctx.hasUI == true`（dialog 与 fire-and-forget 都可用）；
`custom()` 返回 `undefined`，`setFooter/setHeader/setTheme/getAllThemes` 等一堆是 no-op —— 这些不做界面映射。

## 已知坑（写代码前必读）

1. **别把 `extension_ui_response` 当普通命令响应发**。它是 stdin 帧，不走 `rpc()` 的 `id` 关联；套 `rpc()` 会白等 30s 超时。
2. **别在页面级订阅里弹对话框**。引擎在等回执时是阻塞的，页面没 build 就没人答 → agent 挂死（C9 的由来）。
3. **`input`/`editor` 没有超时兜底**。必须在 `stop()`/崩溃自愈/重启三条路径上都 `cancelAll()`，否则残留请求会永久挂着扩展 handler。
4. **`/` 前缀政策冲突**（E16）：改完要同步 `local_commands.dart` 顶部那段注释、`/help` 文案和既有测试，
   否则「以 `/` 开头永远不发给模型」这句承诺会变成文档谎言 —— 这正是本项目反复强调的「看到的和发出去的一致」。
5. **升级前不要合**：0.85.1 资产上做 A/B 没问题，但 `get_commands` 里 `skill:` 前缀命令的排序在 0.86.0 才修（ISSUE-049 场景），
   自动补全的实测要放到升级后的资产上做。
6. **引擎重启后 `pending` 表与 `statusText`/`widgets` 必须整体重置**，否则旧 key 的状态会残留在统计条上。

## 明确不做

- 插件市场 / 在线安装（`pi install` 的 git/npm 源在沙盒里全灭，ISSUE-047 实测、ISSUE-048 补 git 已 NO-GO 回滚）。
- TUI-only 能力的界面映射（`custom()`、`setFooter`、`setTheme`、`addAutocompleteProvider` 等，RPC 下本就是 no-op）。
- 上下文编辑的**写入**入口（0.87.0 `ContextEditEntry`：`appendContextEdit` 仅由扩展边界 draft 与
  pi 内部恢复逻辑调用，`rpc-mode.js` 的 33 个 `case` 一条没加 → 客户端只能读不能写）。
  只做只读显示：`get_entries` 里的 `context_edit` 显示成「该条已不进上下文」，`custom` 条目显示成可折叠记录 ——
  这两条与 `chat_reducer.dart` 现存的「未知类型静默跳过」不冲突，可并入本 issue 也可单列。

## 事实依据（2026-09-24，本机 Windows + Node 24，未上真机）

- 协议：`docs/rpc-extension-ui.md`（0.87.1 包内，200 行）+ `docs/rpc-commands.md#get_commands`；
  ISSUE-006 已在 0.85.1 桌面实测过 `select→notify` 往返，两版 `rpc-mode.js` 仅差
  `steer/followUp` 多传 `{source:"rpc"}`，`json-event.js` 逐字节相同 → 桥的实现两版通用。
- App 现状：`grep -rn extension_ui app/lib` **无命中**；`grep -rn "no-extensions" app/lib` **无命中**（发现默认开）；
  `engine_service.dart:194-206` 的 `namedArgs` 拼接顺序已读源码确认可注入 `--extension`。
- 资产事实：`@earendil-works` 缺 `pi-coding-agent`（解包 0.85.1 资产与 0.87.1 裁剪树两侧均为
  `chord/pi-agent-core/pi-ai/pi-telemetry/pi-tui`）；`jiti`、`typebox` 在裁剪资产里保留 ✓。
- **未验证**：jiti 在安卓沙盒里对扩展的值导入解析链；`ctx.ui` 各方法在真机上的时延与前台 Service 下的弹出表现；
  引擎阻塞等待 `input` 时 OPPO/小米后台查杀是否叠加影响（与 ISSUE-050 相关）。这些留真机阶段测。

## 【进度记录】phase-57（2026-09-24 17:5x，设备窗口末段）

已完成（代码 + 单测 + 构建 + 装机）：
- A 传输层：`engine_service.dart` `_onLine` 增 `extension_ui_request` 分支（不进 events）；
  `replyExtensionUi`（独立 stdin 帧 + EngineLog 落盘）；`stop()` 写 cancelled 帧、`_scheduleAutoRestart()` 清表。
- B 纯逻辑桥：`extension_ui.dart`（9 method 解析、未知容错、pending/reply/cancelAll、setStatus/setWidget 清除语义）。
  新测试 `test/logic/extension_ui_test.dart` 全绿；`run-logic-tests.ps1` 153 PASS 退出码 0；analyze 零告警。
- C 宿主：`extension_ui_host.dart` 挂 `MaterialApp.builder` + `rootNavigatorKey`；
  select→bottomSheet、confirm→AlertDialog、input/editor→文本框（multiline+prefill）、notify→三色 SnackBar。
  setStatus/setWidget/setTitle/set_editor_text 状态已落 bridge，**上屏呈现未做**（D11/D14 下期）。
- E/F 未动：`/` 命令转发（E16-18）、设置页扩展区（D12-15）未实施。

**真机验收结果 = 阻塞**（平板，0.87.1 资产 + fixtures/uidemo.ts 放 /sdcard/AndroidDev/.pi/extensions/）：
发 "run bash command: echo uidemo" → bash 正常执行返回 `uidemo`，**tool_call 钩子对话框没弹** →
说明扩展根本没加载（不是桥的问题：桥没收到任何 extension_ui_request 帧）。
候选根因（下期按序排）：① 项目级 `.pi/extensions` 扫描路径/cwd 语义；② jiti 在安卓沙盒对 TS/`import type` 的解析
（issue 原文就标注"开工第一步真机实测"）；③ `@earendil-works/pi-coding-agent` 包别名缺失（re-export shim 未打）；
④ 加载失败静默 —— 恰好是 D14「已加载 N 个扩展」可见性要做的事，**本轮实测证明了它的必要性**。
排查抓手：引擎页「导出诊断包」（pages.dart:348）→ 看 stderr 里的资源告警。

## 【验收回填】phase-59（2026-09-24 18:2x，OPPO PMA110 真机，零 token 全程）

- **扩展加载根因双杀**：① 信任开关是 UI 摆设（不传 --approve）→ 已接真（默认信任、可关 --no-approve）；
  ② 夹具放错目录（引擎 cwd 是工作区子目录）。修复后引擎页卡显示「扩展 2 个 · 命令 2 条 · /uidemo ← …」。
  **jiti 在安卓沙盒加载 TS 扩展实测可用**（issue 前置疑问之一就此关闭；包别名 shim 本轮未需要——
  夹具只用 type import，值导入场景仍留 ISSUE-056 尾项）。
- **对话框链全通**：/uidemo → select 底部表（选项A）→ confirm（是）→ input（hi-from-adb）→
  notify SnackBar「uidemo 完成: select=选项A confirm=true input=hi-from-adb」。截图 _scratch/oppo-14~18。
- **setStatus/setWidget 上屏**：引擎页卡显示「状态 uidemo: select=选项A」+ widget 三行。
  ⚠️ **2026-09-27 复核更正**：该上屏是 **v1（`pages.dart` 的 `_ExtCommandsCard`）**的行为；
  phase-72~74 的 v2 重写把「读 `bridge.statusText/widgets/lastTitle` 并回显」整段丢了
  （宿主里只剩一句「上屏呈现留待下一轮」），于是 v1.1.0~v1.1.2 **实际不上屏**——本条记录与代码不符，
  已按 v2 回归处理并在 v1.1.3 修回（见文末 phase-79 段）。
- **E17 转发修正**（真机抓出的设计缺陷）：扩展命令 response 要等对话框答完，同步 await 30s 必误报超时 →
  改 rpcNoWait + onDone 兜底。修后无假错误。
- **零 token 实证**：全程上下文 0.00% · $0.0000 · 0 条 —— 符合 PRD §0。
- 未做（留下轮）：D12-13 设置页扩展文件区/禁用开关、D15 信任弹窗、`/` 自动补全 UI、setTitle 专卡、
  值导入扩展的包别名 shim、平板侧回归（设备已带走）。
  （2026-09-27 状态核对：D12-13/D15/`/` 补全已在 phase-61/62 落地；**值导入包别名 shim 也已随
  phase-61 的 assetVersion 5 进资产**——`pi.tgz` 里 `pi-apk/node_modules/@earendil-works/pi-coding-agent/`
  有 `index.js` / `index.d.ts` / `package.json`，本条属文档漏更新，非未做；**setTitle 专卡**与
  `setStatus/setWidget` 回显在 v1.1.3 修复。真正剩下的只有「未答完时停引擎」这条真机不可达项与
  本文末尾的新项。）

## phase-79（2026-09-27/28，平板 25053RP5CC，v1.1.2→v1.1.3）逐项补验 + **v2 回归修复**

用自写夹具 `uidemo2.ts`（`_scratch/uidemo2.ts`，推到 `/sdcard/pipocket-ext/`，经设置页
「扩展（启动）→ 添加扩展文件」登记、重启引擎加载；敲 `/uidemo2` 触发，**全程零模型调用**）：

| 验收项 | 结果 |
|---|---|
| 加载可见性 | 引擎页卡显示 `/sdcard/pipocket-ext/uidemo2.ts` + `扩展 ×1 · 扩展命令 ×2 · 工具 ×8 · 信任已开启` ✅ |
| 命令转发 | `/uidemo2` 不再回本地帮助文案，pi 侧执行扩展（对话框链启动）✅ |
| **跨 Tab 可达** | 夹具先 `setTimeout` 4 秒再动 UI → 发送后立刻切到**引擎页**，`uidemo2 confirm` 照样弹出（截图 `_scratch/ext1.png`）✅ 确定性复现，不再靠抢时间 |
| 对话框应答（取消路径） | 点「否」→ 扩展收到 `confirm 返回 false`，后续步骤继续执行、**无挂起** ✅（此前只验过「是」） |
| **set_editor_text 落输入框** | 输入框出现 `EDITOR-MARKER-8899`（`chat_page.dart:229` 监听 `SetEditorTextRequest`）✅ |
| **setTitle / setStatus / setWidget 上屏** | ❌→✅ **先是抓到 v2 回归**：三者只落 bridge、UI 从不读（`extension_ui_host.dart:57-58`「上屏呈现留待下一轮」）。v1.1.3 在引擎页扩展卡恢复回显：实拍 `标题：TITLE-MARKER-7788` / `状态 uidemo2：K1-状态-已写入` / `W1-line-1` / `W1-line-2` ✅ |
| 清除语义 | 夹具把 `statusText`/`widgetLines` 传 `undefined` → 运行结束后 status/widget 行消失、只剩标题 ✅ |
| 停止引擎清空落点 | 停止引擎后「标题」行消失（ISSUE-059 #4 的可观测半边——`cancelAll()` 清 `statusText/widgets/lastTitle`）✅ |
| 「请求未答时点停止引擎」 | ⚠️ **真机不可达**：对话框是根导航模态 + 全屏 barrier，未答完时用户**够不到**「停止引擎」按钮；release 无 run-as 也不能从外部杀引擎。**如实记录为不可验证**，`cancelAll()` 逻辑本身有单测兜底（`extension_ui_test`） |
| 面板徽章口径 | 四栏引擎面板把「扩展命令 ¥N」写成「扩展 ×N」，与引擎页的「扩展 ×N（文件数）」同名不同义 → v1.1.3 改为「扩展命令 ×N」✅ |

**修复**（`app/lib/ui/engine_page.dart`）：① `_EnginePageState` 订阅 `extensionUi` 流 + `engine.status`，
落点变化即重绘（后者覆盖「引擎停止清空不发流事件」）；② `_extCard` 按 v1 语义回显
`标题 / 状态 key：值 / widget 行`（单行省略）；③ 面板徽章改「扩展命令 ×N」。

**顺带查明的边界**：扩展弹窗默认 `barrierDismissible: true`（点外部即取消，扩展收到 `null`），
所以「扩展写坏 UI 把 App 卡死」有逃生口，但**未答完时无法在本 App 内停引擎**（见上表）。

