# ISSUE-087 工具卡把**失败回执**渲染成绿色「执行成功」（渲染层假成功）

> **状态**：✅ **已修复 + 真机 A/B 验证（2026-10-10，v1.2.8 / 197；代码 HEAD `8651422E` 之前的工作区同一份 `app/lib`）**。
> **发现方式**：A12/B11 MCP 探针顺带挖出（`_scratch/a12-mcp-probe-2026-10-10/`）——`exposure=hidden` 下模型调用 MCP 工具得到
> `Tool mcp__mcpmock__echo_text not found`（`isError:true`），但卡片徽标显示绿色「执行成功 · 0.0s ✓」。

## 1. 缺陷（FACT）

- `ChatReducer` **一直正确**记录失败位：历史路径 `isError: (m['isError'] as bool?) ?? false`（`chat_reducer.dart:260`）、
  实时路径 `isError: (e['isError'] as bool?) ?? false`（`:477`），并写进 `ChatBlock.isError`（`:87`）。
- **但 UI 从不读它**：`ui/chat.dart` 的 `_badge()` 只有 `aborted` / `running` / **硬编码成功**三个分支
  （`label: widget.dense ? '$secs ✓' : '执行成功 · $secs ✓', fg: t.ok, bg: t.okSoft`）；
  `chat_page.dart` 的块分派也没把 `isError` 传给 `PiToolCallCard`（构造参数里根本没有它）。

⇒ 任何失败的工具回执（MCP `not found`、bash 非零退出、`read` 不存在的文件……）都顶着**绿色成功徽标**。

## 2. 影响

与 A5（ISSUE-075 同族）**同源但不同层**：A5 修的是数据层「把失败当成功」，本项修的是**渲染层**同一类谎报。
用户视角更坏：**输出内容写着错误、徽标却是成功**，两者矛盾。

## 3. 修复（FACT）

| 文件 | 改动 |
|---|---|
| `app/lib/ui/chat.dart` | `PiToolCallCard` 增 `final bool isError`（默认 `false`）；`_badge()` 在 `running` 之后、**成功分支之前**插入失败分支：`执行失败 · <secs> ✗`（`t.errText` / `t.errBg`；密集态 `$secs ✗`） |
| `app/lib/chat_page.dart` | 块分派传 `isError: b.isError` |
| `app/test/logic/tool_error_badge_test.dart`（新） | **11 条源码契约断言**：数据层两条路径记 `isError`、组件有 `isError` 参数与字段、`_badge` 读 `widget.isError` 且**失败分支在成功分支之前**、失败态用错误底色、成功徽标保留、页面确实传参 |

## 4. 真机 A/B（FACT，同两份真实会话文件，仅版本不同）

| 版本 | 会话 | 卡片徽标 | 截图 |
|---|---|---|---|
| v1.2.7 / 196 | hidden（`isError:true`） | ⛔ **执行成功 · 0.0s ✓**（错） | `_scratch/a12-mcp-probe-2026-10-10/b_mcp_card_hidden_error.png` |
| v1.2.8 / 197 | 同一 hidden 会话 | ✅ **执行失败 · 0.0s ✗** | `…/c_after_v128_hidden_failed.png` |
| v1.2.8 / 197 | direct（`isError:false`） | ✅ 执行成功 · 0.0s ✓（**无回归**） | `…/d_after_v128_direct_ok.png` |

## 5. 闸门

`dart analyze` 0；逻辑测试 **31/31 文件**（30 → 31）；单包构建；产物
`pipocket-v1.2.8-arm64-release.apk` 72,280,418 B sha256 `8651422E06D4F025D5A903B60D667B45C34AA85B65CF445580C5D6DD2DCD1B26`
（双次读取一致 + `zipfile.testzip()` 通过 ⇒ AGENTS §5.2）；平板覆盖安装 `Success`（1.2.8/197）。

## 6. 未验证 / 残余（如实）

- **UNKNOWN**：其它失败形态（bash 非零退出 / `read` 不存在文件 / 编辑冲突）在真机上的徽标**未逐一取样本**；
  本次只用 MCP `not found` 一例（同一 `isError` 通路 ⇒ **INFERENCE**：同源同径，但未逐例实测）。
- **UNKNOWN**：折叠态摘要行（`_resultPreview`）对失败输出仍按普通文本渲染（未加错误色）—— 是否要区分，**未拍板**。
