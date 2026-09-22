# PiPocket Android 端改进方案（移动应用工程评审）

- 日期：2026-09-21
- 评审基线：git `78eec28`（phase-28）
- 评审视角：Android / Flutter 移动应用工程（性能、生命周期、平台合规、可维护性）
- 数据来源：本次对 release APK 的**实际解包统计** + 真机（Xiaomi Pad 7S Pro，`02888C1205441540`）实测 + 源码通读

---

## 0. 一句话结论

**功能广度已经领先，工程健壮性明显落后。** 供应商 30+、设置 42 项、会话全操作、工作区可切 —— 功能面覆盖得很完整；但：

1. **引擎进程的生命周期绑在 Activity 上**，用户按一次返回键引擎就死，而通知栏还在显示"运行中"（ISSUE-027，至今未修）；
2. **零自动化测试**，且本机 `flutter test` 跑不起来，1400 行的 `chat_page.dart` 全靠人工真机点；
3. **包体 57.6MB / 设备落盘约 278MB**，且升级后**旧引擎资产不会被替换**（无版本号机制）；
4. **平台层还是 Flutter 新建工程的模板原样**：默认图标、小写应用名、白闪屏、系统图标当通知图标。

⇒ 建议下一阶段**先停止加功能，做"可信 + 底座"两批**，再回头补体验缺口。理由：现在每加一个功能，回归成本都在上升（没有测试网，只能真机手点）。

---

## 1. 实测体检数据（本次新采集）

### 1.1 APK 体积构成（release，57.6MB）

| 条目 | 解压 | 压缩后 |
|---|---|---|
| `lib/arm64-v8a/libnode.so` | 47.41 MB | 15.24 MB |
| `assets/engine/libicudata.so.78` | 31.58 MB | 12.21 MB |
| `lib/arm64-v8a/libflutter.so` | 11.20 MB | 5.23 MB |
| `assets/engine/pi.tgz` | 10.95 MB | 10.92 MB（已是 gzip） |
| `lib/arm64-v8a/libapp.so` | 5.50 MB | 2.20 MB |
| `assets/engine/libcrypto.so.3` | 4.96 MB | 2.27 MB |
| rest（icu/libssl/sqlite/iconv/dex/res…） | ~15 MB | ~9 MB |

分组汇总：`lib(native)` 65.3MB / `flutter_assets` 60.4MB / dex 0.8MB / res+META 0.2MB。

**结论：引擎资产（node + ICU + pi + 依赖库）占了解压后的 ~90%，Flutter 本体不到 8MB。**
→ 想显著瘦身只能动引擎；在 Flutter 层做微优化（tree-shake、符号剥离）收益 < 1MB，性价比极低。

### 1.2 设备端落盘（推算，非实测 —— release 包不可 `run-as`）

```
安装后 APK 内容        126.8 MB
+ libnode.so 落盘       47.4 MB   （useLegacyPackaging=true 强制解压，见 build.gradle.kts:61）
+ node_libs 副本       ~45   MB   （assets/engine/*.so 再复制一份到私有目录，engine_setup.dart:66）
+ pi-apk 解压          ~59   MB   （6000 个文件，engine_setup.dart:82）
────────────────────────────────
≈ 278 MB
```

**这是个需要主动向用户交代的数字**，同时应该有「查看占用 / 清理重装」入口。

### 1.3 代码规模与测试现状

| 文件 | 大小 | 说明 |
|---|---|---|
| `chat_page.dart` | 49 KB / ~1400 行 | 状态机 + 渲染 + 本地命令派发 + 菜单，全在一个文件 |
| `settings_page.dart` | 35 KB | 12 分组 |
| `pages.dart` | 23 KB | 引擎页/会话页 |
| `engine_service.dart` | 18 KB | 双通道（RPC + CLI） |

- **测试：0**。`flutter test` 在本机起不来（`Unable to connect to flutter_tester process`，WebSocket upgrade 失败）。
- 现有 3 个手工验证脚本（`_scratch/verify-parse.dart`、`verify-reveal.dart`、`verify-workspace.dart`）是纯 Dart 脚本，**没进 git 的正式测试目录、没有一键入口**。

### 1.4 平台层现状（全部是 Flutter 模板原样）

真机实测：`versionName=1.0.0` / `versionCode=1` / `targetSdk=36` / `minSdk=24`。

