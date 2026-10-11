# PiPocket 交付版本清单 — v1.3.2 (242)

> 生成：2026-10-11。本批 = **UI 文案口径修正**（C2 探索时在平板只读取证中发现 App 内 3 处 pi 版本陈旧文案）。
> 前置 v1.3.1 / 241（4B 工具开关纯增量 + 3B 新模型 NEW 标记 + 2C-C1 分类器分区只读）；**引擎资产未动**（assetVersion 10 / pi 1.1.0）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.3.2 / 242** |
| 产物 | `pipocket-v1.3.2-arm64-release.apk` · **75,215,110 B** |
| sha256 | `E0B26C6ED0374383FF9DC26F9A76635B723912B296FFAFE390915A05700417A4`（`releases/` 与构建镜像双处一致；`testzip()` None；APK 内 `pi.tgz` = 12,080,320、`engine_manifest.json` = `{"assetVersion": 10, "piVersion": "1.1.0"}`） |
| 装机 | 平板 `02888C1205441540` ✅ `1.3.2/242`（已复核文案）；**手机 `3B1647011PA00000` ⏸ 未装**（`adb` 返回 `device not found`，设备未连接）——见 TODO 残余 |
| 闸门 | `dart analyze` **0**；逻辑测试 **52/52** |

## 2. 改动（3 处文案，纯口径、无行为变化）

发现路径：C2 探索的平板只读取证（`_scratch/c2-2026-10-11/t_ext_page.txt`）—— 扩展页节点里读到
`MCP 协议生态 · NEW (1.0.4)`，回源发现 App 内硬编码着 pi 1.0.4（引擎早在 v1.3.0 已换代 1.1.0）。
按 AGENTS §5.5「只改口径、不改语义」修正：

| 位置 | 原文 | 现文 | 理由 |
|---|---|---|---|
| `settings_page.dart:1128` | `MCP 服务器（pi 1.0.4 内建）` | `MCP 服务器（pi 内建）` | 去掉会随引擎换代而陈旧的版本号（MCP 内建本身仍是事实） |
| `settings_page.dart:1134` | `MCP 由内嵌 pi 1.0.4 的 \`pi mcp\` 命令管理` | `MCP 由内嵌 pi 的 \`pi mcp\` 命令管理` | 同上 |
| `settings_page.dart:1402` | 组徽标 `(1.0.4)` | `自 1.0.4` | 徽标语义是「该能力自 pi 1.0.4 起」，原文案易被读成「当前引擎版本」 |

## 3. 真机复核（平板 `02888C1205441540`，v1.3.2/242；证据 `_scratch/v132-2026-10-11/`）

| 判据 | 结果 | 证据 |
|---|---|---|
| 旧文案 `pi 1.0.4 内建` 已消失 | **PASS** | `t_copy_verify.txt`「含「pi 1.0.4 内建」= False」 |
| 新文案「（pi 内建）」「自 1.0.4」在位 | **PASS** | 同上两条 = True；截图 `shots/copy_settings.png` |
| 旧徽标 `(1.0.4)` 已消失 | **PASS** | 「含「(1.0.4)」旧徽标 = False」 |
| 版本自证 | **PASS** | 关于卡 = `PiPocket v1.3.2 (242) · pi 1.1.0 · node 26.4.0（内嵌）`（`shots/copy_about.png`） |

## 4. 残余

- **手机未装 v1.3.2**（设备未连接；`adb devices` 无该序列号）⇒ 下次连接时补装并复跑同一文案复核。
- C2 的剩余联网探针（真实云端分类器 `getAvailableOfType('classifier')` 可用性）仍为 UNKNOWN，对 App 无影响（无入口），见 [RESEARCH.md](../../RESEARCH.md) R19。
