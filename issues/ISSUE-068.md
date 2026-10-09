# ISSUE-068 默认模型 `opencode-go/kimi-k2.6` 已被 opencode-go 网关下架 → 手机空会话首条消息 410 失败（同 id 在 moonshotai-cn 正常）

> **状态**：🆕 2026-09-28 phase-82 真机发现，**未修**（本轮只登记事实与候选处置，不拍板）。
> **性质**：**随包资产的内置 provider→model 默认表过期**——表里给 `opencode-go` 指定的默认 id 已被**该网关**下架
> （**不是**模型本身被全局弃用、**不是**凭证问题、**不是**网络问题、**不是** App 逻辑回归）。
> **发现场次**：phase-82（`_scratch/ph2_report.md` §I2）+ 独立验证（`_scratch/ph2_verify.md` §0 第 8 行）；
> **phase-83 由 B10 对照闭环**（`_scratch/ph3_report.md` §①B10）。
> **⚠️ 与初次报告措辞的两处更正**：
> ① 初稿曾写「`opencode-go` 目录里没有 `kimi-k2.7-code` ⇒ 用户无可用替代」——**已被推翻**（见本文 §4）；
> ② 初稿曾把 410 读作「供应商下架了该模型」——**phase-83 B10 证明该 id 在 `moonshotai-cn` 通道正常回复 `OK`**
> ⇒ 正确表述是「**opencode-go 网关侧下架了该 id**」（见本文 §6）。两处差异与理由均显式留档。

## 1. 现象（原文）

错误卡节点 `content-desc` 原文（`_scratch/ph2/p4_08_reply.xml`；因属性值含双引号，uiautomator 改用单引号包裹整属性）：

```
请求失败。

原始错误：410: {"type":"ModelDeprecated","message":"Model kimi-k2.6 has been deprecated. Use kimi-k2.7-code instead."}
```

- 截图：`_scratch/ph2/p4_08_reply.png`（错误卡在聊天页可见，统计条 `上下文 1% · $0.00 · 3 条`）。
- 同一原文亦见 `_scratch/ph2/p4_13_closed.xml` 的节点 `bounds=[56,1340][1384,1852]`（独立验证逐字核对，`_scratch/ph2_verify.md` §3）。
- 计费：`$0.00`，**失败请求不计费**（`_scratch/ph2_report.md` §②）。
- **关键对照（phase-83 B10）**：**同一个模型 id** 换到 `moonshotai-cn` 通道（chip 原文 `moonshotai-cn · kimi-k2.6`）
  发同一条最小消息（`Reply with exactly: OK`）→ **模型正常回复 `OK`**（截图 `_scratch/ph3/b10_07_reply2.png`），
  **无 401、无 410**，统计条 `· $0.00 · 3 条`（`_scratch/ph3/b10_08_stats.xml`）
  ⇒ **410 是 `opencode-go` 网关侧下架了该 id，不是「模型 `kimi-k2.6` 被弃用」**。

## 2. 复现环境

| 项 | 值 | 证据 |
|---|---|---|
| 设备 | OPPO PMA110 `3B1647011PA00000`，Android 16 / ColorOS，1440×3168@640dpi = 360×792dp | `_scratch/ph2_report.md` 头部 |
| App | `com.pipocket.pipoc` **v1.1.5 / 117**（双 flavor 同版本） | `_scratch/ph2_report.md` §④ |
| 引擎资产 | **assetVersion 5 / pi 0.87.1**（`pipocket/app/assets/engine/engine_manifest.json`） | 本文 §4 |
| 凭证 | **仅 1 家 = `opencode-go`** | `_scratch/ph2/p1_06_catalog.xml`、`_scratch/ph2/fix_10_sheet.xml`（picker 全 `opencode-go/*`） |
| 触发路径 | **空会话/开箱状态**，chip 停在 `opencode-go · kimi-k2.6`，第一条消息即失败 | `_scratch/ph2/p1_00_home.xml`、`_scratch/ph2/fix_09_chat.xml` |
| 费用 | 该次 `$0.00`（失败不计费；同凭证另一次成功调用显示 `<$0.01`） | `_scratch/ph2_report.md` §② + `_scratch/ph2_verify.md` §5.1 |
| **对照通道（phase-83 B10）** | `moonshotai-cn · kimi-k2.6` → 回复 `OK`，无 401/410，`$0.00` | `_scratch/ph3/b10_04_chip.xml`、`b10_07_reply2.png`、`b10_08_stats.xml`；`_scratch/ph3_report.md` §①B10 |
| phase-83 凭证基线 | 开场实测 `已配置 3 家` = `opencode-go` / `moonshotai-cn` / `deepseek`（**用户自己在 21:26 前后配置，非异常**） | `_scratch/ph3/baseline_00_current.xml`、`baseline_04_providers_catalog.xml`；`ph3_report.md` 头部 |
| B10 prompt 偏差（如实） | Lead 指定中文「只回复两个字母 OK」，但 `adb shell input text` **打不了中文** ⇒ 用 ASCII 等价句 `Reply with exactly: OK` | `_scratch/ph3_report.md` §③.2 |

