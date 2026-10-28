/// 聊天纯逻辑（ISSUE-033）：pi 引擎事件 → 消息模型的状态机。
///
/// **本文件不 import flutter** —— 这是硬约束：本机 `flutter test` 起不来
/// （tester WebSocket 失败），自动化测试走 `app/test/logic/` 的纯 dart 脚本，
/// 它们要能直接 import 这里（见 issues/ISSUE-033.md）。
///
/// 边界划分（"能测"与"帧驱动渲染不被破坏"的分界线）：
/// - **状态变更归 [ChatReducer]**：消息/块的组装、错误翻译、用户回显去重；
/// - **UI 副作用留在页面**（chat_page.dart）：setState 时机、Ticker、滚动、统计刷新。
///   Reducer 通过 [EventOutcome] 告诉页面"刚才发生了什么"。
///
/// 事件语义依据 docs/rpc-probe.md 实测：message_update 的 delta 覆盖式组装，
/// message_end 为权威终稿；agent_settled 表示一轮结束。
library;

import 'dart:convert';

import 'usage_metrics.dart';

/// 逐帧揭示多少字符（ISSUE-025，原 `_ChatPageState._revealStep`）。
///
/// 两条约束决定这个公式：
/// 1. **不能跳**：单帧推进要小到肉眼看不出"块"。下限 6 字符/帧（≈360 字符/秒）。
/// 2. **不能落后**：积压按 1/6 比例吃掉，追平耗时是对数级——
///    500 字符积压约 24 帧（0.4s）、10 万字符约 53 帧（0.9s）。
///    无论网络一次塞进来多少字，界面落后都不超过 1 秒。
///
/// 积压 ≤6 时当帧放完：少量积压加任何延迟都只会让"模型打字"变慢，没有观感收益。
int revealStep(int backlog) {
  if (backlog <= 6) return backlog;
  final s = backlog ~/ 6;
  return s < 6 ? 6 : s;
}

/// 工具耗时（引擎 `tool_execution_end.durationMs`，毫秒）→ 工具卡徽标文案 `1.7s` / `0.4s`。
/// 与工具卡实时计时器（`ui/chat.dart` `_elapsed`）同格式，避免终态数字跳变。
String fmtToolMs(double ms) => '${(ms / 1000).toStringAsFixed(1)}s';

/// 一张图片块（ISSUE-085 F5）。pi 的规范形状（回源 `tools/.../read.js:27,38`、
/// `core/agent-session.js:1499`）：`{ type:"image", data:<base64>, mimeType:"image/png", note?:string }`。
///
/// 来源有三处：① `read` 工具读图片文件；② 用户附图被规范化进 content；③ codemode 内
/// `models.generateImages()`（分类器/图像生成都在沙箱内跑，App 只消费结果）。
class PiImagePart {
  const PiImagePart({required this.data, required this.mime, this.note = ''});

  /// base64（**不含** `data:` 前缀）。
  final String data;
  final String mime;

  /// `read` 工具附带的说明文字（图片文件时为路径等）。
  final String note;

  /// 解析一个 content 块；不是图片块 ⇒ null。
  static PiImagePart? fromContent(Map<String, dynamic> m) {
    if (m['type'] != 'image') return null;
    final d = m['data'];
    if (d is! String || d.isEmpty) return null;
    return PiImagePart(
      data: d,
      mime: '${m['mimeType'] ?? m['mime_type'] ?? ''}',
      note: '${m['note'] ?? ''}',
    );
  }

  /// 解码后的粗略字节数（base64 → 3/4）；无效 base64 可能偏小，仅作护栏用。
  int get approxBytes => data.length * 3 ~/ 4;

  /// 是否超过渲染护栏（8 MB；`attach.dart` 的输入上限是 6 MB，同族）。
  static const int maxRenderBytes = 8 * 1024 * 1024;
  bool get tooLarge => approxBytes > maxRenderBytes;
}

/// 一条渲染块（与 pi 的 content 块一一对应）
class ChatBlock {
  String kind; // text | thinking | tool | error | image
  String text = '';
  String toolName = '';
  String args = '';
  String output = '';

  /// 图片（ISSUE-085 F5）：
  /// - `kind == 'image'` ⇒ 独立图片块（消息内容里的 image 块），通常 1 张；
  /// - `kind == 'tool'` ⇒ 工具结果里的图片（可多张），与 [output] 并存。
  final List<PiImagePart> images = [];

  /// 工具调用 id（`toolcall_start.id` / `toolcall_end.toolCall.id` /
  /// `tool_execution_end.toolCallId`）。用它把执行结果精确配对到对应工具卡；
  /// 没有它时一轮里多个工具会互相错配（ISSUE-044 一并修）。
  String id = '';
  String? seconds;
  bool runningTool = false;
  bool isError = false;

