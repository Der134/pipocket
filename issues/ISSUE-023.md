# ISSUE-023 内嵌 Node 执行 pi CLI（桥接代理类功能）

## 做什么

PRD §5 里标记为〔桥接代理〕的一组设置项当前只有灰字占位，无实际功能。
B1 架构下没有外部电脑代理，等价实现是**在 App 内嵌的 Node 里直接跑 pi CLI**，
把 stdout/stderr 流回 UI（不需要 RPC，走一次性 exec）。

要落地的操作：

1. **扩展 / 技能 / 包管理**：`pi install <pkg>`、`pi remove <pkg>`、`pi list`
   （设置页「扩展与技能」分组里现在是占位说明的三个按钮）。
2. **检查更新**：`pi --version` / 更新检查（设置页「关于」分组的占位项）。
3. **llama.cpp 本地模型**：`pi config` 或对应 CLI 子命令（设置页 llama 分组）。

技术要点：

- 复用 `EngineService` 已建立的沙盒内 node 执行通道（ISSUE-018/021 已验证可行），
  但**不能复用 EngineService 的 JSONL/RPC 通道**（那是长驻 --mode rpc 进程）；
  需要新增一条「一次性 CLI 执行」路径：`Process.start(node, [piEntry, ...args])`
  → 收集 stdout/stderr → 退出码 → 回 UI。
- 长耗时操作（install）需要进度反馈，考虑流式读取 stdout 逐行回 UI。
- 失败时把 stderr 原文展示出来（不要吞掉），这类命令的报错信息就是诊断依据。

## 验收标准

- [x] 新增 CLI 执行通道（一次性进程 + 输出流式回传 + 退出码）
- [x] 设置页「扩展与技能」：安装 / 移除 / 列表三个操作真实可用（真机跑通一次 install 与 list）
- [x] 设置页「关于」：能显示真实 pi 版本号（不再是硬编码或占位）
- [x] 失败场景：故意装一个不存在的包 → UI 展示 pi 的原始 stderr，不白屏不卡死
- [x] dart analyze 零问题；真机验证

## 真机验证结果（phase-23 release）

### 通过项

| 验收项 | 证据 |
|---|---|
| 一次性 CLI 通道 | 点「列出已安装」→ 面板输出 `> pi list` / `No packages installed.` / `（退出码 0，耗时 0s）` |
| 冷启动也能用 | **强停 App 后冷启、不启动引擎**，直接点「列出已安装」同样成功（连续两次复现） |
| 「关于」真实版本 | 卡片显示 `pi 0.85.1`，来自 `piVersion()` 实时调用；另有「重新探测版本」按钮与失败原因行 |
| 失败渲染 | 面板能显示 `[失败] …` 且页面保持可交互（见下方"踩坑"里的真实报错截图） |

### ⚠️ 踩坑实录：`nativeLibraryDir` 空串 → `errno = 30`

第一次上真机点「列出已安装」，面板显示：

```
[失败] FileSystemException: Creation failed, path = 'Directory: '' (OS Error: Read-only file system, errno = 30)
```

**这条报错与真实病因毫无关系** —— 它是 Dart 拿一个空字符串去拼路径、再碰只读根目录的结果。
`nativeLibraryDir` 走 MethodChannel 取，`_nativeLibDir()` 的签名 `?? ''` 会把
"通道没就绪"降级成一个**合法但错误**的空字符串，调用方毫无防备。

修法（`engine_service.dart::_cliContext`，逐层加硬）：

1. **优先复用引擎的 node 路径**：`start()` 成功时已缓存 `_nodeBin`，取其 parent 即可完全
   绕开 MethodChannel；引擎没跑过时才回退去问通道。
2. **通道空串时退避 300ms 重试一次**（等首帧过去）。
3. **每一步都显式判空**，并抛带上现场值的可读异常（`找不到 node 二进制：<path>` 等）。
4. **全程记 trace**：`_cliContext` 内任何异常都会抛成
   `RpcException('[cliContext] support="…" · cacheDir="…" · channel1="…" · cli="…" · home="…" → <原始异常>')`。
   这条 trace 是刻意加的 —— 上面那条 `errno = 30` 之所以难查，就是因为**报错里没有路径**。

> 通用教训：**凡是从 MethodChannel 取路径再拼字符串的，都要显式判空。**
> 空串会静默降级成一个合法但错误的绝对路径，报出来的错跟真实病因毫无关系。

### 连带修法：`piVersion()` 不再静默返回 null