## 3. 定位（强证据链）

1. **手机侧 chip 就是被下架的那个模型**
   - `p1_00_home.xml` 原文：`opencode-go · kimi-k2.6`；占位文案 `引擎已就绪：kimi-k2.6 · off&#10;输入问题开始对话。`
   - 引擎重启后仍是它（`fix_09_chat.xml` 原文同上）；phase-82 两次取证一致。
2. **设置页的「默认供应商 / 模型」仍是出厂值，且指向无凭证的供应商**
   - `p1_01_settings.xml` 原文：`默认供应商 / 模型&#10;点选（引擎在线）· 下次启动生效&#10;deepseek/deepseek-v4-flash`
   - 而凭证只有 `opencode-go` ⇒ 出厂默认 `deepseek/deepseek-v4-flash` **不可用**，引擎必须回落。
3. **回落落到了「assetVersion 5 内置的 opencode-go 默认模型」= `kimi-k2.6`**（这是根因所在）
   - 直接从**随包资产** `pipocket/app/assets/engine/pi.tgz`（sha256 `3B4FBD3B281CD5E2D08406C1066105E068B915FD1AE945404C5BEAB854A84096`）
     解出 `pi-apk/dist/core/model-resolver.js`，第 40 行原文：
     ```js
     "opencode-go": "kimi-k2.6",
     ```
     （上下文：`export const defaultModelPerProvider = { … }`，`model-resolver.js:10`）
   - 选择机制（同文件 `:517-527`，注释原文 `// 4. Try first available model with valid API key`）：
     遍历 `defaultModelPerProvider`，取**第一个「默认模型 id 出现在可用模型快照里」的 provider**。
     只有 `opencode-go` 有凭证 ⇒ 命中 `opencode-go`/`kimi-k2.6`。
   - 于是「**该网关已把此 id 下架**」与「引擎仍把它当默认」叠加 → 首条消息必吃 410。
     **注意区分两件事**：`model-resolver.js` 的表本身**没错**（它写的 id 在目录里存在，
     见 §4 目录仍列 `kimi-k2.6`），**过期的是「把哪个 id 当默认」这个选择**——默认值没有跟着网关下架走。
4. **不是凭证/网络问题，也不是「模型被全局弃用」**（三条反证）：
   - 同一 `opencode-go` 凭证下，Phase-82 第二次调用 `opencode-go/deepseek-v4-flash-vision-exp` 立即成功
     （回复逐字命中探针图内容）；全程未断网。见 `_scratch/ph2_report.md` §I2、`_scratch/ph2_verify.md` §2。
   - **phase-83 B10**：同一模型 id `kimi-k2.6` 在 `moonshotai-cn` 通道正常回复 `OK`（`$0.00`，无 401/410）
     ⇒ 410 的语义是「**opencode-go 这个网关不可用该 id**」，而不是「id 本身被弃用」。
     见 `_scratch/ph3/b10_04_chip.xml`、`_scratch/ph3/b10_07_reply2.png`、`_scratch/ph3_report.md` §①B10。
   - 供应商的错误提示 `Use kimi-k2.7-code instead` 与本资产目录里**确实存在**的 `kimi-k2.7-code` 对得上（§4）
     ⇒ 迁移路径存在，只是默认值没改。

## 4. 关键更正：`opencode-go` 目录里**有** `kimi-k2.7-code`（「无可用替代」不成立）

初次取证（`_scratch/ph2/fix_10_sheet.xml`）列出 7 项且无 kimi 系列。**但那 7 项只是 picker 的第 1 屏**
（顺次 = `minimax-m3 / qwen3.8-flash / deepseek-v4-flash / deepseek-v4-flash-vision-exp / deepseek-v4-pro /
deepseek-v4.1-flash / glm-5.1`，与 phase-81 逐屏 dump 的 screen 1 **逐项相同**）。全量证据如下：

