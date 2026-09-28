# ISSUE-071 错误映射三缺口：缺 key 大小写敏感（F2b）/ 410 下架落兜底（F2c）/ 网络类 hero 与气泡文案不一致（F2d）

> **状态**：✅ 三处代码已修 + 单测覆盖；**真机覆盖面**：F2d **真机 PASS**（2026-09-28，v1.1.6/118 含 F2d 的验证包），
> F2b **不可验证**、F2c **未命中该分支**、F2d-2 **无对应真机场景**。
> **归属**：与 **ISSUE-068**（真机 410 `ModelDeprecated`）互补——ISSUE-068 记「默认模型被下架」的事实，
> 本 issue 记「App 的错误映射认不出这类原始错误」的**展示/归因**缺口。
> **落盘**：2026-09-28 平板侧 phase-84 会话登记（代码由 tb-fix 在授权写盘范围内修；v1.1.7/119 为统一发布版本）。

## 背景：同一条原始错误有两个归因实现

| 展示面 | 实现 | 代码 |
|---|---|---|
| 引擎页 hero 副标题 / 自检回执 | `friendlyError()`（动作行 + `原始错误：<raw>`） | `app/lib/chat_reducer.dart:100-150` |
| 聊天页错误气泡（标题 + 解释 + 动作路由） | `piErrorInfo()` | `app/lib/error_attribution.dart:34-127` |

两处若「认得的模式集合」不一致，同一条错误就会出现**两个不同文案**——F2d 正是这种不一致的真机证据。

## F2b —— `No API key for <provider>/<model>`（小写 k）落兜底

- **现象（代码推导 + 单测锁死）**：pi 的缺凭证文案是
  `No API key for deepseek/deepseek-v4-flash`（**小写 k**），而修前
  - `chat_reducer.dart:104-107`：`r.contains('API Key')` **大小写敏感**；
  - `error_attribution.dart:39`：只认 `'invalid api key'` / `'API Key 无效'`。
  ⇒ 整类落到兜底（hero：`请求失败。`；气泡：title=原文、`route=none`、无动作按钮），用户既看不到原因也拿不到动作。
- **修法**：
  - `chat_reducer.dart:103-111`：引入 `final lower = r.toLowerCase();`，401/403 家族改为 `lower.contains('api key')`（大小写无关），文案不变；
  - `error_attribution.dart:48-60`：**单独成案**（标题 `未配置 API Key`，不谎报 401——真机这条文案没有 HTTP 状态码），
    匹配 `lower.contains('no api key') || lower.contains('missing api key')`，`route = ErrorRoute.provider`，动作 `前往供应商设置 →`。
- **真机**：**不可验证（如实）**——设备上 3 家凭证齐全（`_scratch/tb81/evidence2/K1_providers.md`），
  构造缺 key 需删除用户凭证（禁止操作）⇒ 未构造（`evidence2/TASK6_REPORT.md` §5）。由单测替代：
  `friendly_error_test.dart:25-34`、`error_attribution_test.dart:50-61`。
- **旁证（不等于 F2b）**：断网失败在聊天页气泡被正确归因为网络类（`evidence2/f22_chat_messages.xml`），
  说明「归因到具体动作行」的链路在气泡侧是通的。

## F2c —— `410 / 模型已下架` 不在任何已知模式里 → 落兜底

- **触发事实（真机，手机侧）**：`issues/ISSUE-068.md` 记录的原子错误
  `410: {"type":"ModelDeprecated","message":"Model kimi-k2.6 has been deprecated. Use kimi-k2.7-code instead."}`
  （空会话首条消息即失败、`$0.00` 不计费；同一凭证下换模型立即成功 ⇒ 非凭证/非网络）。
- **现象**：`410`/`Gone`/`delisted`/`已下架` 修前都不在 `friendlyError` 与 `piErrorInfo` 的任何已知模式里 → 兜底 `请求失败。`。
- **修法**（两处同一动作语义：`该模型已被供应商下架或不可用 → 到「设置 · 模型」改选可用模型；若是默认模型…`）：
  - `chat_reducer.dart:120-134`：新增分支，**位置在 5xx 之后**——保证 `503 Service Unavailable` 里的 `unavailable`
    仍归服务端异常（单测锁：`friendly_error_test.dart:107-109/154-155`）；
  - `error_attribution.dart:79-106`：因该文件**没有 5xx 分支**，`unavailable` / `not available` 要求**同句出现 `model`**
    （`:94-95`），免得把服务端故障误指到「设置 · 模型」；`503` 不被抢走有单测（`error_attribution_test.dart:82-83`）。