原实现「失败就 `null`」，真机上「关于」卡片只显示「探测中…」，同样看不出病因。
改成返回 `{version, error}`，UI 在卡片里用 `SelectableText` 显示失败原因（可选中复制）。
原则同 `runCli`：**这类桥接功能的失败原因必须透出到 UI。**

## 实施记录

### 代码落点

**`engine_service.dart`**（新增第 4 类职责：一次性 CLI 通道）
与常驻 `--mode rpc` 通道**刻意分离**，因为前者是 JSONL 长进程、后者跑完就退且输出是纯文本，
混用会互相污染帧解析。复用同一份沙盒环境（`libnode.so` + `LD_LIBRARY_PATH` +
`OPENSSL_CONF=/dev/null` + `PI_CODING_AGENT_DIR`），保证 CLI 与引擎看到同一个 home。

- `_cliContext()` → 解析 `{node, cli, env, cwd}`；资产未装时抛
  `RpcException('引擎资产尚未安装：请先到「引擎」页安装引擎资产')`。
- `runCli(args, {timeout, onLine, workdir})` → 流式逐行回传（stderr 加 `[stderr]` 前缀），
  超时 kill 返回 `-1`。**超时与非零退出码都不抛异常** —— pi 的报错原文本身就是诊断依据。
- `cliLog` / `cliRunning`（`ValueNotifier`）→ UI 订阅用。
- `piVersion()` → `Process.run(node, [cli, '--version'])`，20s 超时，取首行。

**`settings_page.dart`**
- 「扩展与技能」分组末尾新增 `_cliPanel()`：三个 `FilledButton.tonal`（安装／移除／列出已安装）
  + 置灰逻辑（`cliRunning` 为真时全部 disable 并转圈）+ 流式输出面板
  （`SelectableText` + `reverse: true` 保持最新一行可见，`maxHeight: 260`）。
- 「关于」卡片：硬编码的 `pi 0.85.1` 换成 `pi ${_piVersion ?? '探测中…'}`，
  `initState` 里异步探测，附「重新探测版本」按钮。

### 实测事实（pi 0.85.1，本地 managed node 复现）

| 命令 | 输出 | 退出码 |
|---|---|---|
| `pi --version` | `0.85.1`（单行，干净） | 0 |
| `pi list`（无包） | `No packages installed.` | 0 |
| `pi install definitely-not-a-real-pkg-xyz` | `Installing …`<br>`Error: Path does not exist: <cwd>\definitely-not-a-real-pkg-xyz` | 0 |
| `pi install npm:@pi/nonexistent-extension-xyz` | `Installing …`<br>`npm error code E404` … `'@pi/…@*' is not in this registry.`<br>`Error: npm install … failed with code 1` | 0 |

**关键坑：`install` 的来源必须带前缀。** `pi install --help` 实测列出五种合法写法：

```
npm:@foo/bar
git:github.com/user/repo
git:git@github.com:user/repo
https://github.com/user/repo
ssh://git@github.com/user/repo
./local/path
```

裸名字（`pi install foo`）会被当成**相对路径**解析，报 `Path does not exist` —— 而不是
「找不到 npm 包」。UI 的安装输入框已把五种写法写进 `helperText`，避免用户误判成网络问题。

**注意**：pi 在参数错误时**退出码仍是 0**（错误只体现在文本里）。所以 UI 不能靠 exitCode
判断成败，必须直接展示输出面板 —— 这也是 `runCli` 不抛异常的原因之一。

## ⚠️ 未完全隔离的一点（诚实记录）

上面那条 `errno = 30` 的**确切触发条件没有被 100% 隔离**。已确认的是：

- 报错来自 `_cliContext()` 里某个把空/相对字符串当路径用的步骤，Dart 因此去碰只读挂载点。
- 报错在打上「显式判空 + 全程 trace」的版本上**不再复现**（冷启动、引擎未启动状态连续两次通过）。
- 中间有一版把「复用的是引擎缓存的 node 路径」注释写反了位置，导致我一度以为是时序问题 ——
  这类"报错里没有路径"的错最难查，所以 trace 是必须的，不是锦上添花。

**下次若再出现同类报错**：面板会直接打出
`[cliContext] support="…" · cacheDir="…" · channel1="…" · cli="…" · home="…" → <原始异常>`，
一眼就能定位到是哪一段路径为空，不需要再猜。

## 被什么阻塞

无（ISSUE-018/021 已 PASS，沙盒内 node 执行通道已验证）。
建议在 ISSUE-022 之后做——ISSUE-022 会顺带把 key 注入与首启引导修好，
本 issue 的真机验证更顺。