| 方向 | 证据 | 结论 |
|---|---|---|
| 随包资产目录 | 从 `pipocket/app/assets/engine/pi.tgz` 解出 `pi-apk/node_modules/@earendil-works/pi-ai/dist/providers/data/opencode-go.json` | **30 个模型 id，含 `kimi-k2.7-code`**（kimi 家族：`kimi-k2.6`、`kimi-k2.7-code`、`kimi-k3`） |
| 手机真机 picker（phase-81，v1.1.5，OPPO） | `_scratch/ph/ph09b_d8_picker_screens.txt` screen 3（`…/ph09b_d8_picker_screen03.xml`）：`kimi-k2.6` 与 `kimi-k2.7-code` **同屏相邻可见**；全量 32 项见 `_scratch/ph/ph09b_d8_picker_models.txt:15-17` | **`kimi-k2.7-code` 在手机上可见、可选中** |

**为什么容易误判**：picker 单屏 7–8 行、全量 32 项需滚 14 屏；只看第 1 屏会得出「目录里没有」。
这正是 phase-81 已更正过一次的 **D8「可见性假象」**（`pipocket/docs/acceptance.md:117-122`、
`pipocket/issues/INDEX.md:195`：`kimi-k2.6` 其实在列表第 13 行，上轮「没滚到底」就下了结论）。
⇒ 本 issue **不再声称「无可用替代」**；正确表述是「**替代模型就在目录里，但内置默认值没跟着更新，用户得自己滚到第 3 屏手动切**」。

## 5. 影响

- **开箱/空会话第一次对话直接失败**（首条消息 410），用户看到的是一个英文 JSON 原始错误，无「换模型」引导。
- **自救路径存在且零成本**：切模型是本地 RPC `set_model`（`pipocket/app/lib/chat_page.dart:509`），无模型调用、零 token
  （`_scratch/ph2_report.md` §②）；**在 picker 往下滚到第 3 屏即可选中 `kimi-k2.7-code`**（与 `kimi-k2.6` 同屏相邻，
  见 §4）或任一可用模型，随后正常对话。**不存在「无可用替代」**。
- 影响面**仅限「未主动选过模型」的默认路径**：已保存过模型的会话/用户不受影响。
- 与 ISSUE-061（compact）无关；与 ISSUE-063 的 D8 是**同一个 picker 可见性坑的第二次显形**，但本次错在内置默认值本身过期。

## 6. B10 判定结果（原「待证假设」已闭环：**H2 单点下架**，但表的过期是系统性的）

同一张内置默认表里**不止 `opencode-go` 指向 `kimi-k2.6`**（`_scratch/pi0871-apk/pi-apk/dist/core/model-resolver.js`
即随包 `pipocket/app/assets/engine/pi.tgz` 内的同名文件）：

| 行 | 该行的默认值 |
|---|---|
| `:23` | `openrouter: "moonshotai/kimi-k2.6"` |
| `:33` | `moonshotai: "kimi-k2.6"` |
| **`:34`** | **`"moonshotai-cn": "kimi-k2.6"`** |
| `:39` | `opencode: "kimi-k2.6"` |
| `:40` | `"opencode-go": "kimi-k2.6"`（= 本 issue 根因） |
| `:43-44` | `cloudflare-workers-ai` / `cloudflare-ai-gateway` → `@cf/moonshotai/kimi-k2.6` |

**两假设与判定（phase-83 B10 实测）**：

- **H1（跨 provider 系统性弃用）**：若该 id 被普遍弃用，则表里所有指向它的 provider 首条消息都会 410。→ **否定**。
- **H2（单点下架）**：若只有 `opencode-go` 网关下架，其它 provider 仍持有该 id，则正常。→ **成立**。

**判定证据**：`moonshotai-cn · kimi-k2.6` 发最小消息 → **回复 `OK`**、无 401/410、`$0.00`
（`_scratch/ph3/b10_04_chip.xml`、`b10_07_reply2.png`、`b10_08_stats.xml`；`_scratch/ph3_report.md` §①B10）。

**结论口径（重要区分）**：

1. **410 是 `opencode-go` 网关侧的 id 下架**，不是「`kimi-k2.6` 被弃用」，也不是全局问题；
2. 但**根因仍是那张内置默认表**：它把 `opencode-go` 的默认锁在一个**已被该网关下架的 id** 上，
   而**同一个 id 在别的 provider 还能用**这件事恰恰说明「表里写死 id」这种做法会随任一方下架而失效；
