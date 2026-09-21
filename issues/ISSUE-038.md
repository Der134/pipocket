# ISSUE-038 长会话渲染开销——脏标记缓存 + 列表 key

## 【做什么】

两个可测量的开销点（评审报告 D4）：

**① `_items` getter 每帧新建列表**：`[..._reducer.msgs, ..._notices]` 在每次 build 都执行，
而流式中 Ticker **每帧** setState → 每帧分配一个新 List。改成**脏标记缓存**：
`_itemsDirty` 置位时机 = 调用 reducer 变更方法（handleEvent/reset/absorb）、`_note()`、
发送路径新增本地消息；getter 只在脏时重建。

**② `itemBuilder` 无 key**：ListView 复用时无法对位，消息对象更新会整行重建。
给每条消息挂 `ObjectKey`（ChatMessage 实例身份稳定，跨帧复用安全）。

**不做**：把 `_msgs` 改成不可变快照/分页加载 —— get_entries 全量刷新路径已经存在且
会话文件本身在磁盘（切会话即重载），500+ 条之前的收益不值得动状态机。

## 【验收标准 checkbox】

- [x] `_items` 只在脏时重建（变更点全覆盖：_onEvent/_note/_refreshState/_send/_selfTest）
- [x] itemBuilder 消息行有 ObjectKey（KeyedSubtree 包裹）
- [x] 真机回归：历史会话（6 条含工具卡）get_entries 渲染全对；附件发送/自检流程无异常
- [x] `dart analyze` 零问题；逻辑测试全绿（5 文件 90+ 断言）

## 【被什么阻塞】

ISSUE-037（同文件），先合。

## 事实依据

- `chat_page.dart:139`（`_items` getter）、`:1071` 附近（itemBuilder 无 key）
- Ticker `_onTick` 每帧 setState（ISSUE-025 帧驱动，刻意保留，只消除它的分配成本）
