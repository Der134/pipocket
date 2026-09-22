# ISSUE-044 内置 bash 全废 + 工具卡看不到输出（两个 bug，互相掩盖）

## 【做什么】

用户会话里模型报告：`CANNOT LINK EXECUTABLE "../libbash.so": library "libiconv.so" not found`。
顺藤摸出**两个**真实缺陷。二者叠加导致「bash 坏了」这件事长期不可见：

### A. 动态库文件名与 DT_NEEDED 不一致 → bash 起不来
- `libbash.so`（Termux bash）的 `DT_NEEDED` 里有 **`libiconv.so`**（无版本号）；
- 资产里那份文件却按 Debian 习惯命名成 `libiconv.so.2`；
- bionic 只在**已加载库**里按 SONAME 兜底，`exec` 新进程时只按**精确文件名**在
  `LD_LIBRARY_PATH` 里找 → 找不到 → 链接失败。
- **Termux 包里真身本来就叫 `libiconv.so`**（已验证 deb：只有 `libiconv.so`，无 `.so.2`），
  是我们打包时改错了名字。它的 SONAME 仍是 `libiconv.so`，所以"看起来像能兜底"，
  实际只在同进程预加载时才有效。

**真机复现与修复验证（OPPO PMA110，原样 exec）**：
```
# 只有 libiconv.so.2 时
$ LD_LIBRARY_PATH=./ ./bash -c 'echo hi'
CANNOT LINK EXECUTABLE "./bash": library "libiconv.so" not found: needed by main executable

# 把同一文件补成 libiconv.so 后
$ LD_LIBRARY_PATH=./ ./bash -c 'echo hello-pocket-99; uname -m; seq 1 5'
hello-pocket-99
aarch64
1 2 3 4 5
```

顺带清掉 `libtinfo.so.6`：它只是 `libncursesw.so.6` 的副本（Termux 里是 symlink），
没有任何库 NEEDED 它 —— 384KB 死重（APK 54.8MB）。

### B. 工具卡永远看不到实时输出 → A 被掩盖了几个 phase
`chat_reducer` 回填 `tool_execution_end` 的条件是
`b.output.isEmpty && b.runningTool`。但 pi 的事件顺序是：

```
toolcall_start/delta/end → message_end（权威终稿，整条消息的块被重建）
                         → tool_execution_start/update/end
```

`message_end` 重建后的工具块 `runningTool=false` → 条件永远不成立 →
**实时工具卡永远显示「（运行中）」，输出从不上屏**。
（历史会话走 `get_entries` 的 `toolResult` 分支，不受影响，所以验收时"历史 2 张工具卡渲染全对"。）

⇒ ISSUE-021「真机工具调用闭环 PASS」实为误判：当时的验收是**看模型自己的回复**
（"Output: hello-pocket-99"），而 UI 那侧根本没有输出可看，bash 其实一直是坏的。

## 修复

| 文件 | 改动 |
|---|---|
| `app/assets/engine/libiconv.so` | 由 `libiconv.so.2` 改名（真身名）；`libcharset.so.1`→`libcharset.so`；删 `libtinfo.so.6` |
| `app/assets/engine/engine_manifest.json` | `assetVersion` 2 → **3**（ISSUE-032 纪律：资产变了必须 bump，老用户会提示「重装引擎资产」） |
| `app/lib/engine_setup.dart` | `engineAssets` 名单同步 + 注释写清"文件名必须等于 NEEDED" |
| `app/lib/engine_test.dart` | 自检探针的库名单同步 |
| `app/lib/chat_reducer.dart` | `ChatBlock.id`（`toolCallId`）+ `_fillToolResult()`：按 **id 精确配对** → 同名 → 最后一张空输出，**不再要求 runningTool** |
| `tools/check-engine-libs.dart` | **新增守护**：解析 ELF64，校验①文件名 vs SONAME（被 NEEDED 的别名除外）②所有 DT_NEEDED 都能按同名文件解析 |

## 【验收标准 checkbox】

- [x] `tools/check-engine-libs.dart` 通过；**故意复现旧命名时能报 3 个问题**（已验证）
- [x] `dart analyze` 零问题；逻辑测试 7 文件全绿（`chat_reducer_test` 新增
      「message_end 之后 tool_execution_end 仍按 id 回填」回归 + 历史多工具不串卡）
- [x] 真机（OPPO）：`LD_LIBRARY_PATH` 直接 exec 复现链接错误 → 补 `libiconv.so` 后跑通
- [x] 真机（OPPO，release 覆盖安装）：资产升级路径 `assetVersion 3` → 「重装引擎资产」→ 完成
- [x] 真机 E2E：对模型说 "Run this with your bash tool: echo bash-link-fixed-99"
      → **工具卡展开显示真实输出 `bash-link-fixed-99`**（不再「（运行中）」）
      → 证明 ① bash 链接修好 ② 工具输出上屏修好

## 【被什么阻塞】

无。

## 事实依据

- `libbash.so` 的 NEEDED（脚本解析 ELF）：`libandroid-support.so / libreadline.so.8 /
  libiconv.so / libdl.so / libc.so`；`libiconv.so.2` 的 SONAME 是 `libiconv.so`。
- `_scratch/bash-libiconv.deb` 的 data.tar：真身为 `libiconv.so`（1083304B，与资产同尺寸）。
- 事件字段：`toolcall_start.id` / `toolcall_end.toolCall.id` / `tool_execution_end.toolCallId`
  （`_scratch/rpc-log2.jsonl` 实测）。
- 截图：复现 `_scratch/e5.png`（旧包工具卡「（运行中）」）；修复后 `_scratch/f3.png`（真实输出）。