  /// 用户停止（abort）导致的中止态：工具卡显示灰「已中止」（设计 §3.6.3）。
  bool aborted = false;

  /// 打字机效果用的「已显示字符数」（ISSUE-025）。
  ///
  /// - `-1` = 不做打字机，整段直接显示（历史消息、工具卡、错误卡、终稿）；
  /// - `>= 0` = 流式中，逐帧从 0 揭示到 [text] 的长度。
  ///
  /// 为什么不直接改 [text]：pi 的 delta 到达是**成批的**（网络分片），
  /// 直接渲染就是"一大块突然出现 + 整屏跳一下"。把"已收到"和"已显示"分开，
  /// 显示进度由动画帧控制，才是连续的打字机效果。
  int reveal = -1;

  ChatBlock(this.kind);

  /// 实际渲染用的文本。
  String get visible =>
      reveal < 0 || reveal >= text.length ? text : text.substring(0, reveal);
}

/// 一条消息（role: user | assistant | system；system = App 本地命令回显）
class ChatMessage {
  final String role;
  final List<ChatBlock> blocks = [];
  ChatMessage(this.role);
}

/// [ChatReducer.handleEvent] 的产出：状态变更已在 Reducer 内完成，
/// 这里只描述**页面需要做的 UI 副作用**。
class EventOutcome {
  /// 需要当帧 setState（结构性变化：新块/参数更新/终稿/工具结果）。
  bool structural = false;

  /// 需要滚到底部。
  bool scroll = false;

  /// 需要 Ticker 在跑（有新内容要逐帧揭示）。
  bool ticker = false;

  /// 一轮开始（agent_start）→ 页面置 _streaming=true。
  bool streamStarted = false;

  /// 一轮结束（agent_settled）→ 页面置 _streaming=false 并刷新统计。
  bool streamEnded = false;
}

/// 把 pi 的原始报错翻译成"下一步该做什么"，原始文本附在后面不吞掉。
///
/// 为什么必须翻译：pi 返回的是裸 HTTP 错误（401/402/429…），直接甩给用户
/// 等于没信息；而这类错误的处理动作是固定的，可以明确指引。
/// 原始错误一律保留在末尾——它是排查依据，不能只留友好文案。
String friendlyError(String? raw) {
  final r = raw?.trim() ?? '';
  if (r.isEmpty) return '请求失败，但 pi 未给出具体原因（stopReason=error）。';
  // F2b：pi 的缺凭证文案是 `No API key for <provider>/<model>`（**小写 k**），
  // 而这里原先只做大写敏感的 'API Key' 匹配 → 整类落到兜底「请求失败。」，
  // 用户既看不到原因也拿不到动作。缺凭证判定统一走小写副本（大小写无关）。
  final lower = r.toLowerCase();
  String action;
  if (r.contains('401') || r.contains('403') ||
      r.contains('invalid_authentication') || lower.contains('api key') ||
      r.contains('Unauthorized')) {
    action = 'API Key 无效或已过期 → 到「引擎」页重新录入 Key，然后停止并重启引擎使其生效。';
  } else if (r.contains('402') || r.contains('insufficient') ||
      r.contains('balance') || r.contains('quota')) {
    action = '账户余额不足或额度用尽 → 充值后重试。';
  } else if (r.contains('429') || r.contains('rate') || r.contains('Rate')) {
    action = '请求过于频繁被限流 → 稍等片刻再试。';
  } else if (r.contains('500') || r.contains('502') ||
      r.contains('503') || r.contains('overloaded')) {
    action = '供应商服务端异常 → 稍后重试，或换一个供应商/模型。';
  } else if (lower.contains('410') || lower.contains('gone') ||
      lower.contains('delisted') || lower.contains('decommission') ||
      lower.contains('model not found') || lower.contains('no such model') ||
      lower.contains('unknown model') || lower.contains('unsupported model') ||
      lower.contains('invalid model') ||
      lower.contains('unavailable') || lower.contains('not available') ||
      r.contains('已下架') || r.contains('已下线')) {
    // F2c：模型/端点被供应商下架或停用（ISSUE-068 真机：`410: {"type":"ModelDeprecated"…}`
    // 原先不在任何已知模式里 → 兜底「请求失败。」，用户看不出该换模型）。
    // F2d-2：`unknown/unsupported/invalid model` 是**预防性**措辞（task-10 真机复核后
    // 若与实际文案不符，只改这一处），与 F2c 共用同一动作文案。
    // 位置：**在 5xx 之后**——`503 Service Unavailable` 里的 `unavailable` 必须仍归
    // 服务端异常，不能被本支抢走。
    action = '该模型已被供应商下架或不可用 → 到「设置 · 模型」改选一个可用模型；'
        '若是默认模型，请同时改「默认供应商/模型」并重启引擎。';
  } else if (lower.contains('connection') || lower.contains('socket') ||
      lower.contains('network') || lower.contains('timed out') ||
      lower.contains('timeout') || lower.contains('etimedout') ||
      lower.contains('econnrefused') || lower.contains('enotfound') ||
      r.contains('超时') || r.contains('连接失败') || r.contains('网络')) {
    // F2d：与 error_attribution.piErrorInfo 的网络分支对齐（大小写无关）。
    // tb-dev task-6 真机：断网时本分支只认 timeout/ETIMEDOUT/ECONNREFUSED/ENOTFOUND，
    // `Connection error.` 落到兜底「请求失败。」，而聊天页气泡（piErrorInfo）给的
    // 是网络文案 —— 同一错误两处不一致。ETIMEDOUT/ECONNREFUSED/ENOTFOUND 各自显式
    // 列出（`timeout` 并不是 `etimedout` 的子串）只是为可读性，语义已由小写副本覆盖。
    action = '网络不可达或超时 → 检查网络；若用了自定义 Base URL，确认其可访问。';
  } else if (lower.contains('aborted') || lower.contains('cancelled') ||
      lower.contains('canceled') || lower.contains('terminated') ||
      r.contains('已中止') || r.contains('已取消')) {
    // B4（2026-10-10 真机样本）：用户点「停止」后 pi 回 `Request was aborted`，
    // 原先落到兜底「请求失败。」—— 标题（错误卡）已显示「已中止」，但**正文没有可执行说明**。
    // 中止是用户主动动作，不是失败 ⇒ 正文要说明「未完整 + 下一步怎么走」。
    action = '已按你的要求中止，本次回复不完整 → 可直接重发，或继续提问从当前上下文接着走。';
  } else {
    action = '请求失败。';
  }
  return '$action\n\n原始错误：$r';
}

