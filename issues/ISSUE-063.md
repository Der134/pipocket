# ISSUE-063 手机端 v2：顶栏长模型名挤压 + 设置值行碰撞 + 流式 steer 入口丢失（phase-76）

状态：**✅ 已修复并手机真机验证 PASS**（2026-09-27；PiPoC/PiPoG v1.1.1/113）

## 起因

用户报：「聊天框正上方，如果模型名称过长，会把思考按钮和复制按钮挤在一起，这里需要
新的 UI 排布方案」。按「完成手机端」（修 bug + 全页体检 + 补齐此前跳过的 E2E）执行时，
体检/回归又抓到 4 处 v2 遗留，一并修复。

设备：OPPO PMA110（`3B1647011PA00000`，360×792dp，ColorOS 16 / Android 16），PiPoC 1.1.1。

## 修复清单（真机逐项验证）

### 1）聊天顶栏长模型名挤压（用户报的本体）

- 根因：`PiChatTopBar` 外层是 `Row[Expanded(标题+chips 列), 复制, ⋮]`，两个操作按钮
  **跨两行垂直居中**，chips 行可用宽度被按钮吃掉约 70dp；而模型 chip 上限 240dp +
  7dp 间距 + 思考 chip ≈ 313dp > 手机可用 ≈ 262dp → 溢出到按钮区。
  设计原型（`pipocket-ui-redesign/renders/`）里按钮属于**标题行**、chips 行**独占整宽**，
  实现没按原型做。
- 修复（`app/lib/ui/chat.dart`）：竖屏/平板改为
  `Column[ Row[Expanded(标题+cwd), 复制, ⋮], 7, Row[Flexible(模型 chip ≤240), 7, 思考 chip] ]`；
  横屏 compact 保持单行、chips 加 `Flexible` 兜底。
  模型 chip 包 `Flexible`：任何宽度下先省略模型名，**绝不推挤思考 chip 与按钮**。
- 验证：手机竖屏最坏命名 `opencode-go · deepseek-v4-flash-vision-exp`（42 字符）
  在 chip 内省略、思考 chip 与按钮无重叠；横屏 compact 单行正常（`_scratch/ph30/ph31.png`）。

### 2）统计条「上次自检」未按规格在手机竖屏隐藏

- 根因：规格 §5 `<700dp` 要求隐藏统计条右侧自检信息；代码只在 `dense`（横屏）隐藏，
  手机竖屏把 `· $0.42 · 18 条` 挤成 `· $…`。
- 修复（`app/lib/chat_page.dart`）：`selfTestText: isPhone ? null : _selfTestText`。
- 验证：竖屏统计条完整显示 `· $0.00 · 0 条`（ph30）。

### 3）设置页数值行标签与值碰撞（`keepRecentTokens` 行）

- 现象：`保留最近 tokens（keepRecentTokens）` 渲染成
  `（keepRecentTokens20000 >` + `）`——值与标签粘在一起、右括号被挤到下一行。
- 根因：`_valueRow` 用 `Expanded(标签) + Flexible(值)`，两者各分一半宽度；窄屏下标签
  只拿到一半而值其实很短（`20000`），产生视觉碰撞。
- 修复（`app/lib/settings_page.dart`）：`LayoutBuilder` 计算，值列限宽 45% 且与标签
  **保证 10dp 间距**，标签拿剩余宽度（短值时标签可获得约 85%）。
- 验证：手机设置页两行恢复「标签两行 + 值右对齐」的整洁形态（ph22）。

### 4）（E2E 抓到的功能性回归）v2 流式中发送入口丢失 → steer/followUp 无法触发

- 根因：v2 重写 composer 时丢掉了 v1 的 `onSubmitted: (_) => _send()`；而流式中发送钮
  按规格「同位替换」为停止钮 → 流式期间**没有任何发送触发路径**，steer/followUp 弹窗不可达。
- 修复（`app/lib/ui/chat.dart`）：TextField 补 `textInputAction: TextInputAction.send`
  与 `onSubmitted`（可发送且 enabled 时 `onSend()`）；手机 IME 右下角呈「发送」键。
- 验证：手机真机流式中发送 → 弹窗二选一（steer 推荐 / followUp）→ 确认发送 →
  模型按新指令回复（截图 ph24/ph27）；`streamingBehavior` 记忆写入且设置页可见。

### 5）设置页跨 Tab 偏好显示陈旧（E2E 副作用发现）

- 现象：聊天页写入 `streamingBehavior=steer` 后切到设置页，行内仍显示「每次询问」
  （IndexedStack 常驻页不重建、不重读）；冷启动后才显示真实值。