- **真机**：**未命中该分支**（平板两轮失败都是断网，走网络/兜底属正确，`evidence2/TASK6_REPORT.md` §4）。
  由单测替代：`friendly_error_test.dart:69-109`（含 ISSUE-068 真机 410 原文逐字）、`error_attribution_test.dart:63-83`。

## F2d —— 网络类错误：引擎页 hero 与聊天页气泡文案不一致 —— **真机 PASS**

- **触发事实（真机原文，`evidence2/TASK6_REPORT.md` §5）**：
  - **修复前 hero**（走 `friendlyError`）：`自检失败：请求失败。（原始错误：Connection error.）` ← 兜底动作行；
  - **同一错误在聊天页气泡**（走 `piErrorInfo`）：`网络连接失败或超时 / 检查网络、代理（httpProxy）与空闲超时（httpIdleTimeoutMs）。 / 查看网络设置 →`。
- **根因**：修前 `friendlyError` 的网络分支只认 `timeout | ETIMEDOUT | ECONNREFUSED | ENOTFOUND`，
  `Connection error.` 落兜底；而 `piErrorInfo` 的网络分支认 `connection`/`socket`/`network`/`超时`/`连接失败`/`网络`。
- **修法**：`chat_reducer.dart:135-145` 网络分支改为**大小写无关**（`lower.contains`）并与 `piErrorInfo` 对齐：
  至少覆盖 `connection`、`socket`、`network`、`timed out`、`timeout`、`etimedout`、`econnrefused`、`enotfound`、`超时`、`连接失败`、`网络`；
  动作文案 `网络不可达或超时 → 检查网络；若用了自定义 Base URL，确认其可访问。`。
  `error_attribution.dart:107-114` **原样未动**（它本来就认这些词）。
- **真机复验（task-15，含 F2d 的 v1.1.6/118 验证包，断网自检）—— PASS**（`_scratch/tb81/evidence4/TASK15_REPORT.md` V2）：
  - 实装包与构建产物 sha256 逐字节相同（`CE7629F6…A084`，70,357,225 B）；
  - hero 逐字原文（`v2_f2d_fail_1.xml` / `.png`）：
    `自检失败：网络不可达或超时 → 检查网络；若用了自定义 Base URL，确认其可访问。（原始错误：Connection error.）`
  - 聊天页气泡**未回归**（`v2_chat_bubble.xml`）：`网络连接失败或超时 / 检查网络、代理（httpProxy）与空闲超时（httpIdleTimeoutMs）。 / 查看网络设置 →`
  - ⇒ 修复前 hero 兜底 vs 气泡具体的**不一致已消除**；`（原始错误：Connection error.）` 仍在（F2a 未回归）。

## F2d-2 —— `unknown model` 等模型措辞的**预防性**匹配（真机无对应场景）

- `chat_reducer.dart:123-124`、`error_attribution.dart:89-93` 把 `unknown model` / `unsupported model` / `invalid model`
  归到「模型不可用」分支，与 F2c 共用动作文案；代码注释自标「**预防性**措辞（task-10 真机复核后若与实际文案不符，只改这一处）」。
- **task-10 真机结论（`_scratch/tb81/evidence3/TASK10_REPORT.md`）**：出厂默认 `deepseek/deepseek-v4-flash`
  （官方目录中不存在）在新建会话里被解析为 **`deepseek · deepseek-v4-pro`** 并**正常回复 `OK`**（8.5s，无任何错误卡/气泡；
  证据 `p2_new_session_chip.xml`、`p2_turn_1.xml`）⇒ **真机上不产生 `unknown model` 类原始错误**。
- ⇒ **F2c/F2d-2 无需因该场景扩展措辞**（task-15 V4 同样结论：无可抄录原文）。该预防性分支保留，但**尚无真机触发样本**。

## 单测与闸门（修前后差异）

| 项 | 修前 | 修后 | 来源 |
|---|---|---|---|
| 新增/扩写用例 | — | `app/test/logic/friendly_error_test.dart`（**新文件**，40+ 断言）+ `app/test/logic/error_attribution_test.dart` 扩写 | 两个文件现状 |
| 修前失败数 | **16 项 FAIL**（口径来自平板侧 task 派单） | — | **`[未验证]`：`_scratch/tb81/` 内未找到修前测试原始日志**；该数字无法独立复核 |
| 修后闸门 | — | `dart analyze` exit 0；`pwsh tools\run-logic-tests.ps1` → **19/19 全绿**（Lead 独立复跑） | `_scratch/tb81/backlog.md:14`、`_scratch/ph3c/logic-tests.txt`（18/18 为手机 B11 分支态） |
| 反弹保护 | — | `503 Service Unavailable` 仍走 5xx；402/429/缺凭证优先级不被网络分支抢走 | `friendly_error_test.dart:106-109/150-155` |