/// 回执里原始错误的显示上限（字符）：足够带上 HTTP 状态与供应商原文，又不至于
/// 把 hero 副标题（' · ' 拼接的单段文本）与引擎面板徽标撑成一大坨。
const int selfTestRawMax = 200;

/// 自检失败回执（F2a）：动作行 + **原始错误**，拼成**单行**。
///
/// 为什么必须带 raw：失败回执只存内存（不落盘，见 engine_page.runSelfTest），
/// 而 phase-81 真机上诊断包/logcat 都拿不到它——UI 里这一行是唯一能把根因带出
/// 设备的取证文本。此前这里用 `friendlyError(...).split('\n').first` 把
/// `原始错误：<raw>` 整段丢掉，两次自检失败的根因在设备上完全查不到。
///
/// 为什么单行：hero 副标题把状态项用 ' · ' 拼在一行里显示；raw 里的换行折算成
/// 空格再截断，避免把多行原文塞进副标题/徽标。
String selfTestFailureReceipt(String? raw) {
  final r = raw?.trim() ?? '';
  final action = friendlyError(r).split('\n').first;
  if (r.isEmpty) return action;
  final oneLine = r.replaceAll(RegExp(r'\s+'), ' ').trim();
  final shown =
      oneLine.length > selfTestRawMax ? '${oneLine.substring(0, selfTestRawMax)}…' : oneLine;
  return '$action（原始错误：$shown）';
}

/// 事件状态机：持有消息列表，把 pi 的事件流变成可渲染的模型。
class ChatReducer {
  final List<ChatMessage> msgs = [];
  ChatMessage? _curAssistant;

  /// 用户消息回显抑制（ISSUE-012）：本地已渲染的消息在 message_start 回显时跳过；
  /// 流式中 steer/followUp 排队的消息则在回显时正式吸收进列表。
  /// 页面发送时写入（mode: local | absorb），本类在 message_start 时消费。
  final List<Map<String, String>> pendingUserEcho = [];

  ChatMessage? get curAssistant => _curAssistant;

  /// 实时用量/时延累加器（底栏状态条与统计面板的数据源；口径见 `usage_metrics.dart`）。
  final LiveStatsAccumulator usage = LiveStatsAccumulator();

  /// 助手消息起始时刻（算模型用时/TTFT）；`_firstDeltaAt` 为本次消息首个文本增量时刻。
  DateTime? _assistantStartedAt;
  DateTime? _firstDeltaAt;

  /// 工具调用起始时刻（按 toolCallId；`tool_execution_start → end` 得工具用时）。
  final Map<String, DateTime> _toolStartedAt = {};

  /// 当前会话实时统计快照：轮/步/工具数**从渲染层消息数出**（单一事实源，不双计）。
  LiveStats get liveStats {
    var rounds = 0;
    var steps = 0;
    var tools = 0;
    for (final m in msgs) {
      if (m.role == 'user') {
        rounds++;
      } else if (m.role == 'assistant') {
        steps++; // 一条助手消息 = 一次模型推进（与 pi 侧「步」同量级）
        for (final b in m.blocks) {
          if (b.kind == 'tool') tools++;
        }
      }
    }
    return usage.snapshot(rounds: rounds, steps: steps, toolCalls: tools);
  }

