# PiPocket 交付版本清单 — v1.1.43 (155)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除，哈希以此为准）。
> 生成时间：2026-10-08 18:3x。本批 = **第三套 glass（03）遥测条按稿 + 一次产物误标事故的处置**。

## 1. 版本与产物（**哈希必须回源复核**）

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.1.43 / 155** |
| pipoc | 72,189,362 B · sha256 `68CFE3DFDB2D81BA101CD9D49324C6D1B47F0580AA9EE9B3B00B1A9DC2275556`（重打后实测） |
| 安装 | 平板已装 v1.1.43（当前风格 03 glass） |

## 2. 事故：产物误标（FACT，已处置）

**经过**：本批首次构建时 `dart analyze` 报 1 错误（`t.err` 不存在）⇒ **Gradle 构建失败**（`assemblePipocRelease failed`），
但我的命令**没有校验构建结果就 `Copy-Item`**，把**上一版（v1.1.42）的旧 APK** 复制成了 `pipoc-v1.1.43-*.apk`
⇒ 出现**名字是 1.43、内容是 1.42** 的产物（判据：哈希 `7253CBD5…` 与 v1.1.42 完全相同）。

**处置**：① 修 `t.err → t.errText`；② **删除误标产物**；③ 重打；④ **先校验产物存在再复制**；
⑤ 复核哈希已变（`7253CBD5…` → `68CFE3DF…`）；⑥ 重新安装并截图验证。

**教训（应升级为规则）**：**构建命令必须与复制命令解耦，且复制前校验「构建成功 + 产物时间戳」**；
`flutter build` 失败时 `build/.../app-pipoc-release.apk` 仍是**上一版的旧文件**，静默复制即产出误标包。

## 3. glass（03）缺陷与修复（FACT）

**稿**（`glass_tablet_wide_engine.png` / `glass_phone_portrait_settings.png`）：顶部 = **三块圆角玻璃卡横排** ——
`RPC 延迟 0.18ms / 14.2 帧/s`（蓝）、`APP 内存 68MB / 120 FPS`（绿）、`MCP 生态 28次 / 100% 成功`（红）；
每卡 = 图标 + 彩色标题 + 大号值 + 灰副行，**无外层标题框**。
**真机改前**：`pi 1.0.4 / 工具 ×8 / MCP 配置 ×0`（我自拟的形态）。

**修复**：`piSignatureByTheme['glass'] → telemetry`；`_telemetry()` 新增 `_telemetryGlass()`：
三块等分玻璃卡（半透明底 + 描边 + 圆角 + 阴影，`t.accent`/`t.ok`/`t.errText` 三色标签）。

**复验**：真机顶部 = 三块玻璃卡（`APP 内存 419MB · 8 工具` 绿 ｜ `MCP 生态 — · 3 智能体` 红 ｜ `RPC 延迟` 蓝）；
整页**非白像素比 0.181**（无空白）✅。截图 `glass_eng_v143b.png` / `glass_top_v143b.png`。

## 4. 闸门

- `dart analyze`（workdir = `pipocket/app`）→ **No issues found!**（修 token 名后）
- 真机整页健康度 0.181。

## 5. 未完成

1. glass 卡片细节（稿的副行 `14.2 帧/s` / `120 FPS` / `100% 成功` 为演示值，D20 用真值）。
2. 其余 18 套逐套比对（bento/pipoc/pipog/swiss/glass 已按稿处理首处）。
3. 手机侧同批验证。