> **口径提醒**：`friendly_error_test.dart` 引用了**修后新增**的 `selfTestFailureReceipt`，
> 因此该文件在**完全未修**的代码上**无法编译**。「16 FAIL」只可能来自「部分改动后」的中间态，
> 在拿到原始日志前**不要**把它写成已核实的数字。

---

## 附：ISSUE-061（compact stall）本轮状态 —— **不可判定（未构成有效对照）**，**不是结论**

> 本节只登记「跨供应商对照」这一步的执行结果与我方口径，**不代表 ISSUE-061 的结论有任何变化**；
> ISSUE-061 的主结论仍以 `issues/ISSUE-061.md` 与 `docs/acceptance.md` §6 O11/O12 为准。

- **task-7 K3（deepseek 官方通道对照）**：先把 `httpIdleTimeoutMs` 临时降到 30 秒 → 重启引擎（引擎页原文 `空闲超时 30s`）
  → 新建会话选 `deepseek/deepseek-flash` → 发最小消息 `OK`（1 次调用）→ 菜单「立即压缩上下文」→ 点「压缩」。
  **回执原文**：`压缩中…` → `会话太小，无需压缩（未调用模型）` → 对话框关闭、无后续回执
  ⇒ **App 侧主动短路：未发出任何 provider 请求** ⇒ 无法比较 stall 行为
  ⇒ **判「不可判定（未构成有效对照）」**（`_scratch/tb81/evidence2/TASK7_REPORT.md` K3）。
  随后 `httpIdleTimeoutMs` **已还原**为默认 5 分钟并重启引擎（`k3_timeout_restored.xml`、`k3_engine_restored.xml`）。
- **task-16 大会话重测（已完成，`_scratch/tb81/evidence5/TASK16_REPORT.md`）**：用 bash filler 把上下文灌到 **9%**
  （会话确实很大；按 phase-74 标定反推 ≈23k 量级，**token 数本身未实测**）→ 触发压缩**两次，均在 3–5 秒内被客户端立即中止**：
  hero 逐字 `已中止` / `请求失败。` / `原始错误：Request was aborted`（耗时 +5.2s / +3.2s；费用 $0.05 → $0.06）。
  ⇒ **不是「3 分钟无回执」的 stall 形态，但压缩也没有完成** ⇒ **既非 stall 也非成功**，**不构成** ISSUE-061 需要的「快速成功」对照。
  同轮还登记一条映射缺口（顺带，未修）：`Request was aborted` 在 hero 上落到兜底 `请求失败。`（`原始错误：…` 正常保留）——
  若要更友好，可把 abort/取消类映射为「已中止」（**候选，未拍板**）。
- **K3 干净重试（task-20，`_scratch/tb81/evidence5/K3_RETRY_AND_BC_REPORT.md` ①）**：`am force-stop` 清场后新进程、**无残留对话框**，
  选 `opencode-go/deepseek-v4-flash`（任务书指定的 `opencode-go/deepseek-v4.1-flash` **在 picker 的 37 项中不存在**，
  见 phase-84 的 picker 全量枚举）→ **abort 再次复现（累计第 3 次：task-16 两次 + 本次一次）**：tap 后 **+3.6 秒**，hero 逐字
  `请求失败。 / 原始错误：terminated` 与 `已中止 / 请求失败。 / 原始错误：Request was aborted`
  ⇒ 按协议**立即停手，未做第三次**。
  取证（本轮主要产出）：`adb logcat -d -t 600`（tap 后 3.6s 立即抓，602 行）**无任何 App 侧错误行**；
  诊断包 `k3r_diagnostics.txt`（152 行）**完全没有 compact/abort/terminated 行** ⇒ 与 **ISSUE-073 第一部分（F4/ISSUE-034）**一致：
  **客户端中止、日志层无痕**。
- ⇒ **ISSUE-061 跨供应商对照维持「不可判定」**：abort 已在**两轮共 3 次**复现且日志无痕，**既不能判成功、也不能判 stall**；
  唯一进一步手段是 **Phase-4 诊断版 APK**（落 compact 请求/响应帧 + 时间戳；phase-67 曾计划、phase-74 因 stall 未复现而撤销）⇒
  **Lead 未批准，挂起**。**不得**写成「stall 已解决」或「已对照完成」。
