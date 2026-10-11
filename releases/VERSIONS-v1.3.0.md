# PiPocket 交付版本清单 — v1.3.0 (240)

> 生成：2026-10-11。本批 = **内嵌引擎 pi 1.0.4 → 1.1.0** + 1.1.0 引擎侧新能力接入（平板优先交付）。
> 证据：`_scratch/pi110-2026-10-11/`（`closure.txt`、`TRIMS.md`、`smoke.txt`、`t_reinstall.txt`、`t_about.txt`、`t_reprobe.txt`、`t_features_nocost.txt`、`t_tools_readonly.txt`、`shots/`）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.3.0 / 240** |
| 产物 | `pipocket-v1.3.0-arm64-release.apk` · **75,213,914 B** |
| sha256 | `CB6D5B60FAE54C03734195EC8FF3645B29A6F276D7D6CF8B3B5E4578A06136A3`（`releases/` 与构建镜像 `app-release.apk` 双处一致；`testzip()` None；APK 内 `pi.tgz` 解压尺寸 12,080,320 = 入库值） |
| 装机 | 平板 `02888C1205441540` ✅ 2026-10-11 17:42:56（覆盖 `1.2.50/239`）；**手机未动**（用户要求先平板） |
| 闸门 | `dart analyze` **0**；逻辑测试 **50/50**（新增 `pi110_features_test` 27 断言） |

## 2. 引擎资产 1.0.4 → 1.1.0（assetVersion 9 → 10）

**来源（FACT）**：PC 本地升级的 pi 1.1.0 = `F:\Pi\node_modules\@earendil-works\pi-coding-agent`
（`package.json` `version: 1.1.0`；`pi --version` = 1.1.0；npm 上 1.0.4→1.1.0 也一致）。

**闭包（FACT）**：用 `tools/closure.mjs` 扫描 `dist/**` 326 个 js 的裸 import + npm 生产树传递 ⇒
**21 个根包 / 113 个闭包包 / 83.8 MB raw**（每个根包带 `file:line` 证据，见 `closure.txt`）；
剔除项逐条理由见 `TRIMS.md`（`@types/*` 纯类型、`esbuild` 不在闭包内、`*.map`/文档/测试非运行期）。

**装配（FACT）**：`tools/assemble.mjs` 按旧资产同构布局（根 `pi-apk/` + 扁平/嵌套 `node_modules`，
含 pi 自带嵌套 `jiti@2.7.0`/`yaml@2.9.0`）⇒ 7,350 文件 / 73.3 MB raw ⇒ `pi.tgz` **12,080,320 B**
（旧 12,037,845 B）· sha256 `7CDD15D24C9CD7FAF9821AAC19250FA7E84B98624C543227295672E901B2A1D3`；
`engine_manifest.json` = `{"assetVersion": 10, "piVersion": "1.1.0"}`。
**回滚备份**：`backup/pi-1.0.4-asset9.tgz`（sha256 `49762580089469C6E80EB1B515E81E3E301B11AF8D3501BF3A288EE08764F91B`）+ 旧 manifest。

**本地冒烟（FACT）**：解包后 `node dist/bundle/cli.js --version` = **1.1.0**；
`--mode rpc` + `get_state` 收到 `{"id":"1","type":"response","success":true,…}`，stderr 无缺模块。

## 3. App 侧新能力接入（代码 + 逻辑断言）

