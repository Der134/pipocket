# PiPocket 交付版本清单 — v1.3.1 (241)

> 生成：2026-10-11。本批 = 用户 2026-10-11 拍板的三项新功能落地（**4B 工具开关纯增量** / **3B 新模型标记** / **2C-C1 分类器分区只读+说明**）。
> 前置：v1.3.0 / 240（内嵌引擎 pi 1.0.4 → 1.1.0，assetVersion 10）——本批**不改引擎资产**（assetVersion 仍 10，装机无需重装资产）。
> 证据：`_scratch/tool-delta-4b-2026-10-11/`、`_scratch/model-picker-2026-10-11/`、`_scratch/feat-verify-2026-10-11/`（真机取证）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.3.1 / 241** |
| 产物 | `pipocket-v1.3.1-arm64-release.apk` · **75,215,318 B** |
| sha256 | `31FF6B4BE2B5235161068BDACA9D95080E5BC7EB2FD13B480376BB214A8652A1`（`releases/` 与构建镜像双处一致；`testzip()` None；APK 内 `pi.tgz` 解压尺寸 12,080,320、`engine_manifest.json` = `{"assetVersion": 10, "piVersion": "1.1.0"}`） |
| 装机 | 平板 `02888C1205441540` ✅ `1.3.1/241`；手机 `3B1647011PA00000` ✅ `1.3.1/241`（两端运行时引擎均 `pi 1.1.0`） |
| 闸门 | `dart analyze` **0**；逻辑测试 **52/52**（新增 `tool_delta_test` 42 断言、`model_picker_test` 34 断言；`pi110_features_test` 27→29） |

## 2. 4B 工具开关改「纯增量」写入（用户拍板）

**依据（FACT，pi 1.1.0 源码）**：`dist/core/settings-manager.js`：`DEFAULT_TOOL_NAMES = [read,bash,edit,write]`（:35）；
`resolveDefaultTools`（:90-93）——**含 plain 名 ⇒ 替换基线**，**纯 `+/-` ⇒ 基线 = 默认工具再按序增删**；
`getToolListError`（:45-55）——**plain 与 `+/-` 禁止混用**。

**实现**：`app/lib/settings_merge.dart` 新增 `toolDeltaFrom(Iterable<String>)`（基线 `kPiDefaultToolNames`，顺序稳定）；
`toggleTool` 改为**永远输出纯 `+/-`**（plain/`null` 起步先算生效集再整体转增量）；`toolStatesFrom` 语义逐字未动。
`settings_page.dart` 的「内置工具」卡说明同步为增量口径（原 `--no-builtin-tools / --exclude-tools` 文案作废）。

**测试反证出的两条硬约束（FACT）**：① 老 plain 配置里**不在 pi 默认集内**的已启用项（`powershell`/`grep`/`find`/`ls`）必须显式写 `+name`，
否则会随基线静默消失；② 同一生效集的输出必须唯一（由 `toolDeltaFrom` 重算），否则反复拨开关会重复膨胀并留下与生效集矛盾的 `-name`。
连带修正两个既有门控测试（`tool_list_test.dart`、`pi110_features_test.dart`）的「写回 = 全量 plain 清单」断言。

## 3. 3B 新模型标记（用户拍板）

`app/lib/model_picker.dart`（纯逻辑）：`modelIdOf`（`id`，兼容 `modelId`）/`modelTypeOf`（缺省 ⇒ chat）/`isPi110NewModel`
（集合 `{claude-haiku-5-5, gpt-6-luna}`）/`groupModels`。`chat_page.dart` 的 `_pickModel` bottom sheet 给命中项渲染 `NEW` 胶囊
（`PiBadge(fg: t.accent)`，颜色走主题令牌）。

## 4. 2C-C1 分类器/决策模型分区只读（用户拍板；含**反证**）

**FACT（反证，推翻原前提）**：本地零成本 RPC 探针（pi 1.1.0，字节经 sha256 与随包资产逐项复核）返回 **462 条全部 `type:"chat"`**，
零 classifier/decision。回源：`get_available_models` → `rpc-mode.js` → `model-runtime.js` → `pi-ai/dist/models.js` 的
`provider.getModels()`（内部按 `isModelType(model,"chat")` 过滤）⇒ `snapshot.available` 是 **chat-only**。
⇒ C1 的「分类器 · 决策模型」分区**今天不会渲染**；分区/只读/用途说明代码按 `type` 兜底保留（pi 放开或走 `models.json`/扩展登记时即生效）。
附带：`gpt-6-luna` 有 chat 与 classifier 双身份（前者会出现在选择器 ⇒ 打 NEW 正确）；pi 无 `type:"decision"` 枚举值（按字面兼容）。

**据此登记**：**C2（分类器真正「可选」）转为未完成项**，见根 `TODO.md` §A24（需先查清 pi 的分类器选择机制）。

## 5. 真机取证（平板 `02888C1205441540`，v1.3.1/241；报告 `_scratch/feat-verify-2026-10-11/REPORT.md`）

| # | 判据 | 结果 | 证据 |
|---|---|---|---|
| 1 | **3B**：`opencode-go/claude-haiku-5-5` 行带 `NEW` 胶囊 | **PASS** | 语义 `'opencode-go/claude-haiku-5-5\nNEW\nClaude Haiku 5.5'`（`shots/02b_picker_descs.txt:9`）+ 截图 `shots/02_picker_open.png`；只看不选，退出后 chip 仍 `deepseek · deepseek-flash` |
| 2 | **3B**：`gpt-6-luna` 也带 `NEW`（1.1.0 新增，双身份中的 chat 变体） | **PASS** | `shots/03_all_rows.txt`（全表 2 个 NEW，均属 1.1.0 新增，符合 `model_picker.dart:25` 常量） |
| 3 | **4B（UI）**：拨 `grep` 开/关，10 项逐项还原无差 | **PASS** | 拨前 `RESTORE_DIFF` 比对为空、`shots/05_tools_state.xml`、`05b/05c` 三态截图 |
| 4 | **4B（落盘物证）**：`settings.json.defaultTools` 为**纯增量** | **PASS** | 诊断包（App 自带导出）原文 `"defaultTools": ["+powershell"]`（`diag/after-4b-diagnostics-…txt:410-434`，sha256 `0A93303D…E53B1E`）；**旧基线**同目录上一份导出为 plain 全列表 `["read","bash","powershell","edit","write"]`（sha256 `D71F72CD…45B245D92`）⇒ 纯增量为**新路径迁移产生** |
| 5 | 收尾无残留（前台/Scrim/IME/主题/旋转/动画比例） | **PASS** | `run.log` + `PHONE-untouched-foreground.txt`（手机全程零输入，前台非 PiPocket ⇒ 按 §5.3⑥ 退出） |

> **UNKNOWN（唯一）**：App 私有 `settings.json` 本体无法直读（release 非 debuggable、`run-as` 空）⇒ 判定改用 App 自带诊断包（含 settings.json 全文，前后两份互斥可辨）；要「文件本体哈希」级物证需 root 或 debuggable 构建。
> **口径澄清**：本轮需求「新模型打标记」= 对 pi 1.1.0 新增模型打 `NEW`（现命中 `claude-haiku-5-5` 与 `gpt-6-luna`），**非**「全表只有一个 NEW」。