  /// 全量重建前调用（会话切换 / 引擎重启后的 get_entries）。
  void reset() {
    msgs.clear();
    _curAssistant = null;
    usage.reset();
    _assistantStartedAt = null;
    _firstDeltaAt = null;
    _toolStartedAt.clear();
  }

  /// 用户按停止：把所有运行中的工具块标记为「已中止」（UI 立即反馈；
  /// 后续 tool_execution_end 到达时仍会正常写入终态输出）。
  ///
  /// 同时置 [_userAborted]：pi 会把「被用户中止的工具调用」上报为 **error**
  /// （真机 v1.2.41 实测：停止后台运行后工具卡显示 `执行失败 ✗`），若原样渲染，
  /// 用户看到的永远是「失败」而不是设计稿要求的灰「已中止」。
  /// 该 flag 在本轮结束时清掉 —— 它只覆盖「用户主动中止」这一种终态。
  void markRunningToolsAborted() {
    _userAborted = true;
    _markRunningToolsAborted();
  }

  /// 把所有仍在运行的工具体标记为「已中止」—— 客户端按停止 与 引擎 `agent_settled.aborted`
  /// （pi 1.1.0 权威字段）两条路径共用。
  void _markRunningToolsAborted() {
    for (final m in msgs) {
      for (final b in m.blocks) {
        if (b.kind == 'tool' && b.runningTool) {
          b.runningTool = false;
          b.aborted = true;
        }
      }
    }
  }

  /// 本轮是否被用户主动中止（见 [markRunningToolsAborted]）。
  bool _userAborted = false;

  /// 工具终态落定：用户本轮中止过 ⇒ 显示「已中止」，否则按 pi 的 isError 走。
  void _applyToolTerminal(ChatBlock b, bool isError) {
    if (_userAborted && isError && b.kind == 'tool') {
      b.aborted = true;
      b.isError = false;
      return;
    }
    // 正常终态要**清掉**可能残留的 aborted（否则一张曾标记中止的卡会永久显示「已中止」）。
    b.aborted = false;
    b.isError = isError;
  }

  /// 把一条 pi message（get_entries 或 message_end）转换为渲染消息
  void absorbMessage(Map<String, dynamic>? m, {bool notifyFailure = false}) {
    if (m == null) return;
    // 用量累加（口径见 usage_metrics.dart：assistant / toolResult 的 usage 同并一组 totals）。
    if (m['usage'] is Map) {
      usage.addMessageUsage((m['usage'] as Map).cast<String, dynamic>());
    }
    final role = m['role'] as String? ?? '';
    final content = m['content'];
    final msg = ChatMessage(role == 'user' ? 'user' : 'assistant');
    if (role == 'toolResult') {
      // 历史路径：toolCall 与 toolResult 是两条独立 entry。
      // 能配上就把结果填进那张工具卡（args + output 同卡，不再出现"半张卡"），
      // 配不上才退回"单独一张结果卡"（宁可多显示也不能丢内容）。
      if (_fillToolResult(
        id: (m['toolCallId'] as String?) ?? '',
        name: (m['toolName'] as String?) ?? 'tool',
        output: contentText(content),
        isError: (m['isError'] as bool?) ?? false,
        images: imageParts(content),
      )) {
        return;
      }
      final b = ChatBlock('tool')
        ..toolName = (m['toolName'] as String?) ?? 'tool'
        ..isError = (m['isError'] as bool?) ?? false
        ..output = contentText(content)
        ..images.addAll(imageParts(content));
      msg.blocks.add(b);
    } else if (content is String) {
      msg.blocks.add(ChatBlock('text')..text = content);
    } else if (content is List) {
      for (final c in content) {
        final cm = (c as Map<dynamic, dynamic>).cast<String, dynamic>();
        switch (cm['type']) {
          case 'text':
            msg.blocks.add(ChatBlock('text')..text = (cm['text'] as String?) ?? '');
          case 'thinking':
            msg.blocks.add(ChatBlock('thinking')..text = (cm['thinking'] as String?) ?? '');
          case 'toolCall':
            final tcid = (cm['id'] as String?) ?? '';
            msg.blocks.add(ChatBlock('tool')
              ..id = tcid
              ..toolName = (cm['name'] as String?) ?? ''
              ..args = const JsonEncoder.withIndent('  ').convert(cm['arguments'] ?? {})
              // A25/L72：`message_end` 权威重建可能发生在**工具仍在执行**时（真机实测 v1.3.2：
              // `bash: sleep 60` 的 assistant 消息到工具结束才落地）。重建若一律归 `runningTool=false`，
              // 卡片会先出现再消失、或瞬间显示「执行成功 · 0.0s ✓」⇒ 在飞工具（`_toolStartedAt` 有该 id 且未 end）保持「运行中」。
              ..runningTool = tcid.isNotEmpty && _toolStartedAt.containsKey(tcid));
          // ISSUE-085（F5）：图片块独立成一屏块（此前被静默丢弃）。
          case 'image':
            final img = PiImagePart.fromContent(cm);
            if (img != null) {
              msg.blocks.add(ChatBlock('image')..images.add(img));
            }
        }
      }
    }
    // 历史回放（get_entries）不经过 message_end，失败/中止的提示要在这里补，
    // 否则重启后半截内容还在、「已中止」却消失（真机 2026-10-20）。
    if (notifyFailure && role == 'assistant') {
      final err = m['errorMessage'] as String?;
      final stop = '${m['stopReason'] ?? ''}';
      if (err != null || stop == 'error' || stop == 'aborted') {
        msg.blocks.add(ChatBlock('error')..text = friendlyError(err));
      }
    }
    if (msg.blocks.isNotEmpty) msgs.add(msg);
  }

