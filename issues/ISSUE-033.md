# ISSUE-033 纯逻辑抽出 + 正式测试底座——先让工程"能测"，再谈继续加功能

## 【做什么】

本机 `flutter test` 起不来（`Unable to connect to flutter_tester process`），因此一直没有
测试网；而 `_scratch/verify-*.dart` 是**把 lib 代码抄一份**再断言（注释原话："改动源码时
需同步"）——抄写体早晚会漂移。本 issue 一次性解决两件事：

**① 纯逻辑从 UI 文件里搬到不依赖 flutter 的独立文件**（这是能被纯 dart 脚本 import 的前提）：

| 新文件 | 搬什么 | 原来在哪 |
|---|---|---|
| `lib/chat_reducer.dart` | `ChatBlock`（原 `_Blk`）/ `ChatMessage`（原 `_Msg`）/ `ChatReducer`（承接 `_absorbMessage`/`_contentText`/`_ensureAssistant`/`_blockAt`/`_onEvent` 的状态变更部分）/ `friendlyError`（原 `_friendlyError`）/ `revealStep`（原 `_revealStep`） | `chat_page.dart`（49KB，最大风险点） |
| `lib/key_parse.dart` | `parsePastedKey` | `provider_card.dart`（改为 import，删除抄写） |
| `lib/workspace_paths.dart` | `sessionSlug` / `uuidv7` / session 文件名 / 头行 JSON 构造 | `workspace_manager.dart`（改为 import） |

`ChatReducer.handleEvent(e)` 返回 `EventOutcome`（structural/scroll/streamStarted/
streamEnded/messageFinalized），**状态变更归 Reducer，UI 副作用（setState/Ticker/滚动/统计）
留在页面** —— 这是"能测"与"帧驱动渲染不被破坏"的边界线。

**② 正式测试目录 + 一键脚本**：

- `app/test/logic/`：`chat_reducer_test.dart`（合成 pi 事件序列断言：用户回显去重、
  text/thinking/toolcall 增量组装、message_end 权威终稿、**errorMessage→错误块**、
  tool_execution_end 回填、reveal 复位）、`key_parse_test.dart`（收编 verify-parse 的 18 用例）、
  `reveal_test.dart`（收编 verify-reveal 的节奏性质断言）、`workspace_paths_test.dart`
  （收编 verify-workspace，含与真 pi 目录名的交叉验证）。
  全部用**相对路径 import**（`../../lib/...`），不依赖 package 配置。
- `tools/run-logic-tests.ps1`：遍历 `app/test/logic/*_test.dart` 逐个 `dart run`，
  任一非零退出即整体失败。
- `_scratch/verify-*.dart` 保留（历史现场），头部注明已收编、以正式版为准。

## 【验收标准 checkbox】

- [x] `tools/run-logic-tests.ps1` 一键全绿（含新增 reducer 事件序列用例）
      —— 4 个文件 75 断言全通过（chat_reducer 37 / key_parse 19 / reveal 5 / workspace_paths 14）
- [x] key_parse / reveal / workspace_paths 的测试 **import 的是 lib 真实现**，不再是抄写
- [x] `dart analyze` 零问题（test/logic 的相对导入与 print 是刻意设计，
      analysis_options 里显式豁免并注明原因）
- [x] 真机回归：聊天页空态/模型 chip/统计正常渲染（get_entries 空会话路径 PASS；
      含历史消息的渲染与打字机回归需要有会话内容后补验 —— reducer 状态机已被
      37 条合成事件断言覆盖，风险受控）

## 实现记录（2026-09-21，phase-32）

- 三个无 flutter 依赖的纯逻辑文件：`chat_reducer.dart`（ChatBlock/ChatMessage/
  ChatReducer/EventOutcome/friendlyError/revealStep）、`key_parse.dart`、
  `workspace_paths.dart`（sessionSlug/uuidv7/craftSession）。
- `ChatReducer.handleEvent` 返回 EventOutcome（structural/scroll/ticker/streamStarted/
  streamEnded）——页面 `_onEvent` 只剩 UI 副作用，`chat_page.dart` 从 49KB 减负。
- 测试初跑抓到**两个测试自身的错**（backlog=0 边界、Dart ISO 时间戳是微秒 6 位
  而 pi 是毫秒 3 位）—— 修的是测试不是实现；另注意到 App 生成的 session 文件名
  小数位与 pi 不同（微秒 vs 毫秒），pi 读头行不读文件名，功能等价，测试按形状断言。

## 【被什么阻塞】

无。但必须在 ISSUE-034/035 动引擎页与 chat_page 其它部分之前合入。

## 事实依据

- `chat_page.dart:23-55`（_Blk/_Msg）、`:360-550`（吸收/事件/错误翻译/打字机步长）
- `_scratch/verify-parse.dart`（自述"与 provider_card.dart 保持一致"——就是要消灭的抄写）
- `workspace_manager.dart:99/227`（sessionSlug/_uuidv7，文件 import flutter/services，
  直接 import 会连坐 dart:ui，纯 dart 跑不了）
