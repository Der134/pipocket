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

/// 一条渲染块（与 pi 的 content 块一一对应）
class ChatBlock {
  String kind; // text | thinking | tool | error
  String text = '';
  String toolName = '';
  String args = '';
  String output = '';
  String? seconds;
  bool runningTool = false;
  bool isError = false;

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
  String action;
  if (r.contains('401') || r.contains('403') ||
      r.contains('invalid_authentication') || r.contains('API Key') ||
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
  } else if (r.contains('timeout') || r.contains('ETIMEDOUT') ||
      r.contains('ECONNREFUSED') || r.contains('ENOTFOUND')) {
    action = '网络不可达或超时 → 检查网络；若用了自定义 Base URL，确认其可访问。';
  } else {
    action = '请求失败。';
  }
  return '$action\n\n原始错误：$r';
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

  /// 全量重建前调用（会话切换 / 引擎重启后的 get_entries）。
  void reset() {
    msgs.clear();
    _curAssistant = null;
  }

  /// 把一条 pi message（get_entries 或 message_end）转换为渲染消息
  void absorbMessage(Map<String, dynamic>? m) {
    if (m == null) return;
    final role = m['role'] as String? ?? '';
    final content = m['content'];
    final msg = ChatMessage(role == 'user' ? 'user' : 'assistant');
    if (role == 'toolResult') {
      final b = ChatBlock('tool')
        ..toolName = (m['toolName'] as String?) ?? 'tool'
        ..isError = (m['isError'] as bool?) ?? false
        ..output = contentText(content);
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
            msg.blocks.add(ChatBlock('tool')
              ..toolName = (cm['name'] as String?) ?? ''
              ..args = const JsonEncoder.withIndent('  ').convert(cm['arguments'] ?? {}));
        }
      }
    }
    if (msg.blocks.isNotEmpty) msgs.add(msg);
  }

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

  /// 处理一条引擎事件，返回页面需要做的 UI 副作用。
  EventOutcome handleEvent(Map<String, dynamic> e) {
    final o = EventOutcome();
    final type = e['type'] as String?;
    if (type == 'message_start') {
      // 用户消息回显（ISSUE-012）：本地已加的跳过；steer/followUp 排队的正式吸收
      final m = (e['message'] as Map?)?.cast<String, dynamic>();
      if (m?['role'] == 'user') {
        final txt = contentText(m?['content']);
        final i = pendingUserEcho.indexWhere((r) => r['text'] == txt);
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
        case 'toolcall_start':
          // 工具卡不参与打字机：参数是 JSON，逐字蹦出来反而难读，整段给
          final b = _blockAt(idx)
            ..kind = 'tool'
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
        // message_end 为权威终稿：丢弃增量，直接吸收
        // ISSUE-025：先把还没揭示完的字符直接放全 —— 终稿是权威内容，
        // 不能因为动画还没跑完就少显示几个字。
        for (final b in _curAssistant?.blocks ?? const <ChatBlock>[]) {
          b.reveal = -1;
        }
        _curAssistant = null;
        final last = msgs.isNotEmpty && msgs.last.role == 'assistant' ? msgs.last : null;
        if (last != null) msgs.removeLast();
        // ISSUE-022：pi 请求失败时 content 是空数组，错误放在 errorMessage、
        // stopReason=error 里。直接 absorbMessage 会因 blocks 为空而整条丢弃
        // ——用户看到的就是"发出去了、没反应"，这是本 App 最严重的静默失败。
        final err = m?['errorMessage'] as String?;
        final failed = err != null || m?['stopReason'] == 'error';
        if (failed) {
          final msg = ChatMessage('assistant');
          msg.blocks.add(ChatBlock('error')..text = friendlyError(err));
          msgs.add(msg);
        } else {
          absorbMessage(m);
        }
        o.structural = true;
        o.scroll = true;
      }
      return o;
    }
    if (type == 'tool_execution_end') {
      for (final msg in msgs.reversed) {
        for (final b in msg.blocks) {
          if (b.kind == 'tool' && b.toolName.isNotEmpty && b.output.isEmpty && b.runningTool) {
            b.runningTool = false;
            b.output = contentText((e['result'] as Map?)?['content']);
            b.isError = (e['isError'] as bool?) ?? false;
          }
        }
      }
      o.structural = true;
      return o;
    }
    if (type == 'agent_settled') {
      o.streamEnded = true;
      return o;
    }
    if (type == 'agent_start') {
      o.streamStarted = true;
      o.ticker = true;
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
}
