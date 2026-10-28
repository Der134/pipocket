# PiPocket 交付版本清单 — v1.4.1 (250)

> 生成：2026-10-20。**状态：双端已装 —— 平板 release 核验后覆盖 debug（设备调试用）；手机 release 于 11:21:15 覆盖安装并核验（数据保留），引擎资产 12 已落盘；手机零成本回归已跑（§3.4–3.5）。**
> 前置交付 v1.3.8 / 248；上一候选 v1.4.0 / 249（历史，已被本版取代）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.4.1 / 250** |
| release 产物 | `pipocket-v1.4.1-arm64-release.apk` · **77,854,290 B** |
| release sha256 | `0a5a0d5b5aa6468b914592309e945c9a640ff7a71c1a9002574b8235318ca6ba` |
| zip 完整性 | `zipfile.testzip()` = None |
| core ABI | `lib/arm64-v8a/{libflutter,libnode,libbash,libapp}.so`；armeabi/x86_64 仅插件 lib |
| 引擎 | **assetVersion 12 / pi 1.3.0** |
| pi.tgz | 14,712,812 B · sha256 `8962943cd3e52349be64543e0e5c5a4cadc503c94a1b93b605f11df36a282b17` |
| 闸门 | `dart analyze` **0**；逻辑测试 **54/54** |
| debug 产物 | `F:\workspace\pipocket-rel-build\pipocket-v1.4.1-arm64-debug.apk` · **122,310,082 B** |
| debug sha256 | `0c87eb02a410502b8196104197493ededc0867d746f2ab5465a25dddadff7a2c` |
| 装机 | 平板 ✅ release 已装并核验，当前 debug（调试用）；手机 ✅ release 已装（数据保留） |

## 2. 本批变更（相对 v1.4.0 / 249）

1. **引擎资产 11 → 12**：pi 仍 1.3.0；资产重打包补入 `docs`（`pi-apk/docs`、`undici/docs`、`yaml/doc`、`bignumber.js/doc`）。
   解包 `diff -rq` 仅 docs 目录差异，**无运行期代码差异**；pi.tgz 12,136,487 B → **14,712,812 B**。
2. **版本号**：pubspec / app_version / 内嵌 manifest 三处升到 **1.4.1+250 / assetVersion 12**。
3. **debug 可覆盖安装**：`app/android/app/build.gradle.kts` 的 `debug` 构建类型改用**发布证书**签名
   ⇒ debug 包可直接 `install -r` 覆盖已装 release，**保留应用数据**且保持 `DEBUGGABLE`。
4. 交付文档：本文件 + `HASH-LEDGER.tsv` 补齐 v1.2.37–v1.4.1 共 21 行（此前台账头声称已补、实际缺行）。

## 3. 验证

### 3.1 本地闸门与产物
- `dart analyze` = `No issues found!`（2026-10-20，`pipocket/app`）。
- `pipocket/tools/run-logic-tests.ps1` = **54/54 全部通过**。
- 构建镜像 `F:\workspace\pipocket-rel-build\app` 的 `lib/` 与工作树 `diff -rq` 空；`pi.tgz`/`pubspec`/manifest 哈希两侧一致；
  无源码/资产晚于 release APK。
- release APK 的可执行版本串：`AndroidManifest.xml` UTF-16LE 含 `1.4.1`，`libapp.so` 含 `v1.4.1`；
  内嵌 `engine_manifest.json` = `{"assetVersion": 12, "piVersion": "1.3.0"}`。
- 三处哈希一致：`releases/` ↔ 构建镜像 ↔ 平板 `pm path` 回拉 `base.apk` = `0a5a0d5b…a6ba`（release 安装时，10:48）。

### 3.2 平板（`02888C1205441540`）
- release 安装：`versionName=1.4.1 / versionCode=250`，`lastUpdateTime=2026-10-20 10:48:41`。
- debug 覆盖安装：`Success`，`lastUpdateTime=11:06:46`，`firstInstallTime=2026-09-26 12:41:19` **未变** ⇒ 数据保留；
  `flags` 含 **DEBUGGABLE**；`run-as com.pipocket.pipoc` 返回 uid 10304。
- debug 运行：Dart VM service 监听 `127.0.0.1:36417`（端口/token 每次启动变化；可用 `flutter attach -d 02888C1205441540`）。
- 引擎资产重装：页面点「重装引擎资产」→ `files/pi-apk/.installed` =
  `{"assetVersion":12,"files":6291,"installedAt":"2026-10-20T03:08:41.318186Z"}`（UTC）= 本地 11:08:41；
  停止/启动引擎后 `pi` 进程 PPID = App（PID 11722 / 9355），过期黄条消失。
- 引擎页当前值：pi 1.3.0 / Node 26.4.0 / assetVersion 12 / RPC 45.8ms。

### 3.3 真实 scout（用户指定：DeepSeek 官方 flash + 关思考）
- 模型：`deepseek · deepseek-flash`，思考 **关**；指令：
  `Use scout to list the top-level files in the current workspace and summarize in one sentence. Do not modify anything.`