- **休眠假设复核结论（2026-09-29，task-22 零 token 复核，`_scratch/tb81/evidence5/SLEEP_HYPOTHESIS_REVIEW.md`）——判定：部分成立**：
  - **三次 compact `aborted` 的「休眠成因」被证伪**（判据四条）：① 三次 abort 时 `screen_off_timeout` 均为 **30 分钟**，
    而 abort 只发生在**最后输入后 3.2–5.2 秒** ⇒ 屏不可能自动熄灭（"屏在 tap 前已灭"也不成立：已灭则 tap 不生效、确认框打不开）；
    ② 三次 abort 都落在**"醒着"签名**上（屏真睡时是 `Asleep` + `mCurrentFocus=com.android.systemui` + dump 零节点 +
    `could not get idle state` + tap 报 `Argument expected after "tap"`）；
    ③ 覆盖 abort 的 **14 秒 logcat（602 行）**里 `mWakefulness|SCREEN_OFF|SCREEN_ON|Display|PowerManager|WakeLock|Doze|abort` **0 命中**；
    ④ 唯一 `kill` 行 `libc: kill: send 9 to pid -31038` 已定位为小米 `com.xiaomi.aicr:searchDataService`（uid 10108）
    自己 `System.exit(0)` 后 **3.0 秒**的 pid/cgroup 回收（下一行 `debug pid reuse, real pid -31038` 明证），与 App(4291)/引擎(17753) **无关**。
  - **仅 ① 那一次 `terminated` 仍成立**（700 行生成请求持续 **>5 分钟**、跨过 5 分钟息屏点、随后实测 `Asleep`），
    但**无一条日志把息屏与 terminated 直接钉住** ⇒ 标 **「高度可疑、未验证」**，**不写成结论**。
  - **反例留档**：① 中屏睡了 **157 秒却无 abort**，因为当时**没有在飞请求** ⇒ **休眠不是充分条件**；
    三次 abort 时屏可证为醒、timeout 30 min ⇒ 对 compact abort 而言**休眠也不是必要条件**。
  - ⇒ 口径：compact 的 `Request was aborted` 是 **App/pi RPC 层的客户端中止**，**"休眠"不能作为其成因**；
    ISSUE-061 **维持「不可判定」**不变（真机协议教训见 `docs/progress.md` phase-84 环境坑 #10）。
- **过程坑（影响判据可信度，如实记录）**：K3 第一次点「压缩」连续 3 次无响应、对话框停留 227s+，一度像 stall；
  **根因是操作竞态而非 stall**——`uiautomator dump` 进行中发出的 `input tap` 会被吞掉；
  改「先 tap → 等 1s → 再 dump」后一次成功（`TASK7_REPORT.md` K3-3）。

## 关联

- **ISSUE-068**（`opencode-go/kimi-k2.6` 已下架 → 410；本 issue 是其**展示层**补充）
- **ISSUE-070**（F1/F2a：第一轮失败因 `split('\n').first` 丢 raw 而无法归因，与 F2b 的形状吻合）
- **ISSUE-074**（F5：出厂默认模型 id 不存在 —— task-10 已定性「无功能影响、仅显示不一致」）
- **ISSUE-061**（compact stall；本轮跨供应商对照**维持「不可判定」**：task-7 K3 短路、task-16/task-20 两轮 3 次 abort、日志无痕）
- **ISSUE-075**（会话行点击静默 no-op，同属「无异常⇒无提示」族）
- 代码：`app/lib/chat_reducer.dart:100-173`、`app/lib/error_attribution.dart:34-127`
- 真机：`_scratch/tb81/evidence2/TASK6_REPORT.md` §4/§5、`_scratch/tb81/evidence4/TASK15_REPORT.md` V2/V4、
  `_scratch/tb81/evidence3/TASK10_REPORT.md`、`_scratch/tb81/evidence2/TASK7_REPORT.md` K3、
  `_scratch/tb81/evidence5/TASK16_REPORT.md`（abort ×2）、`_scratch/tb81/evidence5/K3_RETRY_AND_BC_REPORT.md` ①（abort 第 3 次 + 取证）、
  `_scratch/tb81/evidence5/SLEEP_HYPOTHESIS_REVIEW.md`（休眠假设复核：三次 compact abort 的休眠成因**被证伪**）
- 单测：`app/test/logic/friendly_error_test.dart`、`app/test/logic/error_attribution_test.dart`