3. 因此 §7 候选处置 #1 的「整表复核」**依然建议做**，但理由是**稳健性**，不是「当前已普遍失效」。

> 附注：`moonshotai-cn` 凭证在 phase-82 曾因取证事故被误增并已还原（`_scratch/ph2_report.md` §I1）；
> phase-83 的凭证基线是用户自己配好的 3 家（`opencode-go` / `moonshotai-cn` / `deepseek`），
> B10 用其中一家，属正常取证前提，与本 issue 的结论无关。

## 7. 候选处置（**三条并列，均未拍板**）

1. **资产侧：更新内置默认表 + bump `assetVersion`**——把随包 pi 资产 `dist/core/model-resolver.js` 里
   **provider→model 默认值表**（`defaultModelPerProvider`）中 `"opencode-go"` 的默认模型从 `kimi-k2.6`
   改为目录里**已有**的 `kimi-k2.7-code`（**不需要新增模型**，改的是默认值本身）。
   代价：须 bump `assetVersion` + 重打 APK，与 B8/O8 一类「资产变更」同流程；收益：开箱即用，一处改动覆盖所有新安装。
   **建议顺带整表复核 §6 那 7 处指向 `kimi-k2.6` 的表项**（理由 = 稳健性：任一方网关下架即失效；
   当前 H2 已证明其它 provider 仍可用，不属紧急）。
2. **App 侧**：对 `410 ModelDeprecated`（或更宽的「模型不可用」类错误）做**友好归因 + 一键切到可用模型**的引导，
   而不是原样展示 JSON。代价：错误卡文案/交互层改动，较小；不解决根因但显著改善可恢复性。
   一键目标可直接指向目录里已有的 `kimi-k2.7-code`（见 §4）。
3. **UI 口径**：设置页把「**默认供应商/模型**（`settings.json` 里那个出厂值）」与「**实际生效模型**（chip 上真正在跑的）」
   显式区分，避免用户以为跑的是 `deepseek/deepseek-v4-flash`。代价：文案/展示层；对老用户最直观。

> 三者互不排斥。**本条不拍板**：需产品/Lead 决定「先重打资产」还是「先做 App 侧兜底」，以及是否顺带修 §3 的回落口径。

## 8. 未验证 / 边界（如实）

- `kimi-k2.7-code` 只验证到「**在目录里、在手机上可见可选**」，**没有真正用它跑过一次调用**
  （phase-82 的计费预算给了 O5 探针与 410 复现；phase-83 的 D3/B9/B10 用的是 `deepseek-v4.1-flash` /
  `deepseek-v4-pro` / `moonshotai-cn·kimi-k2.6`，**都不是 `kimi-k2.7-code`**）。
- **410 的下架范围未穷举**：只证明 `opencode-go` 侧 `kimi-k2.6` 不可用、`deepseek-v4-flash-vision-exp` 可用；
  `opencode-go` 目录其余 28 项是否也已被网关下架**未逐项探活**。
- 供应商是否还会继续下架目录里的其它模型（`kimi-k2.6` **仍在目录里**就是证据：**目录 ≠ 网关可用性**）**未评估**。
- B10 用的是 ASCII 等价句 `Reply with exactly: OK`（`adb shell input text` 打不了中文），
  与 Lead 指定的中文 prompt **不等价**；对「该 id 是否可用」的判定不受影响（但如实记录偏差，`_scratch/ph3_report.md` §③.2）。
- `auth.json` / `settings.json` 内容不可读（release 无 `run-as`），「出厂默认值确实未被人改过」只有设置页 UI 节点树证据
  （`p1_01_settings.xml`）+ 独立复跑（`_scratch/ph2_verify.md` §1.1），非字节级。

## 9. 依据（证据文件清单）

- `_scratch/ph2_report.md` §I2、§②（调用次数与费用口径）、§①（P1/P4 表）
- `_scratch/ph2_verify.md` §0 第 8 行、§1.1、§2、§3、§5.1
- 设备原始证据：`_scratch/ph2/p4_08_reply.xml`（410 原文）、`_scratch/ph2/p4_13_closed.xml`、
  `_scratch/ph2/p4_08_reply.png`、`_scratch/ph2/p1_00_home.xml`（chip）、`_scratch/ph2/fix_09_chat.xml`（重启后 chip）、
  `_scratch/ph2/p1_01_settings.xml`（默认供应商/模型）、`_scratch/ph2/fix_10_sheet.xml`（picker 第 1 屏 7 项）、
  `_scratch/ph2/p4_09_model_sheet.xml`（同屏，逐项相同）、`_scratch/ph2/p4_20_vision_chip.xml`（切换后 chip）
