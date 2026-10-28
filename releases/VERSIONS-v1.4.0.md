# PiPocket 交付版本清单 — v1.4.0 (249)

> 生成：2026-10-20。**状态：历史（已被 v1.4.1 / 250 取代）**。
> 已更正（2026-10-20 晚）：平板随后于 09:58:49 安装本版（sha 一致），v1.4.1 于 10:48 覆盖；见 `VERSIONS-v1.4.1.md`。
> 原文「构建完成，待真机装机（平板/手机当前均未连接）」为生成时点事实（历史）。
> 前置交付 v1.3.8 / 248。本文件在双端装机复核后转正式交付记录。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.4.0 / 249** |
| 产物 | `pipocket-v1.4.0-arm64-release.apk` · **75,269,154 B** |
| sha256 | `cfd3bcd7cd778045de98c9c4215e02a6493fa4f6ec83d9153a3aa0332b0cda9f` |
| zip 完整性 | `zipfile.testzip()` = None |
| core ABI | `lib/arm64-v8a/{libflutter,libnode,libbash,libapp}.so`；armeabi/x86_64 仅插件 lib（与 v1.3.8 同构） |
| 引擎 | **assetVersion 11 / pi 1.3.0** |
| pi.tgz | 12,136,487 B · sha256 `f2fd463a64d43ca322a6431ab75deac27acc812cdf03523c8f9b34cfef22cec9` |
| 闸门 | `dart analyze` **0**；逻辑测试 **54/54** |
| 装机 | 平板 ⏸ 未连接；手机 ⏸ 未连接 |

## 2. 本批变更

1. **内嵌引擎 pi 1.1.0 → 1.3.0**（assetVersion 10 → 11）：干净安装取包 + 静态闭包（21 根包 / 113 包 / raw 84.1 MB）；装配 6,532 文件 / 65.8 MB；PC 冒烟 `--version=1.3.0`、`get_state`/`get_session_stats`/`get_available_models` 全 success、无缺模块、`pi mcp list --json` rc=0。
2. **`contextUsage` 语义修复**：pi 1.3.0 重新返回 `get_session_stats.contextUsage`；键存在即权威，压缩后 `{tokens:null,percent:null}` **不再回落**累计 `tokens.total`（旧引擎无该键时才回落）。新增 `lib/context_stats.dart` + `context_stats_test.dart`。
3. **Kimi For Coding 迁移提示**：1.3.0 端点改为 `https://api.kimi.com/coding/v1`（Chat Completions）；`models.json` 自定义 baseUrl 必须带 `/v1`。
4. **Scope B**：
   - MCP：解析 `pi mcp list --json` 的 `resources: true`，服务器卡显示 `resources` 徽标（pi 1.2.0 起该字段替代 resources 计数）。
   - 模型选择器新增搜索（id / provider / name，空格分词 AND，大小写不敏感），保持对话/分类器分组。
   - `/share`：pi 1.3.0 仅在 TUI（`dist/modes/interactive/session-share.js`）实现，RPC 33 条与 CLI 均无入口 ⇒ **App 无直接落点**，已登记 `TODO.md` §A28（候选：上游特性请求 / App 侧导出 HTML + ACTION_SEND）。
5. 版本文案/注释按 1.3.0 口径更新；不再在设置页写死「pi 1.1.0 默认工具」。

## 3. 验证

### 3.1 PC / 资产
- 见 §2.1；原始记录 `_scratch/pi130-2026-10-20/{closure.txt,smoke.txt,TRIMS.md 对应 1.1.0 模板}`。
- 旧资产备份（可回滚）：`_scratch/pi130-2026-10-20/backup/pi-1.1.0-asset10.tgz`（sha256 `7cdd15d2…a1d3`）。

### 3.2 x86_64 模拟器（**仅测试变体，不是交付物**）
- 原因：现有 AVD 为 x86_64；ARM64 AVD 被 QEMU2 明确拒绝（`arm64 is not supported by QEMU2 on x86_64 host`）。
- 做法：独立镜像 `F:\workspace\pipocket-emu-build\app`，Flutter `--debug --target-platform=android-x64`，内嵌 Termux x86_64 **Node 26.4.0 / bash 5.3.20** 与 x86_64 动态库；**主工作树与交付 ARM64 资产未混入**。
- 参数：`2136×3200 @400dpi`（平板竖屏 854×1280dp）、Android 16 / API 36、`font_scale 1.0`。
- 证据（`_scratch/emu-2026-10-20/`）：
  - 引擎 v1.4.0 测试包 + pi 1.3.0 运行中（RPC 35.2ms，`pi` 进程 PPID = App）；
  - 模型选择器搜索：输入 `fla` ⇒ 仅 `deepseek/deepseek-flash`；
  - MCP resources：本地 mock 声明 resources ⇒ 卡片 `probe-resources · http · resources · 已连接 · 运行态工具 ×1`；删除后空态「未配置 MCP 服务器」；
  - pi-subagents 兼容性（零成本）：安装 7 包 ⇒ 扩展命令 ×21 ⇒ `/subagents-doctor` 落 `setWidget widgetKey=subagent-async` ⇒ 卸载后恢复 ×2；
  - 假 key/测试会话/MCP 配置均已删除并复读基线。

### 3.3 真机（待办）
- 平板优先（用户决策 2026-10-20）：安装 `pipocket-v1.4.0-arm64-release.apk` → 重装引擎资产 → 关于页应显示 `pi 1.3.0 / assetVersion 11`。
- 零成本回归：引擎启停、模型选择、工具卡「运行中/已中止」、compact 统计、`/import` `/tree`、MCP 添加/列出/删除、会话切换/工作区同步。
- 真实 `scout`（用户已授权 ≈$0.01）：在平板凭证下执行一次，验证 1.3.0 下的 pi-subagents 真委派。
- 三处哈希：`releases/` ↔ 构建镜像 ↔ 设备 `pm path` 回拉 `base.apk`。

## 4. 残余 / UNKNOWN

- **真机未装**：平板/手机当前未连接；本文件不声称双端 PASS。
- **工具卡「已中止」/ `contextUsage` 压缩后空值**：逻辑与单测覆盖；真机复跑待设备。
- **MCP OAuth 成功态**、`pi-subagents` 真实 scout：待设备/凭证。
- **`/share`**：上游无 RPC/CLI 入口（见 §2.4）。
- **主题 schema**：1.2.0 对 pi TUI 主题是 breaking；PiPocket 的 22 套是 Flutter 令牌，不受影响。用户自定义 pi TUI 主题目录未测（UNKNOWN）。
- **x86_64 测试变体**只用于模拟器联合调试，不得进入 `releases/` 或真机。