  /// 把一条工具结果回填到工具卡上（历史路径与实时路径共用）。
  ///
  /// 匹配顺序：toolCallId 精确 → 同名且尚无输出的卡 → 最后一张尚无输出的卡。
  ///
  /// **绝不能要求 `runningTool == true`**（旧实现的 bug）：pi 的事件顺序是
  /// 先 `message_end`（权威终稿重建整条消息的块，runningTool 归 false），
  /// 再 `tool_execution_end`。用 runningTool 当条件会永远匹配不上，
  /// 工具卡就一直显示「（运行中）」且看不到任何输出 —— 这也是内置 bash
  /// 链接失败长期没人发现的原因（ISSUE-044）。
  bool _fillToolResult({
    required String id,
    required String name,
    required String output,
    required bool isError,
    List<PiImagePart> images = const <PiImagePart>[],
    double? durationMs,
  }) {
    ChatBlock? byName;
    ChatBlock? anyEmpty;
    for (final msg in msgs.reversed) {
      for (final b in msg.blocks.reversed) {
        if (b.kind != 'tool' || b.output.isNotEmpty || b.images.isNotEmpty) continue;
        if (id.isNotEmpty && b.id == id) {
          _applyToolResult(b, output, isError, images, durationMs);
          return true;
        }
        if (byName == null && name.isNotEmpty && b.toolName == name) byName = b;
        anyEmpty ??= b;
      }
    }
    final target = byName ?? anyEmpty;
    if (target == null) return false;
    _applyToolResult(target, output, isError, images, durationMs);
    return true;
  }

  void _applyToolResult(ChatBlock b, String output, bool isError,
      [List<PiImagePart> images = const <PiImagePart>[], double? durationMs]) {
    b.output = output;
    b.images.addAll(images);
    // pi 1.1.0 的 `tool_execution_end.durationMs`：工具卡徽标显示引擎实测耗时
    // （此前 `.seconds` 从不赋值 ⇒ 终态只能显示 App 实时计时器的值）。
    if (durationMs != null && durationMs >= 0) b.seconds = fmtToolMs(durationMs);
    // 用户本轮按过停止 ⇒ pi 的中止会以 isError 上报，这里统一显示为「已中止」（见 markRunningToolsAborted）。
    _applyToolTerminal(b, isError);
    b.runningTool = false;
  }

  /// 从 content（List 或单块）里抽出全部图片块（ISSUE-085 F5）；非图片内容忽略。
  List<PiImagePart> imageParts(dynamic content) {
    if (content is! List) return const <PiImagePart>[];
    final out = <PiImagePart>[];
    for (final c in content) {
      if (c is Map) {
        final img = PiImagePart.fromContent(c.cast<String, dynamic>());
        if (img != null) out.add(img);
      }
    }
    return out;
  }

  /// 文本化 content。
  ///
  /// ⚠️ **刻意不含图片占位符**（ISSUE-085 决策）：本函数参与用户消息**回显去重**
  /// （`pendingUserEcho` 按文本比对），加 `[图片]` 会让带图消息的回显匹配失败 ⇒ 重复气泡。
  /// 图片走 [ChatBlock.images]，由渲染层显示。
  String contentText(dynamic content) {
    if (content is List) {
      return content
          .whereType<Map<dynamic, dynamic>>()
          .map((c) => (c['text'] as String?) ?? '')
          .join();
    }
    return content?.toString() ?? '';
  }

  ChatBlock _blockAt(int index) {
    final a = _curAssistant!;
    while (a.blocks.length <= index) {
      // 新建块默认走打字机（reveal=0）；历史消息里被 absorbMessage 建的块
      // 才是整段显示（默认 -1）。两者靠构造函数默认值 + 这里覆盖区分。
      a.blocks.add(ChatBlock('text')..reveal = 0);
    }
    return a.blocks[index];
  }

