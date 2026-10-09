# PiPocket 交付版本清单 — v1.2.8 (197)

> 唯一入库的交付记录（`releases/*.apk` 被 `.gitignore` 排除）。生成：2026-10-10 01:2x。
> 本批 = **ISSUE-087 工具卡失败态徽标**（渲染层假成功）；同批完成 **A12 残余 + B11** 的引擎级验证（MCP 进程级启停 + 入参条）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.2.8 / 197** |
| 包名 / 应用标签 | `com.pipocket.pipoc` / **PiPocket** |
| 产物 | `releases/pipocket-v1.2.8-arm64-release.apk` |
| 体积 | **72,280,418 B** |
| sha256 | `8651422E06D4F025D5A903B60D667B45C34AA85B65CF445580C5D6DD2DCD1B26` |
| 上一版（交付） | v1.2.7 72,280,498 B sha256 `6CE5DA19…B839AE` ⇒ **不同**（−80 B） |
| 装机 | **平板** `02888C1205441540` 覆盖安装 `Success`（1.2.8/197，数据保留）；手机 PMA110 仍为 v1.2.6（未接入） |
| 代码基线 | 本轮改动（`ui/chat.dart` + `chat_page.dart` + 新测试 + 升版）——见 §2；构建先行、提交紧随，`app/lib` 逐字节一致 |

## 2. 变更（ISSUE-087）

**缺陷（真机挖出）**：`ChatReducer` 一直把 `toolResult.isError` 正确记进 `ChatBlock.isError`，**但 UI 从不读它** ——
`ui/chat.dart` 的 `_badge()` 只有 `aborted` / `running` / **硬编码成功**三分支，`chat_page.dart` 也没把 `isError` 传给卡片
⇒ 失败回执（MCP `Tool … not found`、bash 非零退出……）全顶着绿色「执行成功 · 0.0s ✓」，**输出写错误、徽标说成功**。

**修复**：
- `PiToolCallCard` 增 `final bool isError`；`_badge()` 在 `running` 之后、**成功分支之前**插入失败分支
  `执行失败 · <secs> ✗`（`t.errText` / `t.errBg`；密集态 `$secs ✗`）；
- `chat_page.dart` 传 `isError: b.isError`；
- 新增 `app/test/logic/tool_error_badge_test.dart`（**11 条**源码契约断言：数据层两条路径 + 组件参数/字段 +
  徽标读 `isError` 且**顺序在前** + 失败色 + 成功态保留 + 页面传参）⇒ 逻辑测试 **30 → 31 文件**。

## 3. 闸门（全绿）

```
dart analyze        → No issues found!                                 ✅
逻辑测试            → 31/31 文件全绿（新增 tool_error_badge_test）      ✅
构建                → 单包 √ Built build\app\outputs\flutter-apk\app-release.apk (68.9MB) ✅
产物复核            → 双次读取 sha256 一致 + zipfile.testzip() 通过（440 条目）✅（AGENTS §5.2）
装机                → 平板 Success；versionName=1.2.8 / versionCode=197 ✅
真机 A/B            → 同一 hidden 会话：v1.2.7「执行成功 ✓」 ⇒ v1.2.8「**执行失败 ✗**」；direct 仍「执行成功 ✓」✅
设备还原            → 4 个探针会话删除（用户会话仍在）、`/sdcard` fixture 删除、mock kill、工作区切回 ✅
```

## 4. 同批：A12 残余 + B11 引擎级验证（零成本，FACT）

方法：设备本地 **stdio MCP 服务器** + 假 key mock 驱动工具调用（**不碰用户 MCP 配置**：全程在临时 agent 目录），
再用 F3 的 `/import` 回放真实会话到 App。证据 `_scratch/a12-mcp-probe-2026-10-10/`。

| 观察 | `exposure: direct` | `exposure: hidden` |
|---|---|---|
| MCP 服务器 | `initialize → initialized → tools/list → tools/call` ✅ | 仅 `initialize`（**无 list/call**） |
| 模型调用结果 | `MCPMOCK:A12PROBE` 真实回执 | `Tool mcp__mcpmock__echo_text not found` + `isError:true` |
| App 卡片 | `⚡ [MCP] mcpmock · echo_text` + **`入参: { "text": "A12PROBE" }`** + 成功徽标 | 修复前：绿色「执行成功」；**修复后：「执行失败 ✗」** |

⇒ **B11「进程级启停」语义坐实**：`hidden` = 从模型可见面移除（服务器仍被拉起，但不再 `tools/list`/`tools/call`），
**不是**杀进程。⇒ ISSUE-080 的该条残余关闭；**HTTP 新增 / OAuth 复制**（无端点）仍开放。

## 5. 遗留（如实）

① 其它失败形态（bash 非零退出 / `read` 不存在文件 / 编辑冲突）的徽标**未逐一取样本**（同一 `isError` 通路，属推断同径）；
② 折叠态摘要行对失败输出仍按普通文本渲染（是否加错误色**未拍板**）；
③ A12 残余：**HTTP 新增**与 **OAuth 登录复制**仍无端点未验；「App 实时发起 MCP 调用」完整链路未取真机证据（本轮走导入回放）；
④ **手机侧**：A11 停在主题 02 / v1.2.6（用户取走手机），待回退主题 21 后继续 22 套复核（详见 `VERSIONS-v1.2.7.md` §5）。

## 6. 证据

- ISSUE-087：`_scratch/a12-mcp-probe-2026-10-10/README.md`（方法 + 引擎级 direct/hidden 对照 + 4 张 A/B 截图 + 设备还原 + 未验证）
- 源码：`app/lib/ui/chat.dart`、`app/lib/chat_page.dart`、`app/test/logic/tool_error_badge_test.dart`
- ISSUE-080 A12 残余更新；`pipocket/docs/progress.md` phase-125、`acceptance.md` §27
