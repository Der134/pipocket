# PiPocket 交付版本清单 — v1.2.36 (225)

> 生成：2026-10-10。本批 = **两项用户拍板的残余落地**：
> ① **A13 残余**：bento 日志/思考块按设计稿改成 hero 蓝（规格 §二 定义为深色 `#1E2220`，**用户拍板以稿为准**）；
> ② **A3 残余**：手动「立即压缩上下文」期间新增**停止键**（可真的取消压缩）。
> 证据包：`_scratch/paid-batch-a-2026-10-10/README.md` §32；`pw1_bento.txt` / `pw2_compact_stop.txt` / `pw3_cleanup.txt`。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.36 / 225** |
| 产物 | `pipocket-v1.2.36-arm64-release.apk` · **72,330,910 B** |
| sha256 | `7CA6D3108439781AE0BE4A1BB7E33CA54D81255CE94366C23CF446A8F57EB200` |
| 装机 | 平板 `02888C1205441540` ✅（覆盖安装，数据保留，`lastUpdateTime=22:16:10`） |
| 三处同哈希 | 构建镜像 `app-release.apk`（22:15）= `releases/` 副本（22:16，双读 + `zipfile.testzip()` 通过）= 设备 `pm path` 拉回 `base.apk` ✅ |

## 2. 改动

### 2.1 A13：bento 日志/思考块按稿（`theme_specs.dart`）

| 令牌 | 旧值（规格 §二） | 新值（稿直读） | 依据 |
|---|---|---|---|
| `codeBg` | `#1E2220` | **`#1E56D0`** | `bento_tablet_wide_engine.png` y≈74–81.5% 逐点采样（与 hero 同色） |
| `codeHead` | `#2A2E2B` | **`#1C4FC0`** | 同图 y=698 底部收边 |

文字走既有亮度自适应（`codeBg.computeLuminance() < 0.5 ⇒ 浅字`，06 flat 同规则）；影响面 = 引擎日志卡 /
思考块 / 工具输出 / markdown 代码块（全 bento 主题范围）。

**设备复核（FACT）**：切 01 bento → 引擎页日志卡区域（v1.2.35 实测 x 284..3104 / y 1790..2094）
众数（真机 P3→sRGB）= **`#1C54D0`**，对稿 `#1E56D0` **Δ2.8 ≤10**；旧值 `#1E2220` 不再出现。

### 2.2 A3：压缩期间停止键（`chat_page.dart` / `ui/chat.dart` / `compact_receipt.dart`）

- `_compacting` 状态位：进入 `compact` RPC 前置位、`finally` 复位（成功/失败/中止三路都释放）。
- 输入区在 `_streaming || _compacting` 时显示停止键；`PiComposer` 新增 `stopSemanticLabel`
  （压缩中 `停止压缩` / 生成中 `停止生成`，A7 无障碍口径）；压缩中输入提示 =「压缩中…可点右侧停止取消」。
- 停止走**既有 `abort` 链路**（未新增 RPC）：pi 1.0.4 `rpc-mode.js:327` → `session.abort()`
  → `abortCompaction()`（`agent-session.js:1905-1916,2294`）⇒ 压缩抛 `Compaction cancelled`（`:2199/:2229`）。
- 新纯函数 `compactFailureText()`：`Compaction cancelled` / `aborted` / 取消类 ⇒「已取消压缩（上下文未改动）」；
  `Nothing to compact` 维持小会话短路文案；其余如实回显。

**真机复核（FACT，零计费 = 黑洞代理 `127.0.0.1:9` + 空闲超时 30 秒）**：
`/import` 30.6k tokens 夹具 → 触发「立即压缩」→ **t=2.3s** dump 出现 `content-desc=停止压缩`（box `(2285,1899,2375,1989)`）
→ 点击 ⇒ 回执 **`已取消压缩（上下文未改动）`**（t=2.3s）+ 停止键回屏为「发送」✓；
截图 `pw2_01_compacting*.png` / `pw2_02_after_stop*.png`（composer 局部：■ → ↑）。

## 3. 闸门与验证

| 项 | 结果 |
|---|---|
| 测试 | 新增 `compact_stop_test`（4 纯函数 + 8 契约）；`theme_repaint_test` +3；`a11y_semantics_test` 1 条随参数更新 ⇒ **46/46** |
| 闸门 | `dart analyze` **0 issues** / 单包前台构建 `√ Built 69.0MB` / 产物**双读 + zip + 镜像一致** / 装机 ✅ |
| 设备 A/B | bento 日志卡 `#1C54D0`（Δ2.8）；压缩停止键可见 + 取消回执 + 复位 ✅ |
| 设备还原 | 代理回「默认」、空闲超时回「5 分钟（默认）」、主题回 21 pipoc、删除夹具会话（会话页 **5 条**）、`/sdcard/Download/a3big.jsonl` 已删、`accel=1`、引擎运行 ✅ |

## 4. 残余（如实）

1. 压缩停止的**真实 provider 场景**未复跑（本轮机理与 UI 已验，网络路径用黑洞代理；真实一次压缩需计费）。
2. 中止后「上下文未改动」的字节级判据未取（会话文件 diff 属额外取证）。
3. 手机侧未复装本版。