| 项 | 现状 | 问题 |
|---|---|---|
| 应用名 | `android:label="pipocket"` | 小写，桌面显示 `pipocket` |
| 图标 | 5 个 `mipmap-*/ic_launcher.png`（Flutter 模板） | 还是 Flutter 默认图标；**无 `mipmap-anydpi-v26/` 自适应图标** → Android 8+ 会加白边/缩进 |
| 启动闪屏 | `LaunchTheme parent="@android:style/Theme.Light.NoTitleBar"` + 模板白底 | 冷启动**白闪一下**再进界面；深色模式下更明显 |
| 通知图标 | `android.R.drawable.ic_menu_manage`（系统图标） | Android 要求单色 alpha 图标，系统图标在多数 ROM 上渲染成**白色方块** |
| 返回键回调 | 无 | 未声明 `android:enableOnBackInvokedCallback`（Android 13+ 预测性返回） |

### 1.5 ISSUE-027 的根因（本次确认）

对照三处代码即可闭环：

- `EngineForegroundService.kt:64` —— `onStartCommand` 里无条件 `startForeground()`，**从不校验引擎是否还活着**；
- `EngineForegroundService.kt:91` —— `START_NOT_STICKY`，被系统杀了不重启；
- `MainActivity.kt` —— 对返回键**没有任何处理**；
- `engine_service.dart:119` —— 引擎用 `dart:io` 的 `Process.start` 持有。

⇒ 链条：**Activity 销毁 → Flutter engine 销毁 → Dart 进程清理自己派生的子进程 → `pi` 被杀；而前台 Service 与引擎之间没有任何耦合，通知继续挂着。**
这就是"引擎已死、通知还在"的幻觉状态的成因，不是猜测。

---

## 2. 问题清单（按类别，含建议做法与成本）

### A 类：稳定性与生命周期 —— **P0**

#### A1. 引擎生命周期绑在 Activity 上（ISSUE-027）

**影响**：用户"退出一下再回来"引擎就没了；长对话（reasoning 几分钟）中途被系统回收风险高；通知栏状态不可信。
对移动端来说这是**可信度**问题，不是功能问题 —— 一个"后台会自己死"的 agent 客户端，用户不敢把长任务交给它。

**三档修法（可独立交付）**：

| 档 | 做法 | 成本 | 解决什么 |
|---|---|---|---|
| **L1** | `MainActivity` 覆写返回键 → `moveTaskToBack(true)`（"返回"=退到后台，不销毁 Activity）；同时引擎退出时由 Dart 主动调 `stopForeground`，并在 fg Service 侧加"引擎不在就 `stopSelf()`"的兜底 | ~30 行 | 消灭 90% 的意外死亡 + 消灭幻觉通知 |
| **L2** | Dart 侧加 `WidgetsBindingObserver`：`resumed` 时 `get_state` 对账；引擎崩溃**指数退避自动重启**（1/2/4s，上限 3 次）并在 UI 明示 | ~半天 | 引擎自愈 + 回前台状态可信 |
| **L3** | 把 `pi` 进程托管到原生 Service（`ProcessBuilder`），Dart 经 localhost socket 通信 | 1~2 天 | **唯一能扛住"系统回收 Activity"的方案**；也是 App 从"能用"到"可信"的分界线 |

> L1 是**性价比最高的一刀**：用户按返回键的本意就是"先退出去"，而现在的实现把这个动作变成了"杀掉引擎"。
> L3 不建议现在做，但架构上要预留：`EngineService` 已经把所有 RPC 收敛在 `rpc()` 一个函数里，未来换传输层是可控的。

#### A2. 引擎崩溃无自愈

`engine_service.dart:150` 只把状态置为 `crashed` + 写 `lastError`，用户得手动去引擎页点启动。
→ 并入 L2。注意：**流式中不能盲目重启**（会丢当前轮），需按"空闲/流式中"区分策略。

#### A3. 回前台无状态对账

全 App 没有 `WidgetsBindingObserver`。后台放一小时回来，UI 显示的是**离开时的快照**（模型 chip、统计、会话列表都可能过期）。
→ 并入 L2（`resumed` → `get_state` + 会话列表刷新 + 统计刷新）。

---

### B 类：工程健康度 —— **P0 / P1**

#### B1. 零自动化测试（**最危险的一项**）