| # | 能力（pi 1.1.0 依据） | 实现 | 证据 |
|---|---|---|---|
| 1 | `agent_settled.aborted`（`dist/core/agent-session.d.ts:53-55`） | `chat_reducer.dart`：`agent_settled` 解析 `aborted`，true ⇒ 置 `_userAborted` + 标记仍运行的工具为「已中止」；false ⇒ 清覆盖；**缺字段（1.0.4）走旧行为** | 逻辑 3 组断言；pi 字段回源 |
| 2 | `tool_execution_end.durationMs`（`pi-agent-core/dist/types.d.ts:485-491`） | `chat_reducer.dart`：`durationMs` 优先用于工具卡 `.seconds`（`fmtToolMs`）+ 实时统计；缺字段回落 App 自算 | 逻辑断言 1.7s / 缺省 null |
| 3 | `--tools +name/-name` / `defaultTools` 增量（`settings-manager.js:35-55,90-93`） | `settings_merge.dart`：新增 `isToolModifier` / `resolveDefaultTools`（基线 = pi `DEFAULT_TOOL_NAMES`）；`toolStatesFrom` 解析纯增量；`toggleTool` **保持列表模式、绝不混用**（pi `getToolListError` 拒绝混用） | 逻辑 6 组断言；真机工具页读回与语义一致 |
| 4 | 新模型（Claude Haiku 5.5 / GPT-6 Luna 分类器） | pi 1.1.0 自带 catalog（`pi-ai/dist/providers/data/*.json`），App 走 `get_available_models` 动态读取 ⇒ **无需改码** | 真机模型选择器可见 `opencode-go/claude-haiku-5-5`（截图 `model_picker.png`） |

## 4. 平板真机交付（FACT）

| 步 | 判据 | 结果 |
|---|---|---|
| 1 | 覆盖安装 | `1.3.0 / 240`（17:42:56），会话/工作区数据保留（49 会话仍在） |
| 2 | 资产重装 | 引擎页横幅「设备 9 / 内嵌 10」→ 点「重装引擎资产」（合并节点内按钮，扫描命中 xf=0.84）→ 横幅消失、卡片切 `ready==true`（出现「连通性自检」） |
| 3 | **运行时引擎版本** | 强制重启后，设置→关于「重新探测版本」⇒ `PiPocket v1.3.0 (240) · **pi 1.1.0** · node 26.4.0（内嵌）`（首次读到 1.0.4 是 App 启动时缓存，页内「重新探测版本」复读为 1.1.0） |
| 4 | 工具开关读回 | 设置→内置工具：10 行开关（read/bash/powershell/edit/write 开，grep/find/ls/codemode/tool_search 关）= plain 列表语义 ✓ |

## 5. UNKNOWN / 残余（如实登记）

- **`durationMs` 真机 PASS（2026-10-11 20:2x）**：切英文 IME 绕开中文 IME 乱码后，用 `adb input text` 发
  `Use the bash tool to run: sleep 12` ⇒ 工具卡 `bash · 执行成功 · **12.1s** ✓`（引擎上报的 `durationMs`，见 `shots/aborted_auto_03_final.png`）。
- **中止流程 PASS / 工具卡「已中止」真机路径 UNKNOWN**：`sleep 20` 运行中点停止（停止键 `box=(1964,2168,2054,2258)`，t≈2.6s）
  ⇒ 引擎回报 `This operation was aborted`、App 正确出中止收据卡；但两次停止都点在「工具卡尚未出现 / 命中旧卡」时，
  且**运行中工具卡不在可视语义树**（uiautomator 只 dump 可见节点）⇒ 未捕到工具卡「已中止」。
  逻辑层 27 断言已覆盖 `aborted=true ⇒ 已中止`；补证路径 = 长任务（如 sleep 60）+ 等卡片滚入视口后再停止。
- **FACT（付费副作用）**：本轮共 3 次最小 deepseek-flash 调用，平板聊天页留下测试消息（sleep 12 成功 + sleep 20/30 中止收据），未清理。
- **UNKNOWN**：classifier 模型（GPT-6 Luna）是否出现在 `get_available_models` 未验证（模型选择器只见 chat 模型）⇒ 属排版决策项。
- **UNKNOWN**：program status（OSC 7501）在 RPC 宿主下是否有等价帧未查 ⇒ 用户已拍板「不做」。
- 旧 `npm.tgz` 未动（与 pi 版本解耦）。

## 6. 需用户排版/拍板清单（不擅自实现）

见根 [TODO.md](../../TODO.md) 的「引擎 1.1.0 升级」小节 §待拍板（含候选方案与代价）。
