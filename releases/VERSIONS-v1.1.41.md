# PiPocket 交付版本清单 — v1.1.41 (153)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-08 18:3x。本批 = **逐风格第二套（swiss 02）：补上 `SWISS TELEMETRY` 遥测条**。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.41 / 153** |
| pipoc | 见 `releases/pipoc-v1.1.41-arm64-release.apk`（哈希以 `Get-FileHash` 为准，见 §5 命令） |
| 安装 | 平板已装 v1.1.41（当前风格：02 swiss） |

> 说明：本批构建输出未落盘哈希文本（终端仅打印空白判据），哈希请用
> `Get-FileHash releases/pipoc-v1.1.41-arm64-release.apk -Algorithm SHA256` 复核——**未复核前不得引用具体哈希**。

## 2. 缺陷与修复（FACT，`_scratch/per-style-2026-10-08/cmp_swiss.png`）

**并排比对（稿 vs 真机 v1.1.40）**：
- 稿（swiss）三页顶部都有 **`SWISS TELEMETRY` 遥测条**：三列（`RPC 延迟 0.18ms` / `APP 内存 68MB` / `MCP 节点 28次`）+ 右上**红底徽标 `PASS`**；
  其下另有 **`TOOLS 8` / `NODE 26.4.0` / `SESSIONS 5`** 三块（黑框、白底、**全大写**标签）。
- 真机：**没有遥测条**，顶部直接是三块浅底 `TOOLS/NODE/SESSIONS`（我自拟形态）。

**修复**：`piSignatureByTheme['swiss'] → telemetry`；`_telemetryTitle()` 增加 swiss = **`SWISS TELEMETRY`**（全大写按稿）。

**复验**：真机引擎页已出现遥测条 —— **红底 hero（swiss accent `#E60000`）+ 白胶囊徽标** → **绿 `APP 内存` + 棕橙 `MCP 生态`**；
整页**非白像素比 0.264**（空白阈值 <0.02）✅。截图 `swiss_engine_v141.png` / `swiss_top_v141.png`。

## 3. 仍未达成（登记，下一批）

- swiss 稿的**黑框 + 全大写 mono 标签**风格尚未套用到遥测块（当前用主题色实底、未加黑描边/大写）。
- `TOOLS / NODE / SESSIONS` 三块（稿件为黑框白底大写）仍是浅底灰标签形态。
- 其余 20 套逐套比对（流程见 §4）。

## 4. 逐风格流程（已固化，含 v1.1.40 新规则）

1. 用户切风格 → 2. `capture_style.py`（accent 识别 + 三页抓取 + 与稿并排）→ 3. **整页非白像素比 + 目视**（新硬规则，防空白页）
→ 4. 按稿改（标题/形态/配色/框线/大写）→ 5. 同套整页复验 → 6. 登记 TODO A18。

## 5. 闸门

- `dart analyze`（workdir = `pipocket/app`）→ **No issues found!**
- 真机整页健康度：引擎页 0.264（无空白）。