- 修复：`shell_state.dart` 新增 `activeTab` ValueNotifier（Shell 切 Tab 时更新，
  `main.dart::_select`）；设置页监听 `activeTab`，切回设置页时 `_reload()`。
- 验证：设置页改「每次询问」→ 行内即时刷新；冷启动后读到真实值 `steer（同轮换口）`（ph28）。

## 真机验收矩阵（OPPO PMA110 / 360×792dp，PiPoC v1.1.1）

| 项 | 结果 |
|---|---|
| 聊天竖屏（长模型名 42 字符） | ✅ chip 内省略、无重叠（ph30） |
| 聊天横屏 compact（icon rail 56） | ✅ 单行：标题 + chips + 按钮（ph31） |
| PiPoG 竖屏 | ✅ 新顶栏布局正常（ph32） |
| 统计条手机竖屏 | ✅ 自检隐藏，费用/条数完整显示 |
| 会话页长按菜单 + 导出 HTML | ✅ 六项菜单；回执路径换行完整（ph6/ph7） |
| 附件链路（SAF test-note.md → 内联 → 模型） | ✅ 模型回复 `PLUTO-4217`（ph19–21） |
| steer 弹窗 + 投递（此前跳过项） | ✅ 确认后模型按新指令回复（ph24/ph27） |
| 命令条 `/` 横滚 | ✅（ph17） |
| 引擎 / 设置 / 供应商 / 工作区浏览器 | ✅ 逐屏无裁切（ph8–16、ph22） |
| 闸门 | `dart analyze` 零问题；`run-logic-tests` 18/18 |

## 遗留

- 平板（宽屏/四栏）本轮设备未连机：改动为共享代码，竖屏分支数学上更宽松（chips 整宽），
  下次连机抽查四栏聊天即可。
  → ✅ **已补齐（2026-09-27 phase-77，ISSUE-064）**：小米平板横屏 1280dp 四栏实测——
  顶栏按钮进标题行、chips 整宽、长模型名在 chip 内省略不推挤、统计条保留「上次自检」、
  设置数值行不碰撞、流式 steer 弹窗 + 同轮投递全部 PASS；同时抓到并修掉 6 项**平板专有**缺陷
  （rail 版本号陈旧 / 菜单锚点按整窗 / 旋转丢 ChatPage 状态 / 面板按钮长回执 overflow /
  自检失败仍记假 ✓ / 面板长路径静默裁切），见 `ISSUE-064.md`。
- **[原判，2026-09-27 记录，已被 phase-81 更正]** 手机当前会话被切到 `deepseek-v4-flash-vision-exp`
  （空会话）；原 `kimi-k2.6` 不在当前 `get_available_models` 列表里，无法从 picker 切回
  ——当时的定性是「属引擎模型列表状态，非 UI 缺陷」。
  → ⚠️ **原判作废：这是「没滚到底」的可见性假象（2026-09-28 phase-81 真机更正）**。
  phase-81 手机实测（OPPO PMA110，v1.1.4/116 与 v1.1.5/117）逐屏 dump 模型 picker 到底：
  `get_available_models` 共 **32 项、全部 `opencode-go/*`**，`opencode-go/kimi-k2.6` 按目录序是
  **第 13 行**，而手机竖屏**单屏只显示 7 行** → 它在第 3 屏，上一轮把它当成了「不在列表里」。
  本轮已**实际选中切回**：顶栏 chip 变回 `opencode-go · kimi-k2.6`，占位文案 `引擎已就绪：kimi-k2.6 · off`。
  证据 `_scratch/ph/ph09b_d8_picker_screen01..14.xml`、`ph09b_d8_picker_screens.txt`、
  `ph09b_d8_picker_models.txt`（去重 32 行，`providers: {'opencode-go': 32}`）、
  `ph09c_d8_picker_kimi_visible.png`、`ph09d_d8_after_switch_kimi.png/.xml`。
  **局限（如实）**：release 无 run-as，拿不到 `get_available_models` 的**原始 JSON 报文**；
  上述「原始证据」是 UI 逐屏 dump（该 UI 是 RPC 返回项的忠实投影，代码路径 `chat_page.dart:468-529`）
  + 诊断包输入侧快照（`ph18_diagnostics_pipoc.txt`）互证。详见 `docs/progress.md` phase-81 段的「D8 更正」。
- E2E 产生少量真实模型调用（约 5–6 次 flash 级调用，合计 <$0.01）。
- **新增（2026-09-28 phase-81 手机真机发现并修复）**：旋转后引擎页「上次自检」回执丢失、
  转回不恢复 → 见 `issues/ISSUE-067.md`（属 ISSUE-064「跨密度重建丢状态」同族，v1.1.5/117 复验 PASS）。
