# PiPocket 交付版本清单 — v1.2.22 (211)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-10。
> 本批 = **A9 余项**（会话列表组头连续化 + 过滤空态与一键出口）+ **B16**（诊断面扩到对话级失败；方案 A）。
> 证据包：`_scratch/paid-batch-a-2026-10-10/README.md` §15（+ `shots/pa12_*`–`pa16_*`、`shots/pb4_*`、`diag_b16_*.txt`）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.22 / 211** |
| 产物 | `pipocket-v1.2.22-arm64-release.apk` |
| 体积 | **72,327,006 B** |
| sha256 | `E3FE19AD52D8DB01925537235692419737EB41DE616145ED9C15441AB8B237D7` |
| 装机 | 平板 `02888C1205441540`：**versionName=1.2.22**（覆盖安装，数据保留） |

**同日中间版（如实登记，未作为交付）**：**v1.2.21 / 210**（`pipocket-v1.2.21-arm64-release.apk` · 72,326,794 B ·
sha256 `42E9B203710347A38FD362F41F5551D972FCC8B0A591BE67F2822C914C8AC1A8`）—— A9 余项内容与本版相同，
但 **B16 首版门控读错字段**（见 §3），真机取证**一条失败帧都没出** ⇒ **同日以 v1.2.22 取代**（同版号重打会破坏「一版一产物」纪律）。

产物复核：与 v1.2.21 哈希不同 ✓；`releases/` **双读一致** ✓；`zipfile.testzip()` = None ✓；与构建镜像一致 ✓。

## 2. A9 余项（本版新增）

| 项 | 实现 | 真机（FACT） |
|---|---|---|
| **组头连续化** | 纯函数 `orderSessionsByWorkspace(sessions)`（`session_files.dart`）：簇顺序 = 各簇**最新会话**的先后（输入是 mtime 降序 ⇒ 首次出现序即簇序），簇内保持输入顺序；`_reload()` 里在过滤之后调用 | 零成本 `/import` 两个异工作区夹具（header `cwd` 分别 Download / default）造出交错 mtime：**7 卡 / 2 个组头**（default 组含 6 条、Download 组 1 条），不再 `default/Download/default` 三段 |
| **过滤空态** | `_emptyText()` 三分支：无命中且过滤中 ⇒「**当前工作区下没有匹配「q」的会话。**」；仅无命中 ⇒ 原文案；仅过滤中 ⇒「当前工作区还没有会话…」；并在空态下加 **「显示全部工作区」**（一键关过滤） | 过滤 ON + 搜 `DLONLY`（只在别的工作区存在）⇒ 空态文案命中 ✓；过滤 ON + 搜 `ZZZNOMATCH` ⇒ 空态 + 动作节点存在 ✓ |
| **动作可用性** | `PiTextAction('显示全部工作区') → _setOnlyCurrentWs(false)` | **收键盘后点它 ⇒ 开关文本回到 `全部工作区`** ✓（方法论见 §4） |

测试：`session_workspace_filter_test` 增至 **25 条**（9 过滤 + 6 排序 + 10 接线契约）。

## 3. B16：诊断面扩到对话级失败（方案 A）

**背景**：`_diagFrameTypes` 原来只有 `{compact, abort}` ⇒ 对话级失败在诊断包里**没有任何帧**，事后无法区分
「请求没发出 / 发出没答 / 答了是失败」。

**实现（`engine_service.dart`）**：取值刻意**只记失败帧**（正常对话零噪音）

| 出/入 | 规则 |
|---|---|
| 出 | `prompt` **只记时刻**（`_diagSentAt`/`_diagSentType`），**不落**「→」行；compact/abort 照旧落「→」行 |
| 入 | ① 任何 `success:false` 的 `response`（含 error 原文，走既有脱敏）；② `message_end` 且**判据命中失败**；③ pi 的 `error` 事件帧 |
| 判据 | 新纯函数 **`messageEndFailed(frame)`**（`engine_log.dart`）：读 **`frame['message']['stopReason'] == 'error'`** 或 **`frame['message']['errorMessage']` 非空** —— 与 `chat_reducer.dart` 的 UI 口径逐字一致 |

