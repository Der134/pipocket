# ISSUE-043 聊天列表「拖不动」——自动跟随与用户拖动抢滚动

## 【做什么】

用户报（OPPO PMA110 / 360dp）：「在 OPPO 手机端操作直接拖不动聊天的输出结果」。

### 根因（代码级，已复现）
`chat_page` 的自动跟随判据写错：

1. `_onScrollNotification` 用 **「离底部 < 80dp」** 判"在底部"（`_followSlack = 80`）；
2. 每帧 `_followScroll()` 又按 **剩余距离的 28%** `jumpTo` 回拉。

两者叠加：用户从底部往上拖不到 80dp 时，跟随仍判定"在底部"→ ticker 每帧把刚
拖出的距离拽回 72%。慢速拖动永远逃不出底部附近，手感就是"拖不动"。
平板（视口高）没暴雷是因为测试会话内容短、列表本来就不可滚。

### 修复
1. **判定改"贴底"**（`bottomEpsilon = 2px`），拖动期间**只有"向下 + 贴底"才允许打开跟随**；
2. 手指按下（`ScrollStartNotification.dragDetails != null`）立即关跟随，拖动中不许反向打开；
3. `_scrollDown()`（收发消息时的自动滚底）在 `_userDragging` 时不生效；
4. **`_selfScrolling` 自滚动标记**：`jumpTo` 会同步派发 Start/Update/End 三种通知，
   不加标记时跟随会把自己判成"用户停止滚动"而关掉自己
   （实测：发出消息后列表停在半空、不再跟随）；
5. 规则抽成纯函数 `lib/scroll_follow.dart` `ScrollFollow.nextFollow()`（无 flutter 依赖），
   新增 `app/test/logic/scroll_follow_test.dart` **20 断言**锁住（含旧 80dp slack 的回归用例）。

## 【验收标准 checkbox】

- [x] `dart analyze` 零问题；逻辑测试 7 文件全绿（新增 scroll_follow_test 20 断言）
- [x] release 构建 + OPPO 覆盖安装（同签名 `450abf95…`，凭证保留）
- [x] **跟随时慢速上拖**：列表随手指移动（不再弹回底部），底部出现「↓回到底部」✅
- [x] **点「↓回到底部」后跟随即恢复**（按钮消失、停在底部）✅
- [x] **流式输出期间/结束后仍保持贴底跟随**（`_selfScrolling` 回归，12 条消息会话实测）✅

## 【被什么阻塞】

无。

## 事实依据

- 旧实现：`_followSlack = 80.0` + `_followScroll()` 每帧 `jumpTo(pixels + delta * 0.28)`。
- `ScrollPosition.jumpTo()` 内部 `didStartScroll/didUpdateScrollPositionBy/didEndScroll` 同步派发
  Start/Update/End 通知，故必须用 `_selfScrolling` 区分。
- 真机证据：`_scratch/v5.png`（点 ↓ 后贴底、无 ↓ 按钮）→ 慢速上拖 → `_scratch/v6.png`
  （内容上移、↓ 按钮出现）；流式结束后 `_scratch/v8.png`（贴底、无 ↓ 按钮）。
- 附：同会话模型报告 `CANNOT LINK EXECUTABLE "../libbash.so": library "libiconv.so" not found`。
  经查 `libbash.so` 的 NEEDED 确为无版本号的 `libiconv.so`，而资产只带 `libiconv.so.2`；
  但同设备另一会话 `seq 1 60` 成功（工具链正常路径可用）→ 该报错来自相对路径调用，
  另行观察，不在本 issue 范围。