  /// 找出与「引擎回显文本」匹配的待抑制项下标（回显去重，ISSUE-012；[pendingUserEcho] 见下）。
  ///
  /// ① **精确相等**：常规路径。
  /// ② **带附件时的前缀匹配（ISSUE-088）**：pi 会把图片归一化注记
  ///    `[Image: original 2136x3200, displayed at 1335x2000. Multiply coordinates by …]`
  ///    **追加**到用户消息文本之后，于是本地回显（`（附件：图片 x.png，已作为视觉输入）\n\n<prompt>`）
  ///    与引擎回显不再逐字相等 ⇒ 精确比对失配 ⇒ 同一句话在聊天页出现**两条气泡**（2026-10-10 真机实测）。
  ///
  /// 只在「多出来的那段**确为** pi 的 `[Image: …]` 注记」时才认作同一条 ——
  /// 否则会把「先发 hi、紧接着真的又发 hi there」误判成回显而吞掉一条用户消息。
  int _matchPendingEcho(String txt) {
    final exact = pendingUserEcho.indexWhere((r) => r['text'] == txt);
    if (exact >= 0) return exact;
    final imgNote = RegExp(r'^\s*\[Image:[^\]]*\]');
    for (var i = 0; i < pendingUserEcho.length; i++) {
      final pending = pendingUserEcho[i]['text'] ?? '';
      if (pending.isEmpty || txt.length <= pending.length) continue;
      if (!txt.startsWith(pending)) continue;
      if (imgNote.hasMatch(txt.substring(pending.length))) return i;
    }
    return -1;
  }