**首版踩坑（FACT，v1.2.21 真机）**：第一版门控读的是**顶层** `obj['stopReason']`，而失败信息实际在
**`message.stopReason`** ⇒ 黑洞代理造出的真失败**一条帧都没落**（新包里 `[diag]` 全是历史 compact 帧，`prompt` 失败帧 = 0）。
修正后 **v1.2.22 真机取证（PASS）**：

```
14:42:49 [diag ←] t=2026-10-10T14:42:49.223061 type=message_end frame={"type":"message_end","message":{"role":"assistant",
  "content":[],"api":"openai-completions","provider":"deepseek","model":"deepseek-v4-pro",
  "usage":{...全部 0...},"stopReason":"error","timestamp":1791614569186,"errorMessage":"Connection error.","thinkingLevel":"off"}}
```
（同轮共 **4 条** `message_end` 失败帧，14:42:49–14:43:03；`usage` 全 0 ⇒ 该失败路径**零计费**）

**日志量评估（FACT）**：新包总 429 行，其中 `[diag]` 40 行 = **历史 36 行 + 本轮新增 4 行**（每次失败重试 1 行）⇒ 正常对话**不新增**任何行，
失败场景按「一次尝试一行」增长，可接受。

**脱敏**：沿用既有导出脱敏（同包内历史 429 帧可见 `org-***` / `ak-fcqu***` 已掩码）✓。

测试：新增 `diag_failure_frames_test`（**19 条**：开关/白名单不回归、失败判据、`messageEndFailed` 6 条纯函数断言（含
「**顶层** stopReason 不算」这条首轮踩坑的固化）、出帧时刻簿、设置页入口仍在）⇒ 逻辑测试 **39/39**。

## 4. 方法论（本轮新增，将回写 LESSONS L49）

1. **诊断出帧为空时，先怀疑判据字段位置**：首轮按顶层 `stopReason` 读 ⇒ 一条不落；**换数据源对照**
   （读 `chat_reducer.dart` 的 UI 口径）立刻定位为 `message.stopReason`/`message.errorMessage`。
2. **软键盘遮挡下点不到 App 控件**：uiautomator 给的是 Flutter 布局坐标，**可见区域被 IME 覆盖**时点击会落到键盘上
   （本轮点「显示全部工作区」实际敲进了 `y`，查询变成 `DLONLYy`）。
   安全收键盘法（不触发「BACK 退 App」）：**先 `dumpsys input_method | grep mInputShown=true` 确认真显示，再发一次 BACK**，
   并**前后断言 `mCurrentFocus` 仍是目标包**（本轮实测：IME 1→0、前台不变）。
3. `adb shell input text` 的空格在部分布局下会截断（本轮三条失败探针的会话标题都只剩 `reply`）⇒ 自动化判据别依赖完整提示词文本。

## 5. 闸门

```
dart analyze      → No issues found!                                  ✅
逻辑测试          → 39/39 全部通过（+diag_failure_frames_test 19 条、filter 测试增至 25 条）  ✅
构建（前台/镜像） → √ Built build\app\outputs\flutter-apk\app-release.apk (69.0MB)  EXIT=0  ✅
产物 / 装机       → 双读 + zip + 镜像一致；平板 1.2.22 覆盖安装         ✅
```

## 6. 设备还原（FACT）

探针会话全删（DLONLY/DEFONLY 两个 + 三条 `reply` 失败探针），**剩 5 条全是用户会话**；
`httpProxy` 回读 `默认`、诊断帧开关回 **false**（自动压缩/自动重试仍 true）、引擎运行中、自动旋转恢复、前台 = PiPocket。