**现状**：功能面已经很宽（30+ 供应商映射、42 项设置读写、34 个 RPC 命令、事件流状态机、本地命令解析、路径解析、密钥解析），**全部没有回归保护**。每加一个功能，所有旧功能都要真机手点一遍。

**根因**：`flutter test` 在本机环境起不来（tester 进程 WebSocket 失败），所以一直没有建立测试习惯。

**建议（关键：绕开环境障碍）**：
1. 把**纯逻辑**从 widget 里抽出来 —— 至少 `EventHandler`（协议事件 JSON → 消息模型）单独成文件，不依赖 BuildContext；
2. 用**纯 Dart 测试**跑它（`dart test` 或继续纯脚本，但**纳入 git + 提供一键脚本**）；
3. 优先补齐这几块（都是纯函数/纯状态机，收益最高）：
   - `_onEvent` 的**全部事件类型**（`message_start/delta/end`、`tool_execution_*`、`error`、`bashExecution`…）
   - `_friendlyError()` 的 HTTP 码映射
   - `parseLocalCommand` / `resolveToAbsolute`（已有断言，收编即可）
   - `parsePastedKey`（已有 18 用例，收编即可）
   - workspace `slug` / `uuidv7` / 头行 JSON（已有断层验证，收编即可）
4. 把 `_scratch/verify-*.dart` → `app/test/logic/`，加 `tools/run-logic-tests.ps1`。

> 现有 3 个 verify 脚本已经是好资产，**问题是它们在 `_scratch/` 里、没人在 CI/提交前会想起跑**。

#### B2. `chat_page.dart` 已到拆分临界点

49KB / ~1400 行，同时含：协议事件状态机、打字机渲染、本地命令派发、附件预留、菜单动作、模型/思考选择器。
→ 建议拆成 `chat_reducer.dart`（纯状态机，可测）/ `chat_widgets.dart`（渲染）/ `chat_commands.dart`（本地命令派发）。
**这件事与 B1 是同一件事的两面**：拆开才能测，能测才敢继续加功能。

#### B3. 无持久化日志、无诊断导出

`engine_service.dart:46` 的 `stdoutBuf` 只活在内存里，App 一重启就没了。每次排查「某供应商不能用」都要：连 adb → 解 APK 里的 `pi.tgz` → 本机起 RPC 复现（phase-19 的方法论）。
→ 建议：
- 引擎 stdout/stderr 落 `logs/engine-YYYYMMDD.log`（滚动保留 3 天，单文件上限）；
- 设置页加**「导出诊断包」**：日志 + 版本 + 设备信息 + 配置快照（**`auth.json` 必须脱敏**）。
- ⚠️ 关键点：`stdoutBuf` 会把**所有非 JSON 行原样收下**，里面可能含 key / token → 落盘与导出前必须过滤。

#### B4. 死代码

`app/lib/data.dart` 只剩自身引用（phase-11 已移除所有导入）→ 删。

#### B5. 静态检查偏松

`analysis_options.yaml` 只有 `flutter_lints`。建议追加 `strict-casts` / `strict-inference` / `strict-raw-types`。

---

### C 类：平台合规与观感 —— **P1**

#### C1. 应用名 / 图标 / 自适应图标 / 启动闪屏（一个上午全做完）

| 项 | 改成 |
|---|---|
| `android:label` | `PiPocket` |
| 图标 | 换自绘图标 + 补 `mipmap-anydpi-v26/ic_launcher.xml`（自适应：前景 + 背景色）+ `roundIcon` |
| 闪屏 | `launch_background.xml` 改成主题色底 + 居中 logo；`LaunchTheme` 加 `values-night` 深色变体，消灭白闪 |
| 通知图标 | 自绘单色 vector（`drawable/ic_stat_engine.xml`），别用 `android.R.drawable.*` |

> 这几项**不影响任何逻辑**，但决定"这是个成品还是 demo"。评审时一眼就能看出来。

#### C2. targetSdk 36 → Android 15+ 强制 edge-to-edge

Android 15 起，`targetSdk ≥ 35` 的应用**强制**全屏边到边，内容会画到系统栏下面。
现在只有聊天页底部做了 `SafeArea`（`chat_page.dart:1075`），**其余页面（引擎页/会话页/设置页）需逐个确认底部 inset**，否则内容会被导航条压住。
→ 建议：真机逐页截图确认（截图是可靠 oracle，uiautomator 对部分 Flutter Text 不给 content-desc）。

#### C3. **引擎资产没有版本号 —— 升级后旧 pi 不会被替换**（真问题）