  /// 处理一条引擎事件，返回页面需要做的 UI 副作用。
  EventOutcome handleEvent(Map<String, dynamic> e) {    final o = EventOutcome();
    final type = e['type'] as String?;
    if (type == 'message_start') {
      // 用户消息回显（ISSUE-012）：本地已加的跳过；steer/followUp 排队的正式吸收
      final m = (e['message'] as Map?)?.cast<String, dynamic>();
      if (m?['role'] == 'assistant') {
        // 实时统计：记下本轮模型调用的起点（用于模型用时与 TTFT）。
        _assistantStartedAt = DateTime.now();
        _firstDeltaAt = null;
      }
      if (m?['role'] == 'user') {
        final txt = contentText(m?['content']);
        final i = _matchPendingEcho(txt);
        if (i >= 0) {
          final mode = pendingUserEcho.removeAt(i)['mode'];
          if (mode == 'local') return o;
        }
        absorbMessage(m);
        o.structural = true;
        o.scroll = true;
      }
      return o;
    }
    if (type == 'message_update') {
      final ev = (e['assistantMessageEvent'] as Map?)?.cast<String, dynamic>();
      if (ev == null) return o;
      _ensureAssistant();
      final idx = (ev['contentIndex'] as num?)?.toInt() ?? 0;
      // 是否需要**当帧立刻**重绘。文本/思考的增量不置位 —— 它们交给 Ticker
      // 逐帧揭示（ISSUE-025），这里 setState 反而会把打字机效果打成一块一块。
      switch (ev['type']) {
        case 'thinking_start':
          final b = _blockAt(idx)..kind = 'thinking';
          if (b.text.isEmpty) b.reveal = 0;
        case 'thinking_delta':
          _blockAt(idx).text += (ev['delta'] ?? '') as String;
        case 'text_start':
          final b = _blockAt(idx)..kind = 'text';
          if (b.text.isEmpty) b.reveal = 0;
        case 'text_delta':
          _blockAt(idx).text += (ev['delta'] ?? '') as String;
          // 实时统计：首个文本增量 = 首 token（TTFT），每条消息只记一次。
          final started = _assistantStartedAt;
          if (started != null && _firstDeltaAt == null) {
            final now = DateTime.now();
            _firstDeltaAt = now;
            usage.addTtft(now.difference(started));
          }
        case 'toolcall_start':
          // 工具卡不参与打字机：参数是 JSON，逐字蹦出来反而难读，整段给
          final b = _blockAt(idx)
            ..kind = 'tool'
            ..id = (ev['id'] ?? '') as String
            ..toolName = (ev['toolName'] ?? '') as String
            ..runningTool = true
            ..reveal = -1;
          b.text = '';
          o.structural = true;
        case 'toolcall_delta':
          _blockAt(idx).args += (ev['delta'] ?? '') as String;
          o.structural = true;
        case 'toolcall_end':
          final tc = (ev['toolCall'] as Map?)?.cast<String, dynamic>();
          _blockAt(idx)
            ..id = (tc?['id'] ?? _blockAt(idx).id) as String
            ..args = const JsonEncoder.withIndent('  ').convert(tc?['arguments'] ?? {})
            ..toolName = (tc?['name'] ?? _blockAt(idx).toolName) as String
            ..reveal = -1;
          o.structural = true;
      }
      o.ticker = true; // 有新内容 → 保证帧驱动在跑
      return o;
    }
    if (type == 'message_end') {
      final m = (e['message'] as Map?)?.cast<String, dynamic>();
      if (m?['role'] == 'assistant') {
        // 实时统计：一条助手消息 = 一次模型调用 ⇒ 计入模型用时。
        final started = _assistantStartedAt;
        if (started != null) {
          usage.addModelDuration(DateTime.now().difference(started));
          _assistantStartedAt = null;
          _firstDeltaAt = null;
        }
        // message_end 为权威终稿：丢弃增量，直接吸收
        // ISSUE-025：先把还没揭示完的字符直接放全 —— 终稿是权威内容，
        // 不能因为动画还没跑完就少显示几个字。
        // A25/L72②：**在飞 / 已中止**的工具体不能被权威重建吞掉。
        // 真机实测（v1.3.4，`bash: sleep 20` 中途点停止）：重建后整张工具卡消失、用户看不到「已中止」。
        // ⚠️ 两点都不能错（各自都被真机打回过一次）：
        //   ① 条件**不能**带 `output.isEmpty`：abort 时引擎先发 `tool_execution_end`（`Operation aborted` + durationMs，
        //      `pi-agent-core/dist/agent-loop.js:429-438`）把卡填成「已中止 + 耗时」，再由 `handleRunFailure`
        //      发 `message_end`（`agent.js:364-377`，content 不含 toolCall）⇒ 要求「无输出」会把卡丢掉；
        //   ② 取块来源必须是**即将被 removeLast 掉的那条消息**（`last`），不能只取 `_curAssistant`：
        //      工具卡常活在**已吸收的普通消息**里（`toolcall_start` 之后先来过一次 `message_end`，`_curAssistant` 已置空），
        //      从 `_curAssistant` 取 ⇒ 搬运为空 ⇒ 卡随消息一起被删。
        final carried = <ChatBlock>[];
        final partial = <ChatBlock>[];
        for (final b in _curAssistant?.blocks ?? const <ChatBlock>[]) {
          if (b.kind == 'tool' && (b.runningTool || b.aborted)) carried.add(b);
          b.reveal = -1;
        }
        _curAssistant = null;
        final last = msgs.isNotEmpty && msgs.last.role == 'assistant' ? msgs.last : null;
        if (last != null) {
          for (final b in last.blocks) {
            if (b.kind == 'tool') {
              if ((b.runningTool || b.aborted) && !carried.contains(b)) carried.add(b);
            } else if ((b.text.isNotEmpty || b.images.isNotEmpty) && !partial.contains(b)) {
              b.reveal = -1;
              partial.add(b);
            }
          }
          msgs.removeLast();
        }
        // ISSUE-022：pi 请求失败时 content 是空数组，错误放在 errorMessage、
        // stopReason=error 里。直接 absorbMessage 会因 blocks 为空而整条丢弃
        // ——用户看到的就是"发出去了、没反应"，这是本 App 最严重的静默失败。
        final err = m?['errorMessage'] as String?;
        final failed = err != null || m?['stopReason'] == 'error';
        // 「半截内容 + 提示」并存（2026-10-20）：中止/断流时 message_end 的 content
        // 就是已产出的部分内容，旧实现整条丢弃 ⇒ 点停止后只剩错误卡。
        // 失败终稿 content 为空时（工具中止后的失败消息），用被移除消息里的正文兜底。
        final beforeAbsorb = msgs.length;
        absorbMessage(m);
        if (failed && msgs.length == beforeAbsorb && partial.isNotEmpty) {
          final msg = ChatMessage('assistant')..blocks.addAll(partial);
          msgs.add(msg);
        }
        // A25/L72②：把「在飞 / 已中止」的工具体补回权威消息之后（同 id/同名已存在则不重复），
        // 否则中止时卡片会整张消失、用户看不到「已中止」。
        if (carried.isNotEmpty) {
          final present = <String>{};
          for (final msg in msgs) {
            for (final b in msg.blocks) {
              if (b.kind != 'tool') continue;
              if (b.id.isNotEmpty) present.add(b.id);
              if (b.toolName.isNotEmpty) present.add(b.toolName);
            }
          }
          final keep = carried
              .where((b) => !present.contains(b.id) && !present.contains(b.toolName))
              .toList();
          if (keep.isNotEmpty) {
            if (msgs.isNotEmpty && msgs.last.role == 'assistant') {
              msgs.last.blocks.addAll(keep);
            } else {
              _ensureAssistant();
              _curAssistant!.blocks.addAll(keep);
            }
          }
        }
        if (failed) {
          final errBlock = ChatBlock('error')..text = friendlyError(err);
          if (msgs.isNotEmpty && msgs.last.role == 'assistant') {
            msgs.last.blocks.add(errBlock);
          } else {
            final msg = ChatMessage('assistant')..blocks.add(errBlock);
            msgs.add(msg);
          }
        }
        _curAssistant = null; // carried 补块可能重建过 _curAssistant（终稿后不得继续追加）
        o.structural = true;
        o.scroll = true;
      }
      return o;
    }
    if (type == 'tool_execution_start') {
      // 实时统计：与 tool_execution_end 配对得出工具调用用时（此前该事件被忽略）。
      final id = (e['toolCallId'] as String?) ?? '';
      final name = (e['toolName'] as String?) ?? '';
      if (id.isNotEmpty) _toolStartedAt[id] = DateTime.now();
      // A25/L72：工具**执行期间**必须有卡片。真机实测（v1.3.2，`bash: sleep 60`）：
      // 该工具所属的 assistant 消息到工具结束才落地 ⇒ 此前整段执行期页面上**没有工具卡**，
      // 用户看不到「哪个工具在跑 + 跑了多久」；且「运行中点停止 ⇒ 卡片显示已中止」这条路径产不出卡。
      if (_ensureRunningToolBlock(id, name)) {
        o.structural = true;
        o.ticker = true;
      }
      return o;
    }
    if (type == 'tool_execution_end') {
      // 工具用时：pi 1.1.0 起 `tool_execution_end` 带 `durationMs`（单调钟实测，
      // `pi-agent-core/dist/types.d.ts:485-491`）⇒ 优先用引擎值；
      // 旧引擎没有该字段 ⇒ 回落到 App 自算的 start→end 差值。
      final tid = (e['toolCallId'] as String?) ?? '';
      final durMs = (e['durationMs'] as num?)?.toDouble();
      final tStarted = _toolStartedAt.remove(tid);
      final toolDur = durMs != null && durMs >= 0
          ? Duration(milliseconds: durMs.round())
          : (tStarted == null ? null : DateTime.now().difference(tStarted));
      if (toolDur != null) usage.addToolDuration(toolDur);
      final result = (e['result'] as Map?)?.cast<String, dynamic>();
      _fillToolResult(
        id: (e['toolCallId'] as String?) ?? '',
        name: (e['toolName'] as String?) ?? '',
        output: contentText(result?['content']),
        isError: (e['isError'] as bool?) ?? false,
        // ISSUE-085（F5）：实时路径同样要带走图片（此前只取文本 ⇒ 图片静默丢失）
        images: imageParts(result?['content']),
        durationMs: durMs,
      );
      o.structural = true;
      return o;
    }
    if (type == 'agent_settled') {
      // pi 1.1.0：`agent_settled` 带 `aborted` 权威字段（`dist/core/agent-session.d.ts:53-55`）。
      // 旧引擎（1.0.4）没有该字段 ⇒ 缺省 false，行为与改动前一致。
      final aborted = (e['aborted'] as bool?) ?? false;
      if (aborted) {
        _userAborted = true; // 引擎确认本轮中止 ⇒ 晚到的 tool_execution_end 也按「已中止」渲染
        _markRunningToolsAborted(); // 兜底：非客户端停止路径下仍标记为运行中的工具
      } else {
        _userAborted = false; // 正常结束 ⇒ 「用户中止」覆盖只在本轮内有效
      }
      o.streamEnded = true;
      return o;
    }
    if (type == 'agent_start') {
      o.streamStarted = true;
      o.ticker = true;
      _userAborted = false; // 新的一轮开始 ⇒ 清掉上一轮的中止标记
      return o;
    }
    return o;
  }

  void _ensureAssistant() {
    if (_curAssistant == null) {
      _curAssistant = ChatMessage('assistant');
      msgs.add(_curAssistant!);
    }
  }

  /// A25/L72：确保「运行中的工具卡」存在；返回是否**新建**（供 UI 判结构性刷新）。
  ///
  /// 幂等：同 id（或同名的尚无输出卡）已存在就复用 ⇒ 不与 `toolcall_start`、`message_end`
  /// 两条既有建块路径叠出两张卡。已有输出/错误/中止的卡**不复活**。
  bool _ensureRunningToolBlock(String id, String name) {
    for (final m in msgs.reversed) {
      for (final b in m.blocks.reversed) {
        if (b.kind != 'tool') continue;
        final same = id.isNotEmpty ? b.id == id : (name.isNotEmpty && b.toolName == name);
        if (!same) continue;
        if (b.output.isEmpty && b.images.isEmpty && !b.isError && !b.aborted) {
          b.runningTool = true;
        }
        return false;
      }
    }
    _ensureAssistant();
    _curAssistant!.blocks
        .add(ChatBlock('tool')
          ..id = id
          ..toolName = name
          ..runningTool = true
          ..reveal = -1);
    return true;
  }
}