- 资产/引擎源码证据：`pipocket/app/assets/engine/engine_manifest.json`（`{"assetVersion": 5, "piVersion": "0.87.1"}`）、
  `pipocket/app/assets/engine/pi.tgz`（sha256 `3B4FBD3B…A84096`）内的
  `pi-apk/dist/core/model-resolver.js:10,40,517-527` 与 `pi-apk/node_modules/@earendil-works/pi-ai/dist/providers/data/opencode-go.json`
- 「目录里有 kimi-k2.7-code」的旁证：`_scratch/ph/ph09b_d8_picker_screens.txt`（screen 3）、
  `_scratch/ph/ph09b_d8_picker_models.txt:15-17`、`_scratch/ph/ph09b_d8_picker_screen03.xml`
- 跨 provider 判定（§6，phase-83 B10）：`_scratch/ph3/b10_03_picker.xml`、`_scratch/ph3/b10_04_chip.xml`
  （chip `moonshotai-cn · kimi-k2.6`）、`b10_05_typed.xml`、`b10_07_reply2.png`（回复 `OK` 截图）、`b10_08_stats.xml`（`$0.00`）；
  `_scratch/ph3_report.md` §①B10、§②第 6 行、§③.2
- 表内默认值（§6）：`_scratch/pi0871-apk/pi-apk/dist/core/model-resolver.js:23,33,34,39,40,43-44`
  （= 随包 `pi.tgz` 内同名文件）
- 对照（上一次同类坑已更正的记载）：`pipocket/docs/acceptance.md:117-122`、`pipocket/issues/INDEX.md:195`
- App 侧代码点：`pipocket/app/lib/chat_page.dart:405-406`（读 `defaultProvider`/`defaultModel`）、`:509`（`set_model`）

## 10. 关联

- ISSUE-063（D8 可见性假象）、ISSUE-024（`moonshotai-cn` 回归；phase-83 B10 借该通道做对照）
- ISSUE-034 / ISSUE-061 同轮 phase-83 取证（D2(c) 错误行落盘 FAIL、B9 跨供应商 compact stall），但**均与本 issue 独立**
- `docs/acceptance.md` §6 的 O 系列未闭环清单（本文对应新增 O13，补丁见 `_scratch/ph3_docpatch.md` §1.6）
- `docs/progress.md` phase-82 段（I2 行）/ phase-83 段（B10 行）、`issues/INDEX.md`（待加 ISSUE-068 行）

---

## 11. A1 收尾：换代后空会话首条实跑（2026-10-10，v1.2.7 / 196）

- **FACT**：设置页「默认供应商 / 模型」= 「（未设置 · 由引擎按可用凭证自动选择）」⇒ 出厂「不设默认模型」口径生效（ISSUE-074 同批产物）；
- **FACT**：新建空会话（`0 条` / `上下文 0%` / chip `deepseek · deepseek-v4-pro`）首条消息
  `reply with exactly A1CHECKOK` ⇒ 回复 **`A1CHECKOK`**，**无错误卡、无 410**；
- **FACT（根因复核，零成本）**：随包资产 `dist/core/model-resolver.js:40` = `"opencode-go": "kimi-k3"`
  （旧 0.87.1 内置表为 `kimi-k2.6` = 被网关 410 的那个）⇒ **「内置默认表过期」根因已随 ISSUE-079 换代消除**；
- **成本（F-018 纪律）**：**仅 1 次真实调用**，会话列表显示 `<$0.01`；
- **UNKNOWN**：`kimi-k3` 在 `opencode-go` 网关的实际可用性 —— 本机未配该供应商凭证（命中的是用户已配置的 `deepseek`）；
  判定方式：在该网关配一次凭证后用空会话实跑（会产生真实调用）；
- **仍开放**：本文 §7 候选处置 ②「App 侧 410 友好归因 + 一键切」**未拍板**（原判为可选、不阻塞）。
- 证据：`_scratch/a1-verify-2026-10-10/`（README + 截图 + dump）。