证据链：
- `engine_setup.dart:53` `assetsStatus()` 只判断 `.installed` marker **存在**；
- `engine_setup.dart:86` `extractPi()` 只要 marker 存在就 `return`；
- `engine_setup.dart:111` marker 里写的只是 `'pi runtime extracted: $n files'` —— **没有任何版本信息**。

**后果**：下次把 pi 从 0.85.1 升到新版本时，老用户升级 APK 后 **引擎资产完全不会更新**，仍跑旧的 pi，且**没有任何提示**。这是个迟早会炸的坑，而且症状会非常难查（"代码明明改了，行为没变"）。

**修法**：
- marker 改成 JSON：`{"assetVersion":2,"piVersion":"0.85.1","files":6000,"builtAt":"..."}`；
- `assetsStatus()` 增加"期望版本"参数（由构建期注入，例如写进 `assets/engine/engine_manifest.json`），比对不一致 → 状态返回 `needsUpdate`；
- 引擎页在 `needsUpdate` 时显示「引擎已更新，需重新安装资产」并允许一键重装（`force: true`）。

#### C4. 未处理预测性返回（Android 13+）

`android:enableOnBackInvokedCallback` 未声明。当前 targetSdk 36 会走兼容路径（收到 `onBackPressed` 的 deprecated 回调）。
→ 与 A1 的 L1 一起做：改成 `OnBackInvokedCallback` 或统一在 Flutter 侧 `PopScope` 处理。

---

### D 类：体验与功能缺口 —— **P1 / P2**

#### D1. ISSUE-028 文件插入未做（用户明确问过）

三条通道、体积闸口、UI 分流方案都已在 `ISSUE-028.md` 写全，**只差实现**。这是用户主动提出的需求，优先级应该高于继续堆设置项。

#### D2. `/` 命令的所有权冲突（**需要你决策**）

当前规则（`ISSUE-029.md` 附录）：**`/` 开头的输入永不发给模型**，未命中就回本地提示。
- ✅ 好处：绝不误发、绝不产生费用，规则干净可解释；
- ❌ 代价：**pi 自己的扩展斜杠命令（`get_commands` 返回的那些）永远用不了** —— 而这些正是 pi 扩展/技能体系的主要入口。

这个张力现在不显眼，但随着 pi 生态扩展会越来越痛。三种处理方式见 §4 判断题。

#### D3. 没有「复制消息 / 重新生成」

基础聊天体验缺口。pi 内置 `/copy` 且 RPC 侧有 `get_entries`，实现成本很低（长按助手消息 → 复制全文）。

#### D4. 长会话的渲染开销

- `chat_page.dart:139` `_items` 是 getter，**每帧 build 都新建一个 List**（`[..._msgs, ..._notices]`）；
- `chat_page.dart:1071` `itemBuilder` 返回的 widget **没有 key** → 列表复用时会重建。

500+ 条消息时会有可测的开销。→ 缓存 `_items`（变更时重算）+ 加 `ValueKey`。

#### D5. 会话多了不能搜

`SessionManager` 只有列表，没有搜索/过滤。会话上百条时体验会崩。

#### D6. 「一键连通性自检」——能把卡住的回归自动化

ISSUE-022 第 4 项的 6 个在线回归（fork/clone/compact/steer + steering/followUp）**至今卡在真实 key 上**，本质是"验证成本 = 手工 + 消耗 token"。
→ 做一个明确的「连通性自检」按钮：发一条最小 prompt（如 `回复 OK`），断言 `message_end` 有非空 content。**一次点击 = 1 次极小额调用**，但能把 6 项回归变成 30 秒的事。
⚠️ 必须用户显式确认后执行（会产生费用）。

#### D7. 无障碍

自绘控件（`ModelChip`、`ThinkingCard`、工具卡折叠头）没有 `Semantics` label，TalkBack 下不可用。成本低，合规性收益明确。

---

## 3. 路线图（建议顺序）

> 原则：**先让 App 可信（不死），再让工程可测（能改），最后再补功能和观感。**

### 批次 A ——「可信」（P0，建议立刻开工）
| # | 事项 | 成本 |
|---|---|---|
| A1-L1 | 返回键 → `moveTaskToBack`；fg Service 与引擎真实状态绑定 | ~30 行 |
| A2/A3 | `WidgetsBindingObserver`：resumed 对账 + 崩溃指数退避自愈 | 半天 |
| C3 | 引擎资产版本号 + 升级提示 | 半天 |

