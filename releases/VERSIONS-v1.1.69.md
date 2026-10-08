# PiPocket 交付版本清单 — v1.1.69 (181)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-09 03:0x。本批 = **逐套过第二轮 · 11 feature（功能矩阵）**：遥测条中格高亮缺失（F-30）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.69 / 181** |
| pipoc | 72,218,894 B · sha256 `2B9369B4647BB4499AB346AC008963FB086DCC2B59D86AFA65514852279ABBD0` |
| pipog | 72,207,026 B · sha256 `2264A3308535AADF8F516EE65159A6BB34C8810EBF40F62A9F7E2E349468DB12` |
| 装机 | 平板 `02888C1205441540`：pipoc 装 v1.1.69（`versionName=1.1.69 / versionCode=181`）；pipog 同批构建入 `releases/`（**未装机复验**） |
| 验证主题 | **11 功能矩阵**（`pick.select(11)` 语义反查命中） |

## 2. 本轮修掉的缺陷（F-30）

**现象**：遥测条三格在真机上**同色**（`#FEF1CF`），而稿里**中格（APP 内存）是更深的高亮**.

| 采样（引擎页归一化后逐格） | 稿 | 改前 v1.1.68 | 改后 v1.1.69 |
|---|---|---|---|
| 格1 RPC 延迟 | `#FEF3C7` | `#FEF1CF`（Δ8） | **`#FEF3C7`（Δ0）** |
| 格2 APP 内存 | **`#FDE68A`** | `#FEF1CF`（**Δ69**） | **`#FDE68A`（Δ0）** |
| 格3 MCP 生态 | `#FEF3C7` | `#FEF1CF`（Δ8） | **`#FEF3C7`（Δ0）** |
| 容器底（对照） | `#FFFBEB` | `#FFFBEC` | `#FFFBEC`（未变） |

**根因（回源）**：11 skin 用单色 `cellBg: t.accent.withValues(alpha: .12)`（三格同色）。
稿在**引擎稿与竖屏稿**里都显示「中格 = `#FDE68A`、左右格 = `#FEF3C7`」（Tailwind amber-200 / amber-100）
⇒ 是设计的高亮，不是取样噪声。

**处置**：改用 `blockColors: [Color(0xFFFEF3C7), Color(0xFFFDE68A), Color(0xFFFEF3C7)]`
（`_TelSkin` 已有逐格上色能力 `pick(s.blockColors, i, …)`，**无需新字段**）。真机复验三格 **Δ0/0/0**。

## 3. 本轮复验通过的既有项（11）

| 项 | 11 真机 | 稿 / 判据 | 判定 |
|---|---|---|---|
| rail / 会话栏 pane / 会话卡 / 运行时卡 / KPI 卡 / canvas | Δ0 | — | ✅ |
| 页头底 Δ3、聊天栏底 Δ10、输入 pill Δ3、模型键 `#F59E0C` Δ1 | 同色/近似 | — | ✅ |
| 遥测容器底（`soft` `#FFFBEB`） | Δ1 | — | ✅ |
| 日志块（浅琥珀 `codeBg` + 深字，F-15/F-20 家族） | 与稿一致 | — | ✅ |
| 危险色（F-19）/ 页头指标贴右（F-21）/ 自检块空态（F-22）/ 工作区框 `paneAlt`（F-24） | 一致 | — | ✅ |

## 4. 闸门

```
dart analyze   → "No issues found!"                                  ✅
逻辑测试       → 27/27 全部通过（tools/run-logic-tests.ps1）          ✅
构建输出       → "√ Built ... app-pipoc-release.apk (68.9MB)"（57.3s）✅
                 "√ Built ... app-pipog-release.apk (68.9MB)"（43.0s）✅
产物哈希       → 双 flavor 与 v1.1.68 均不同（防误标包）              ✅
装机复核       → versionName=1.1.69 / versionCode=181                 ✅
实机复验       → 三格 Δ8/69/8 → **Δ0/0/0**（对照点未变）              ✅（pipoc）
                 pipog：未装机复验（如实）                            ⚠️
```

## 5. 11 遗留（如实，未改）

1. **聊天栏 pane 底**：稿 `#FFFFFF` vs 真机 `#FAF8F5`（画布）**Δ10** —— 与 10 的 Δ7 同源，属**跨主题共享映射**，
   登记待专门一轮统一处理（当前不动单套）。
2. **浅色 `codeBg` 主题的 markdown 语法预设**（04/08/11/13 仍为 `vsDark`）：本轮已确认**引擎日志块**与稿一致
   （深字 + 浅琥珀底），但 **markdown 代码块**需要「带代码的会话内容」才能复现 ⇒ **UNKNOWN**，
   **缺的证据**：一条含 ``` 代码块的会话消息截图（可用 `/` 本地命令或让模型回一段代码）。判据：浅底上应换成浅色语法预设。
3. 会话栏分组表头（已拍板保留）；工具卡「入参」条（已实现，无 MCP 端点 ⇒ 未验证）。

## 6. 证据

| 内容 | 路径 |
|---|---|
| 台账 §11 第二轮 | `_scratch/scheme-sweep-2026-10-08/DIFF-LEDGER.md` |
| 本轮证据包 | `_scratch/ui-plan-11-2026-10-09/`（`probe11.py` / README / 归一化中间图） |
| 改前/改后抓图 | `_scratch/scheme-sweep-2026-10-08/11-feature/{r2fix,r2fix2}/` |
| 复核包（R1–R4） | `11-feature/review-r2fix/` |
| 交付图 | `_scratch/ui-plan-11-2026-10-09/F30_mid_cell.png` |