- 结果：`subagent · agent=scout` ⇒ **执行成功 · 6.8s ✓**；
  scout 返回 `.pi/ (dir)`、`AGENTS.md`、`100-languages-greeting-dialogues.md`、`asynclive.json`，
  并声明 `Nothing was modified`；统计 `1 轮 · 2 步 · 9.4k tok · 缓存命中 93.5%`。
- 计费：聊天统计显示 `$0.00`（FACT）；是否与供应商实际计费一致 = **UNKNOWN**（自建/套餐价格表未接入）。
- 先前相同 provider 的 **401 未复现**；其当时根因仍为 **UNKNOWN**（无足够证据归因，不改结论）。

### 3.4 手机（`3B1647011PA00000`）
- release 安装（2026-10-20 11:21:15）：`versionName=1.4.1 / versionCode=250`，`lastUpdateTime=2026-10-20 11:21:15`，
  `firstInstallTime=2026-09-26 14:27:43` **未变** ⇒ 数据保留。
- 设备 `pm path` 回拉 `base.apk` sha256 = `0a5a0d5b…a6ba`，与 `releases/`、构建镜像一致（三处哈希本轮补齐）。
- 资产 10 → 12：引擎页先前显示过期黄条（设备 10 / 内嵌 12）→ 点「重装引擎资产」（进度「已解压 800 个文件」）→ 黄条消失；
  引擎页当前值 = **pi 1.3.0 / assetVersion 12 / Node 26.4.0 / arm64-v8a**；停止/启动引擎正常（RPC 10.0ms）。
  > 手机为 release 包（非 debuggable）⇒ `.installed` 文件内容**未直读**，证据 = 页面读数 + 引擎成功启动；marker `files` 计数 = **UNKNOWN**。

### 3.5 手机零成本回归（2026-10-20，全部 `$0.00`）
- 模型搜索：输入 `fla` ⇒ 过滤出 **5** 条 flash 模型（`deepseek/deepseek-flash`、`opencode-go/{qwen3.8-flash,deepseek-v4.1-flash,glm-5.3-flash,mimo-v2.6-flash}`）。
- `/tree`：会话内回执「会话树概览（只读，零模型调用）」；统计 `0% · $0.00 · 0条`、`0 tok`。
- `/import`：无参回执「用法：`/import <会话文件.jsonl>` … 过程中不调用模型。」；统计 `0 tok`。**真实文件导入未测**（本轮未指定文件）。
- compact（空会话）连续 4 次：统计始终 `0% · $0.00 · 0条` / `0 tok` ⇒ 未发生模型调用（INFERENCE：无 token 增量）；
  回执 toast 原文 **UNKNOWN**（软键盘遮挡 + 聊天文本不在 UIAutomator 语义树）。
- MCP 增删：新增 `probe-regress`（stdio / `node` / direct）→ 列表卡片（探测超时后显示「连接失败 · `MCP request timed out after 60000ms [stdin]:1`」）
  → 「删除」确认 → 空态复读「未配置 MCP 服务器。…」+ 回执「已删除：probe-regress（重启引擎生效）」**同轮清理完成**。
- 会话切换：A（`RUN bash tool: sleep 20`，5 条）↔ B（`Use他和八十tool to润： sleep60`，9 条）双向切换，
  切回 A 后记录与统计不变（`1 轮 · 2 步 · 1.7k tok` / `$0.00`）。
- 运行期：logcat 本轮窗口（`11:31:49–11:42:58`）无 `FATAL EXCEPTION` / `ANR in com.pipocket` / `E/flutter`。
- **MCP `resources` 徽标 = UNKNOWN（手机）**：本轮未配置具备 resources 能力的 server；v1.4.0 已在模拟器端到端验证该徽标。

> 产品观察（FACT：源码 + 实测）：`pi mcp list --json` 会对每个 server 实际建连（默认超时 60s，`pi-apk/dist/extensions/mcp/runtime.js:17`），
> 因此列表页在新增一个**连不上**的 stdio server 后会阻塞约 60s（`_busy` 期间「添加/刷新」不可点），期间列表维持旧值。

## 4. 残余 / UNKNOWN

- **平板当前为 debug 包**（为设备调试覆盖安装）；正式交付/性能结论需恢复 release 包后复跑。
- **MCP `resources` 徽标在手机 = UNKNOWN**：缺一个具备 resources 能力的 server；模拟器 v1.4.0 已覆盖。
- **compact 回执 toast 原文 = UNKNOWN**（软键盘遮挡、聊天文本不在语义树）；以统计零增量判零模型调用。
- MCP OAuth 成功态、`pi-subagents` 其他异步场景未测。
- `/share`：pi 1.3.0 仅 TUI 实现，RPC/CLI 无入口（TODO §A28）。
- `HASH-LEDGER.tsv` 已补齐 136 个产物；本版 release 行为
  `pipocket-v1.4.1-arm64-release.apk	77854290	0A5A0D5B5AA6468B914592309E945C9A640FF7A71C1A9002574B8235318CA6BA`。