**验收**：返回键退出再进来，引擎还活着；引擎异常退出时通知栏同步消失；升级 APK 后引擎资产会提示更新。

### 批次 B ——「底座 + 观感」（P1）
| # | 事项 | 成本 |
|---|---|---|
| B1 | 抽出 `EventHandler`/`chat_reducer`，收编 3 个 verify 脚本进 `app/test/logic/` + 一键脚本 | 1 天 |
| B2 | 拆 `chat_page.dart` | 半天 |
| B3 | 引擎日志落盘 + 诊断导出（含脱敏） | 半天 |
| C1 | 应用名/图标/自适应图标/闪屏/通知图标 | 半天 |
| C2 | edge-to-edge 逐页确认 | 2 小时 |
| B4/B5 | 删死代码 + 收紧 lint | 1 小时 |

### 批次 C ——「功能缺口」
| # | 事项 |
|---|---|
| D1 | ISSUE-028 文件插入（图片/文本/大文件三通道） |
| D3 | 复制消息 / 重新生成 |
| D4 | 长会话渲染优化 |
| D6 | 一键连通性自检（可把 ISSUE-022 剩余回归关闭） |
| D5/D7 | 会话搜索 / 无障碍 |

---

## 4. 需要拍板的四件事

### 判断题 1：引擎生命周期做到哪一档？
- **A. L1 + L2（推荐）** —— 半天工作量，解决 90% 的"引擎自己死了"问题，L3 留作架构演进；
- B. 只做 L1 —— 30 行，立刻止血，但系统回收 Activity 的情况仍会死；
- C. 直接上 L3（原生 Service 托管）—— 最彻底，1~2 天，且需要改动通信层。

### 判断题 2：先做稳定性还是先做 ISSUE-028 文件插入？
- **A. 先稳定性（推荐）** —— 现在"引擎会在后台自己死"，做新功能等于在流沙上盖楼；
- B. 先文件插入 —— 用户明确提过的需求，能立刻看到价值。

### 判断题 3：`/` 开头的命令归谁？
- **A. 保持现状**：`/` 全归 App，零误发风险，代价是 pi 扩展命令不可用；
- **B.（推荐）两段路由**：先查本地命令表 → 未命中则查 `get_commands`（**本地 RPC，零费用**）→ 命中 pi 命令就发出去，仍未命中才回本地提示。**误发风险为零**，因为"是否发送"在发之前就确定了；
- C. 给 App 命令加独有前缀（如 `:`）—— 直觉差，不推荐。

### 判断题 4：要不要做「一键连通性自检」（D6）？
- **A. 做（推荐）** —— 能把 ISSUE-022 卡住的 6 项回归一次性关闭，代价是每次点击消耗极小额度 token；
- B. 不做 —— 保持"绝不自作主张花钱"。

---

## 5. 明确不建议做的事（及理由）

| 不做 | 理由 |
|---|---|
| 在 Flutter 层硬砍包体 | 引擎资产占 90%，Flutter 侧优化收益 <1MB；要真瘦身必须动 node（重编译 / 裁 ICU 的 31.6MB），是独立课题 |
| 为 Play 上架改 SAF 单目录授权 | 当前是自签名侧载分发，`MANAGE_EXTERNAL_STORAGE` 合法且已在用；上架是另一个产品决策 |
| 引入 `file_picker` / 第三方插件 | 项目风格是自写 MethodChannel（已有 3 个），保持一致 |
| 现在就做多会话并行 | pi 是单 runtime、切会话 = 重载，架构层不支持；UI 上应**明示"同时只有一个活跃会话"**即可 |
| 大改主题系统 | 亮度 × 种子色的方案已经够用 |

---

## 6. 附：本次评审采集到的原始数据

```
# APK 构成（python zipfile 统计）
文件总数 390，解压总计 126.8MB
lib(native)      10 个    65.3 MB
flutter_assets   32 个    60.4 MB
dex               1 个     0.8 MB
res/META        333 个     0.2 MB

# 真机（Xiaomi 25053RP5CC / serial 02888C1205441540）
versionCode=1  versionName=1.0.0  minSdk=24  targetSdk=36
lastUpdateTime=2026-09-21 03:24:54
/dev/block/dm-62  973G  528G  445G  55%  /data/user/0
```

