# ISSUE-074 出厂默认模型 `deepseek/deepseek-v4-flash` 在官方目录中不存在（F5）——**已定性：无功能影响，仅显示不一致**

> **状态**：✅ **已修（2026-10-06，代码级；真机待下一版 APK）** —— 用户拍板「**不设默认模型，留空**」：
> 出厂 `settings.json` 删 `defaultProvider`/`defaultModel`；老设备旧出厂对由 `isLegacyFactoryDefault()`
> 一次性迁移清除（用户改过的值不动）；设置页空态文案与手输示例同步换真实 id。提交 `d01afaa`。
> **原状态（历史）**：✅ 已定性（2026-09-28 task-10）：**对功能没有影响**，仅「设置页显示值 ≠ 实际生效模型」观感不一致，建议修、**未修**。
> **发现**：2026-09-28 平板侧静态审计（phase-84 前置）；**定性**：task-10 真机探针（v1.1.6/118）。
> **与 ISSUE-068 不是同一件事**（见下「区别」）。

## 静态事实（逐条带来源）

1. 出厂资产 `app/assets/engine/settings.json:1-4` =
   `{"defaultProvider":"deepseek","defaultModel":"deepseek-v4-flash","defaultThinkingLevel":"off"}`。
2. 从 App 自带资产精确抽出的**官方 deepseek 供应商目录**
   `_scratch/tb81/asset-catalog-x/pi-apk/node_modules/@earendil-works/pi-ai/dist/providers/data/deepseek.json`
   **只有两个模型 id**：`deepseek-flash`、`deepseek-v4-pro` —— **不含 `deepseek-v4-flash`**
   （该目录内 + 整个 `asset-catalog-x` 全树 grep `deepseek-v4-flash` = **0 命中**）。
3. App 侧 `app/assets/engine/models-store.json:2-6` 的 `deepseek` 目录同样只有 `deepseek-flash`
   （`id`，`name` = `DeepSeek V4.1 Flash`）。
4. `app/lib/engine_setup.dart:189-200` `_ensurePiHome()` 写 `settings.json` 是 **write-if-missing**
   （`:196` `if (!settings.existsSync())`，注释 `:187-188`「用户拍板：flash + thinking off · 若用户已改过则不覆盖」）
   ⇒ **每个全新安装都会落这组出厂值**；已改过设置的老设备不受影响。
5. 相关文案也带着这个不存在的 id：`app/lib/settings_page.dart:696` 的输入提示是
   `hint: '如 deepseek/deepseek-v4-flash'`；`app/lib/chat_page.dart:183` 注释同样用它举例。

## 真机定性（task-10，`_scratch/tb81/evidence3/TASK10_REPORT.md`，v1.1.6/118）

| 步 | 操作（**未改默认值**） | 实测原文 |
|---|---|---|
| P1 | 设置页「默认供应商 / 模型」行 | `deepseek/deepseek-v4-flash`（出厂值未变，`p1_settings_top.xml`） |
| P2 | 引擎启动（pid 2174）→ 聊天页「新会话」（未手动选模型） | chip = **`deepseek · deepseek-v4-pro`**；空态 `引擎已就绪：deepseek-v4-pro · off`（`p2_new_session_chip.xml`/`.png`） |
| P2 | 发 `Reply with only OK` | 助手回复 **`OK`**，**8.5s**，费用行 `· $0.00 · 3 条`，**无任何错误卡/气泡**（`p2_turn_1.xml`、`p2_after_turn.png`） |
| P3 | 收尾 | 测试会话已删（删后仅用户会话）；设置页复读仍为 `deepseek/deepseek-v4-flash`（`p3_settings_default_unchanged.xml`） |

**判据对照**：正常回复 ⇒ pi **会解析/回退**到实际可用的 `deepseek-v4-pro` ⇒ 出厂默认值**只是「显示不一致」的观感问题**（**无功能影响**）。
**未出现** `unknown model` / `模型不存在` / 「未配置模型」类措辞 ⇒ **F2c 无需因本条扩展错误映射**
（task-15 V4 独立给出同一结论：真机上没有可抄录的 `unknown model` 原文）。

## 与 ISSUE-068 的区别（**不要合并**）

