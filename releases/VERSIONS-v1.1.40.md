# PiPocket 交付版本清单 — v1.1.40 (152)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-08 18:2x。本批 = **修复我在 v1.1.39 引入的整页空白事故**（真实事故，非预防性改动）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.40 / 152** |
| pipoc | 72,187,258 B · sha256 `3783860AAE30B65DF24D0372D57B93F9F6519E9883DE3420032E52FAD1484617` |
| pipog | 未构建（登记待办） |
| 安装 | 平板已装 v1.1.40（当前风格 01 bento） |
| 被取代 | v1.1.39/151（**事故版本，产物已删**） |

## 2. 事故（FACT）

**现象**：v1.1.39 装机后，**引擎页整页空白**（只剩左侧 rail），设置页同样异常；用户实测指正「你把页面做坏了」。

**判据（可复现）**：整屏「非白像素比」采样 —— 事故版引擎页 **0.006**，修复后 **0.245**（聊天 0.076 / 设置 0.167）。
截图：`_scratch/per-style-2026-10-08/broken_engine_s.png`（空白）vs `fix_engine_s.png`（正常）。

**根因**：v1.1.39 的 `_telemetry()`（`ui/theme_signature.dart`）里写了
`Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...])`，
而该组件渲染在**高度无界的 ListView** 内 ⇒ 布局异常 ⇒ release 下整页空白。
**这与 LESSONS L24（v1.1.14 空白页事故）是同一根因的复发。**

**修复**：去掉该 Row 的 `stretch`（默认 center；两块高度由内容决定），并就地加注释禁止再犯。

## 3. 升级为规则（AGENTS §5.5 生命周期：会重复发生 → 进 AGENTS.md）

已在 `AGENTS.md` §5.2 增加硬规则：
> **禁止在高度无界的父级（ListView / 可滚动 Column / 未定高 Stack 子项）内使用 `CrossAxisAlignment.stretch`**；
> 需要等高分栏用 `IntrinsicHeight` 或给固定高度；**改完必须真机截图验页（非白像素比 + 目视）**——
> 该坑已在 v1.1.14（L24）与 v1.1.39 两次导致整页空白。

## 4. 同时交付：目标形态在真机成立（FACT，`fix_engine_s.png`）

引擎页顶部 = **蓝底 `RPC 管道遥测`**（`788ms 延迟` + 白胶囊徽标 + 副行 `pi 1.0.4 · node 26.4.0`）
→ **绿底 `APP 内存 360MB`** + **橙底 `MCP 生态 0 次`**（两块等分）；其下 `引擎运行中`（一行三键）与 KPI 一行四卡均正常。

## 5. 闸门

- `dart analyze`（workdir = `pipocket/app`）→ **No issues found!**
- 真机三页截图 + 非白像素比采样（本页 §2）。