| | F5（ISSUE-074） | ISSUE-068（手机侧） |
|---|---|---|
| 事实 | `deepseek-v4-flash` 在**目录里根本不存在** | `opencode-go/kimi-k2.6` **在目录里存在**，但被**供应商下架**（410 `ModelDeprecated`） |
| 层 | 出厂 `settings.json` 的**默认值**与目录不匹配 | 资产内置「有凭证 provider 的默认模型」**过期**（`model-resolver.js` 内置表） |
| 真机后果 | **无功能影响**（被解析为 `deepseek-v4-pro`，正常回答） | **空会话首条消息即 410 失败**（计费 $0.00；同凭证换模型立即成功） |
| 处置 | 建议改出厂默认值 / 设置页回显（本 issue） | 已在 `ISSUE-068.md` 登记候选处置 |

## 建议（未实施，来自 task-10 报告 §「给代码侧的建议」）

1. 出厂 `settings.json` 的 `defaultModel` 改为目录中真实存在的 id（`deepseek-flash` 或 `deepseek-v4-pro`），
   消除「设置显示值 ≠ 实际生效模型」；
2. 若保留现状，建议设置页对该行做「解析后回显」或加一行说明，否则用户会以为跑的是 `deepseek-v4-flash`。
3. **注意与 `ISSUE-071` F2d-2 的联动**：`unknown model` 等**预防性**措辞本次没有真机样本；
   若未来修 F5 的出厂值，该分支仍应保留（其他供应商目录仍可能给不出模型）。

## 未验证（如实）

- `[未验证]` **「解析/回退」发生在哪一层**：chip 显示的是**解析后**的 id 而非设置里的原始串，
  但**究竟是 App 侧映射、pi 侧静默回退、还是引擎上报的状态**，本探针**无法区分**，不下结论。
- `[未验证]` **「全新安装」对照未做**：现有平板是**已有设备**（其 `settings.json` 恰好就是出厂值，
  但**不是**由本轮 `_ensurePiHome()` 首次写入的）⇒ 「首次安装即落该值」只有静态依据（第 4 条），无独立真机样本。
- `[未验证]` 修法（改出厂默认值 / 设置页回显）未实施、未评估影响面。

## 关联

- 静态：`app/assets/engine/settings.json`、`app/assets/engine/models-store.json:2-6`、
  `app/lib/engine_setup.dart:187-200`、`app/lib/settings_page.dart:696`、
  `_scratch/tb81/asset-catalog-x/.../pi-ai/dist/providers/data/deepseek.json`
- 真机：`_scratch/tb81/evidence3/TASK10_REPORT.md`、`p1_settings_top.xml`、`p2_new_session_chip.xml`、`p2_turn_1.xml`、`p3_settings_default_unchanged.xml`
- 相关：**ISSUE-068**（下架 410，另一件事）、**ISSUE-071**（F2c/F2d-2 错误映射）

## 处置落地（2026-10-06，提交 `d01afaa`；代码级）

用户拍板（回答 C1）：「**不用设置默认模型，默认为空就好**」——以「留空」取代原建议的「改真实 id」。

| 改动 | 文件 |
|---|---|
| 出厂设置删 `defaultProvider`/`defaultModel`（保留 `defaultThinkingLevel: off`） | `app/assets/engine/settings.json` |
| 老设备一次性迁移：已存在的 `settings.json` 若两键**逐字**等于旧出厂对（`deepseek`/`deepseek-v4-flash`）则删除；用户改过不动、解析失败不动文件 | `app/lib/engine_setup.dart`（`_ensurePiHome`）+ `app/lib/settings_merge.dart`（`isLegacyFactoryDefault`） |
| 设置页空态文案 →「未设置 · 由引擎按可用凭证自动选择」；手输示例 `deepseek-v4-flash` → `deepseek-v4-pro` | `app/lib/settings_page.dart` |
| 新增逻辑测试（10 断言：命中 / 旁键 / JSON 往返 / 改过任一键 / 残缺 / 空表） | `app/test/logic/settings_migrate_test.dart` |

验证：`dart analyze` 0 问题；逻辑测试 **25/25**（基线 24 + 新增 1）。
**真机未验证**（新装与迁移路径需下一版 APK）——验收 = 设置显示值 = 新建会话 chip 实际生效值。
另：本条第 5 点提到的 `chat_page.dart:183` **注释**里的示例 id 未改（仅注释、非用户可见，避免扩大改动面）。
