/// P3 聊天页（ISSUE-019 接线）：由引擎事件流驱动，流式组装思考/正文/工具卡。
/// 事件语义依据 docs/rpc-probe.md 实测：message_update 的 delta 覆盖式组装，
/// message_end 为权威终稿；agent_settled 表示一轮结束并刷新统计。
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;

import 'dir_picker.dart';
import 'engine_service.dart';
import 'local_commands.dart';
import 'session_manager.dart';
import 'settings_manager.dart';
import 'theme.dart';
import 'widgets.dart';
import 'workspace_manager.dart';

/// 一条渲染块（与 pi 的 content 块一一对应）
class _Blk {
  String kind; // text | thinking | tool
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
  /// 一批可能几十上百字符。直接渲染就是"一大块突然出现 + 整屏跳一下"，
  /// 观感就是用户说的"每行字快速上跳看不清"。把"已收到"和"已显示"分开，
  /// 显示进度由动画帧控制，才能是连续的打字机效果。
  int reveal = -1;

  _Blk(this.kind);

  /// 实际渲染用的文本。
  String get visible =>
      reveal < 0 || reveal >= text.length ? text : text.substring(0, reveal);
}

class _Msg {
  final String role; // user | assistant | system（system = App 本地命令回显）
  final List<_Blk> blocks = [];
  _Msg(this.role);
}

/// 本地命令回显（ISSUE-029 阶段 2）。故意做得比用户/助手消息弱：
/// 居中小字 + 淡背景 —— 它是 App 的提示，不是对话内容。
class _SystemNote extends StatelessWidget {
  const _SystemNote({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        constraints: const BoxConstraints(maxWidth: 560),
        decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(10),
        ),
        child: SelectableText(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, height: 1.6, color: p.onSurfaceDim),
        ),
      ),
    );
  }
}

/// 错误卡（ISSUE-022）：pi 的请求失败原本被静默丢弃，这里明确渲染出来。
class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.danger.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.danger.withValues(alpha: .45)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.error_outline, size: 18, color: p.danger),
        const SizedBox(width: 9),
        Expanded(
          child: SelectableText(text,
              style: TextStyle(fontSize: 13.5, height: 1.65, color: p.onSurface)),
        ),
      ]),
    );
  }
}
class ChatPage extends StatefulWidget {
  const ChatPage({super.key});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage>
    with SingleTickerProviderStateMixin {
  final _svc = EngineService.instance;
  final _sess = SessionManager.instance;
  final _input = TextEditingController();
  final _listCtrl = ScrollController();
  StreamSubscription<Map<String, dynamic>>? _sub;

  final List<_Msg> _msgs = [];

  /// 本地命令回显（ISSUE-029 阶段 2）。**独立于 [_msgs]**：
  /// `_msgs` 只装引擎来的消息（会被 `_refreshState` 整体重建），
  /// 这两者在渲染时拼接（见 [build] 里的 `items`）。
  ///
  /// 为什么不把 note 直接塞进 `_msgs` 就完事：`_refreshState` 会 `clear()` 再重建，
  /// 刚看到的"已进入工作区 X"会被刷没。而如果只在 `_refreshState` 里补回，
  /// 又会出现"引擎没跑、没走 refresh 路径时提示根本不显示"的反例 —— 真机上各踩过一次。
  /// 分开存、渲染时拼，两个问题一起消失。上限 [_noticesMax] 条，避免无限增长。
  final List<_Msg> _notices = [];
  static const _noticesMax = 12;

  /// 渲染用的消息序列 = 引擎消息 + 本地命令回显。
  List<_Msg> get _items => [..._msgs, ..._notices];

  /// `/` 命令模式的补全提示（可发现性：不提示用户不会知道有这些命令）。
  String _cmdQuery = '';
  /// 是否处于 `/` 命令态。
  ///
  /// 为什么不用 `_cmdQuery.isNotEmpty` 一个变量判断：用户从空串打到 `/` 时，
  /// query 前后都是空串 —— 靠它比较会**认为界面没变化而不重建**，
  /// 补全条就永远不出现（真机上实测踩到）。
  bool _cmdMode = false;
  bool _streaming = false;
  String _modelId = '…';
  String _thinking = '…';
  List<Map<String, dynamic>> _models = const [];
  String _stats = '';
  String _sessionId = '';
  _Msg? _curAssistant;

  // ── ISSUE-025：打字机渲染 + 平滑跟随滚动 ───────────────────────────────
  //
  // 原来的做法是每个 pi 事件里 `setState` + `jumpTo(maxScrollExtent)`：
  // delta 是成批到的，于是"一批文字突然出现 + 整屏瞬间跳"交替发生，
  // 看起来就是每行字往上蹦、根本来不及读。
  //
  // 现在把 UI 更新从"事件驱动"改成"帧驱动"：事件只负责把内容塞进缓冲区，
  // 一个 Ticker 每帧做两件事 —— 揭示几个字符 + 把滚动位置往底部推一小步。
  // 于是文字是连续打出来的、滚动是平滑下滑的。

  /// 逐帧驱动揭示与滚动；只在有活干时运行（见 [_maybeStopTicker]）。
  Ticker? _ticker;

  /// 是否自动跟随到底部。用户手动往上翻会自动置 false，翻回底部恢复。
  bool _follow = true;

  static const _followSlack = 80.0; // 离底部多少像素内仍算"在底部"

  /// ISSUE-022：pi 在无有效凭证时会把 model.id 报成 'unknown'。
  /// 直接甩 'unknown' 给用户等于没信息，这里换成可读的 chip 文案。
  /// 保留 _modelId 原值，供模型选择列表比对 check 标记。
  bool _modelUnknown = false;
  String _modelFallback = '';

  String get _modelChipLabel {
    if (!_modelUnknown) return '$_modelId ▾';
    if (_modelFallback.isNotEmpty) return '$_modelFallback（未生效）▾';
    return '未配置模型 ▾';
  }

  /// 用户消息回显抑制（ISSUE-012）：本地已渲染的消息在 message_start 回显时跳过；
  /// 流式中 steer/followUp 排队的消息则在回显时正式吸收进列表。
  final List<Map<String, String>> _pendingUserEcho = [];

  @override
  void initState() {
    super.initState();
    _sub = _svc.events.listen(_onEvent);
    _sess.sessionChanged.addListener(_onSessionChanged);
    _svc.status.addListener(_onEngineRunningChanged);
    _input.addListener(_onInputChanged); // ISSUE-029：/ 命令补全提示
    if (_svc.isRunning) _refreshState();
  }

  void _onSessionChanged() {
    if (_svc.isRunning) _refreshState();
  }

  /// ISSUE-024：引擎启停会改变「哪些供应商的模型可用」（凭证在启动时读入），
  /// 所以引擎一变就作废模型列表缓存，避免换完供应商重启后列表还是旧的。
  void _onEngineRunningChanged() {
    if (!mounted) return;
    setState(() => _models = const []);
    if (_svc.isRunning) _refreshState();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _sess.sessionChanged.removeListener(_onSessionChanged);
    _svc.status.removeListener(_onEngineRunningChanged);
    _input.removeListener(_onInputChanged);
    _sub?.cancel();
    _input.dispose();
    _listCtrl.dispose();
    super.dispose();
  }

  // ── ISSUE-025：帧驱动引擎 ──────────────────────────────────────────────

  void _startTicker() {
    _ticker ??= createTicker(_onTick);
    if (!_ticker!.isActive) _ticker!.start();
  }

  /// 每帧做两件事：推进打字机揭示进度、平滑跟随到底部。
  void _onTick(Duration _) {
    var revealed = false;
    final a = _curAssistant;
    if (a != null) {
      for (final b in a.blocks) {
        // 工具卡/已定稿的块不参与揭示
        if (b.kind == 'tool' || b.reveal < 0) continue;
        final target = b.text.length;
        if (b.reveal >= target) continue;
        b.reveal = (b.reveal + _revealStep(target - b.reveal)).clamp(0, target);
        revealed = true;
      }
    }
    if (revealed && mounted) setState(() {});

    final scrolled = _followScroll();
    if (!revealed && !scrolled && !_streaming) _ticker?.stop();
  }

  /// 每帧揭示多少字符（ISSUE-025）。
  ///
  /// 两条约束决定这个公式：
  /// 1. **不能跳**：单帧推进要小到肉眼看不出"块"。下限 6 字符/帧（≈360 字符/秒）
  ///    是"快速打印"的手感，再大人眼就会看到成块出现。
  /// 2. **不能落后**：积压按 1/6 比例吃掉，所以追平耗时是 backlog 的**对数级**——
  ///    实测 500 字符积压约 24 帧（0.4s）、10 万字符约 53 帧（0.9s）。
  ///    也就是说无论网络一次性塞进来多少字，界面落后都不会超过 1 秒。
  ///
  /// 积压 ≤6 时当帧放完：少量积压加任何延迟都只会让"模型打字"变慢，
  /// 没有任何观感收益。
  ///
  /// 节奏性质由 `_scratch/verify-reveal.dart` 断言（纯 dart，可回归）。
  static int _revealStep(int backlog) {
    if (backlog <= 6) return backlog;
    final s = backlog ~/ 6;
    return s < 6 ? 6 : s;
  }

  /// 返回是否真正滚动了（用于判断能否停表）。
  bool _followScroll() {
    if (!_follow || !_listCtrl.hasClients) return false;
    final pos = _listCtrl.position;
    final delta = pos.maxScrollExtent - pos.pixels;
    if (delta.abs() < 0.5) return false;
    // 每帧只走 28%：视觉上是平滑下滑，而不是瞬移
    _listCtrl.jumpTo(pos.pixels + delta * 0.28);
    return true;
  }

  /// 用户手动滚动 → 决定是否继续自动跟随。
  ///
  /// 判据用 `dragDetails != null` 区分"用户拖的"和"我们 jumpTo 的"，
  /// 否则自动滚动会把自己判成用户操作、把跟随关掉。
  bool _onScrollNotification(ScrollNotification n) {
    final userDriven =
        (n is ScrollUpdateNotification && n.dragDetails != null) ||
            n is ScrollEndNotification;
    if (!userDriven) return false;
    final pos = n.metrics;
    final near = (pos.maxScrollExtent - pos.pixels) < _followSlack;
    if (near != _follow && mounted) {
      setState(() => _follow = near);
    } else {
      _follow = near;
    }
    if (_follow) _startTicker();
    return false;
  }

  Future<void> _refreshState() async {
    try {
      final st = await _svc.rpc({'type': 'get_state'}, timeout: const Duration(seconds: 8));
      final data = st['data'] as Map<String, dynamic>? ?? {};
      final rawModel = (data['model']?['id'] ?? '—') as String;
      final isUnknown = rawModel.isEmpty || rawModel == 'unknown' || rawModel == '—';
      setState(() {
        _modelId = rawModel;
        _modelUnknown = isUnknown;
        _thinking = (data['thinkingLevel'] ?? '—') as String;
        _sessionId = (data['sessionId'] ?? '') as String;
        // ISSUE-024：模型列表必须随引擎重启失效。可用模型由「当前已配凭证的
        // 供应商」决定，用户在引擎页新增/更换供应商并重启引擎后，旧缓存会让
        // 新供应商的模型根本不出现在列表里 —— 看起来就像「录了 key 没用」。
        // 这里每次状态刷新都作废缓存，由 _pickModel 按需重取。
        _models = const [];
      });
      // ISSUE-022：unknown 时回读 settings.json 期望的模型，让用户知道
      // "本该用什么"而不是只看到 unknown。不阻塞主流程。
      if (isUnknown) {
        try {
          final s = await SettingsManager.instance.readSettings();
          final prov = s['defaultProvider'] as String?;
          final model = s['defaultModel'] as String?;
          final label = (model == null || model.isEmpty)
              ? ''
              : (prov == null || prov.isEmpty ? model : '$prov/$model');
          if (mounted) setState(() => _modelFallback = label);
        } catch (_) {}
      } else if (_modelFallback.isNotEmpty) {
        if (mounted) setState(() => _modelFallback = '');
      }
      final hist = await _svc.rpc({'type': 'get_entries'}, timeout: const Duration(seconds: 15));
      final entries = (hist['data']?['entries'] as List?) ?? const [];
      _msgs.clear();
      for (final e in entries) {
        if (e is Map && e['type'] == 'message') _absorbMessage((e['message'] as Map?)?.cast<String, dynamic>());
      }
      await _refreshStats();
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _refreshStats() async {
    try {
      final s = await _svc.rpc({'type': 'get_session_stats'});
      final d = s['data'] as Map<String, dynamic>? ?? {};
      final cu = d['contextUsage'] as Map<String, dynamic>?;
      // 实测修正（ISSUE-018 复测）：percent 已是百分数单位（如 0.15 = 0.15%），勿再 ×100
      final pct = cu == null ? null : (cu['percent'] as num?)?.toDouble();
      setState(() => _stats = [
            if (pct != null) '上下文 ${pct.toStringAsFixed(2)}%',
            if (d['cost'] != null) '本会话 \$${(d['cost'] as num).toStringAsFixed(4)}',
            if (d['totalMessages'] != null) '${d['totalMessages']} 条',
          ].join(' · '));
    } catch (_) {}
  }

  /// 把一条 pi message（get_entries 或 message_end）转换为渲染消息
  void _absorbMessage(Map<String, dynamic>? m) {
    if (m == null) return;
    final role = m['role'] as String? ?? '';
    final content = m['content'];
    final msg = _Msg(role == 'user' ? 'user' : 'assistant');
    if (role == 'toolResult') {
      final b = _Blk('tool')
        ..toolName = (m['toolName'] as String?) ?? 'tool'
        ..isError = (m['isError'] as bool?) ?? false
        ..output = _contentText(content);
      msg.blocks.add(b);
    } else if (content is String) {
      msg.blocks.add(_Blk('text')..text = content);
    } else if (content is List) {
      for (final c in content) {
        final cm = (c as Map).cast<String, dynamic>();
        switch (cm['type']) {
          case 'text':
            msg.blocks.add(_Blk('text')..text = cm['text'] ?? '');
          case 'thinking':
            msg.blocks.add(_Blk('thinking')..text = cm['thinking'] ?? '');
          case 'toolCall':
            msg.blocks.add(_Blk('tool')
              ..toolName = cm['name'] ?? ''
              ..args = const JsonEncoder.withIndent('  ').convert(cm['arguments'] ?? {}));
        }
      }
    }
    if (msg.blocks.isNotEmpty) _msgs.add(msg);
  }

  String _contentText(dynamic content) {
    if (content is List) {
      return content.whereType<Map>().map((c) => c['text'] ?? '').join();
    }
    return content?.toString() ?? '';
  }

  void _onEvent(Map<String, dynamic> e) {
    final type = e['type'] as String?;
    if (type == 'message_start') {
      // 用户消息回显（ISSUE-012）：本地已加的跳过；steer/followUp 排队的正式吸收
      final m = (e['message'] as Map?)?.cast<String, dynamic>();
      if (m?['role'] == 'user') {
        final txt = _contentText(m?['content']);
        final i = _pendingUserEcho.indexWhere((r) => r['text'] == txt);
        if (i >= 0) {
          final mode = _pendingUserEcho.removeAt(i)['mode'];
          if (mode == 'local') return;
        }
        _absorbMessage(m);
        if (mounted) setState(() {});
        _scrollDown();
      }
      return;
    }
    if (type == 'message_update') {
      final ev = (e['assistantMessageEvent'] as Map?)?.cast<String, dynamic>();
      if (ev == null) return;
      _ensureAssistant();
      final idx = (ev['contentIndex'] as num?)?.toInt() ?? 0;
      // 是否需要**当帧立刻**重绘。文本/思考的增量不置位 —— 它们交给 Ticker
      // 逐帧揭示（ISSUE-025），这里 setState 反而会把打字机效果打成一块一块。
      var structural = false;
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
          structural = true;
        case 'toolcall_delta':
          _blockAt(idx).args += (ev['delta'] ?? '') as String;
          structural = true;
        case 'toolcall_end':
          final tc = (ev['toolCall'] as Map?)?.cast<String, dynamic>();
          _blockAt(idx)
            ..args = const JsonEncoder.withIndent('  ').convert(tc?['arguments'] ?? {})
            ..toolName = (tc?['name'] ?? _blockAt(idx).toolName) as String
            ..reveal = -1;
          structural = true;
      }
      _startTicker(); // 有新内容 → 保证帧驱动在跑
      if (structural && mounted) setState(() {});
    } else if (type == 'message_end') {
      final m = (e['message'] as Map?)?.cast<String, dynamic>();
      if (m?['role'] == 'assistant') {
        // message_end 为权威终稿：丢弃增量，直接吸收
        // ISSUE-025：先把还没揭示完的字符直接放全 —— 终稿是权威内容，
        // 不能因为动画还没跑完就少显示几个字。
        for (final b in _curAssistant?.blocks ?? const <_Blk>[]) {
          b.reveal = -1;
        }
        _curAssistant = null;
        final last = _msgs.isNotEmpty && _msgs.last.role == 'assistant' ? _msgs.last : null;
        if (last != null) _msgs.removeLast();
        // ISSUE-022：pi 请求失败时 content 是空数组，错误放在 errorMessage、
        // stopReason=error 里。直接 _absorbMessage 会因 blocks 为空而整条丢弃
        // ——用户看到的就是"发出去了、没反应"，这是本 App 最严重的静默失败。
        final err = m?['errorMessage'] as String?;
        final failed = err != null || m?['stopReason'] == 'error';
        if (failed) {
          final msg = _Msg('assistant');
          msg.blocks.add(_Blk('error')..text = _friendlyError(err));
          _msgs.add(msg);
        } else {
          _absorbMessage(m);
        }
        if (mounted) setState(() {});
        _scrollDown();
      }
    } else if (type == 'tool_execution_end') {
      for (final msg in _msgs.reversed) {
        for (final b in msg.blocks) {
          if (b.kind == 'tool' && b.toolName.isNotEmpty && b.output.isEmpty && b.runningTool) {
            b.runningTool = false;
            b.output = _contentText((e['result'] as Map?)?['content']);
            b.isError = (e['isError'] as bool?) ?? false;
          }
        }
      }
      if (mounted) setState(() {});
    } else if (type == 'agent_settled') {
      setState(() => _streaming = false);
      _refreshStats();
    } else if (type == 'agent_start') {
      setState(() => _streaming = true);
      _startTicker();
    }
  }

  /// 把 pi 的原始报错翻译成"下一步该做什么"，原始文本附在后面不吞掉。
  ///
  /// 为什么必须翻译：pi 返回的是裸 HTTP 错误（401/402/429…），直接甩给用户
  /// 等于没信息；而这类错误的处理动作是固定的，可以明确指引。
  /// 原始错误一律保留在末尾——它是排查依据，不能只留友好文案。
  String _friendlyError(String? raw) {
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

  void _ensureAssistant() {
    if (_curAssistant == null) {
      _curAssistant = _Msg('assistant');
      _msgs.add(_curAssistant!);
    }
  }

  _Blk _blockAt(int index) {
    final a = _curAssistant!;
    while (a.blocks.length <= index) {
      // 新建块默认走打字机（reveal=0）；历史消息里被 _absorbMessage 建的块
      // 才是整段显示（默认 -1）。两者靠构造函数默认值 + 这里覆盖区分。
      a.blocks.add(_Blk('text')..reveal = 0);
    }
    return a.blocks[index];
  }


  /// 模型选择：数据源 get_available_models，选择后 set_model 即时生效
  Future<void> _pickModel() async {
    if (!_svc.isRunning) return;
    List<Map<String, dynamic>> models = _models;
    if (models.isEmpty) {
      try {
        final r = await _svc.rpc({'type': 'get_available_models'});
        models = ((r['data']?['models'] as List?) ?? const [])
            .whereType<Map>()
            .map((m) => m.cast<String, dynamic>())
            .toList();
        _models = models;
      } catch (_) {}
    }
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          const Padding(padding: EdgeInsets.all(12), child: Text('选择模型')),
          // ISSUE-022：无有效凭证时 pi 不给可用模型列表，这里要说明白原因
          if (models.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Text(
                _modelUnknown
                    ? 'pi 未返回可用模型——通常是因为还没有有效凭证。\n'
                      '请到「引擎」页录入 API Key，然后停止并重新启动引擎。'
                    : '没有取到模型列表，请确认引擎正在运行。',
                style: TextStyle(fontSize: 12.5, height: 1.7, color: PaletteScope.of(ctx).onSurfaceDim),
              ),
            ),
          for (final m in models)
            ListTile(
              dense: true,
              title: Text('${m['provider']}/${m['id']}', style: const TextStyle(fontSize: 13.5)),
              subtitle: m['name'] == null ? null : Text('${m['name']}', style: const TextStyle(fontSize: 11.5)),
              trailing: m['id'] == _modelId ? const Icon(Icons.check, size: 18) : null,
              onTap: () async {
                Navigator.pop(ctx);
                try {
                  await _svc.rpc({'type': 'set_model', 'provider': m['provider'], 'modelId': m['id']});
                  final st = await _svc.rpc({'type': 'get_state'}, timeout: const Duration(seconds: 8));
                  final data = st['data'] as Map<String, dynamic>? ?? {};
                  if (mounted) {
                    setState(() {
                      _modelId = (data['model']?['id'] ?? _modelId) as String;
                      _thinking = (data['thinkingLevel'] ?? _thinking) as String;
                    });
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('切换失败: $e')));
                  }
                }
              },
            ),
        ]),
      ),
    );
  }

  /// 思考档位选择：数据源 get_available_thinking_levels（受模型 thinkingLevelMap 限制）
  Future<void> _pickThinking() async {
    if (!_svc.isRunning) return;
    List<String> levels = const ['off'];
    try {
      final r = await _svc.rpc({'type': 'get_available_thinking_levels'});
      levels = ((r['data']?['levels'] as List?) ?? const ['off']).map((e) => e.toString()).toList();
    } catch (_) {}
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(padding: EdgeInsets.all(12), child: Text('思考档位（仅当前模型支持的档位）')),
          for (final lv in levels)
            ListTile(
              dense: true,
              title: Text(lv),
              trailing: lv == _thinking ? const Icon(Icons.check, size: 18) : null,
              onTap: () async {
                Navigator.pop(ctx);
                try {
                  await _svc.rpc({'type': 'set_thinking_level', 'level': lv});
                  if (mounted) setState(() => _thinking = lv);
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('设置失败: $e')));
                  }
                }
              },
            ),
        ]),
      ),
    );
  }

  /// debug 自检：程序化发送英文提示，验证 bash 工具链（绕过 adb 输入法乱码问题）
  Future<void> _selfTest() async {
    const text = 'Use your bash tool to run: echo hello-pocket-99 then report its output.';
    setState(() {
      final m = _Msg('user')..blocks.add(_Blk('text')..text = text);
      _msgs.add(m);
      _streaming = true;
    });
    _scrollDown();
    try {
      await _svc.rpc({'type': 'prompt', 'message': text});
    } catch (e) {
      if (mounted) setState(() => _streaming = false);
    }
  }

  // ── ISSUE-029 阶段 2：本地命令（零模型调用）──────────────────────────
  //
  // 约定见 local_commands.dart：`/` 开头的输入**永不发给模型**。
  // 这是"命令不花钱"的实现保证 —— 不是"省钱"，是根本没有这条代码路径。

  /// 往对话流末尾插一条本地提示（不参与 `_refreshState` 清理）。
  void _note(String text) {
    _notices.add(_Msg('system')..blocks.add(_Blk('text')..text = text));
    while (_notices.length > _noticesMax) {
      _notices.removeAt(0);
    }
    if (mounted) setState(() {});
    _scrollDown();
  }

  /// 处理本地命令。返回 true 表示已接管（调用方**必须直接 return**，不要走 RPC）。
  Future<bool> _handleLocalCommand(ParsedCommand cmd) async {
    switch (cmd.name) {
      case 'help':
        _note(helpText());
        return true;

      case 'pwd':
        final cur = await WorkspaceManager.instance.currentPath() ??
            await WorkspaceManager.instance.defaultPath();
        _note('当前工作区：$cur\n'
            '（引擎${_svc.isRunning ? '正在运行' : '未运行'}；'
            '会话按目录分组保存，工具的相对路径也以它为准。）');
        return true;

      case 'ws':
        final list = await WorkspaceManager.instance.recentPaths();
        if (list.isEmpty) {
          _note('还没有用过其他工作区。用 `/cd <目录>` 或 `/cd` 选一个。');
        } else {
          _note('最近的工作区：\n${list.map((e) => '  • $e').join('\n')}\n\n'
              '用 `/cd <上面的某个目录>` 进去。');
        }
        return true;

      case 'cd':
        return _cmdCd(cmd.arg);

      case '':
        _note('单独一个 `/` 想做什么？下面是可用的本地命令：\n\n${helpText()}');
        return true;

      default:
        // 关键：未知命令**不发模型**。发了既没效果又花钱，是最坏的一种"静默失败"。
        final near = commandsMatching(cmd.name);
        _note('未知命令 `/${cmd.name}`。\n'
            '${near.isEmpty ? '' : '你是不是想用：${near.map((c) => '/${c.name}').join('、')}？\n'}'
            '\n${helpText()}');
        return true;
    }
  }

  Future<bool> _cmdCd(String arg) async {
    // 流式输出中不能切：switch_session 会把 engine 的 runtime 整个换掉，
    // 正在流的那一轮就断了。宁可拒绝并说明，也不要让用户看到半截回答。
    if (_streaming) {
      _note('引擎正在输出，暂时不能切换工作区。\n'
          '先点停止（或等这一轮结束）再 `/cd`。');
      return true;
    }
    final ws = WorkspaceManager.instance;
    String target;
    if (arg.isEmpty) {
      // 无参数 → 打开目录选择器（GUI 与命令共用一个入口）
      final cur = await ws.currentPath() ?? await ws.defaultPath();
      if (!mounted) return true;
      final picked = await pickDirectory(context, initial: cur);
      if (picked == null) {
        _note('已取消，工作区未改变。');
        return true;
      }
      target = picked;
    } else {
      final cur = await ws.currentPath() ?? await ws.defaultPath();
      target = resolveToAbsolute(arg, cur);
    }

    _note('正在进入工作区：$target');
    final r = await _sess.enterWorkspace(target);
    // 成功时 enterWorkspace 会触发 sessionChanged → 本页 _refreshState 重建消息列表
    _note(r.ok
        ? '✔ ${r.message}\n当前工作区：$target'
        : '✘ 没能进入该工作区：${r.message}');
    return true;
  }

  /// 输入框内容变化：只维护 `/` 命令补全提示，避免每键都重建整页。
  void _onInputChanged() {
    final raw = _input.text;
    final inCmd = raw.startsWith('/') && !raw.contains(' ');
    final q = inCmd ? raw.substring(1).toLowerCase() : '';
    if (inCmd != _cmdMode || q != _cmdQuery) {
      if (mounted) {
        setState(() {
          _cmdMode = inCmd;
          _cmdQuery = q;
        });
      }
    }
  }

  Future<void> _send() async {
    final rawInput = _input.text;
    final text = rawInput.trim();
    if (text.isEmpty) return;

    // ISSUE-029 阶段 2：`/` 开头 = 跟 App 说话，不是跟模型说话 → 本地处理，
    // **绝不落到下面的 rpc(prompt)**。留一个转义：行首多一个空格则当普通文本发。
    if (text.startsWith('/') && !rawInput.startsWith(' ') && !rawInput.startsWith('\t')) {
      final cmd = parseLocalCommand(text);
      if (cmd != null) {
        _input.clear();
        await _handleLocalCommand(cmd);
        return; // ← 零 token
      }
    }

    if (!_svc.isRunning) return;
    if (_streaming) {
      await _sendDuringStream(text);
      return;
    }
    _input.clear();
    _pendingUserEcho.add({'text': text, 'mode': 'local'});
    setState(() {
      final m = _Msg('user')..blocks.add(_Blk('text')..text = text);
      _msgs.add(m);
      _streaming = true;
    });
    _scrollDown();
    try {
      await _svc.rpc({'type': 'prompt', 'message': text});
    } catch (e) {
      setState(() => _streaming = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('发送失败: $e')));
      }
    }
  }

  /// 流式中发送（ISSUE-012 / PRD §2 发送模式询问）：
  /// steer = 当前工具调用结束后、下一次 LLM 调用前介入；
  /// followUp = 本轮完全结束后排队发送。pi 要求流式中 prompt 必须带 streamingBehavior。
  Future<void> _sendDuringStream(String text) async {
    final mode = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
              padding: EdgeInsets.all(12),
              child: Text('引擎正在输出，这条消息怎么发？')),
          ListTile(
            leading: const Icon(Icons.bolt_outlined),
            title: const Text('steer · 尽快介入', style: TextStyle(fontSize: 14.5)),
            subtitle: const Text('当前工具调用结束后、下一次模型调用前投递',
                style: TextStyle(fontSize: 12)),
            onTap: () => Navigator.pop(ctx, 'steer'),
          ),
          ListTile(
            leading: const Icon(Icons.queue_outlined),
            title: const Text('followUp · 排队等完', style: TextStyle(fontSize: 14.5)),
            subtitle: const Text('本轮完全结束后再发送', style: TextStyle(fontSize: 12)),
            onTap: () => Navigator.pop(ctx, 'followUp'),
          ),
        ]),
      ),
    );
    if (mode == null) return;
    _input.clear();
    _pendingUserEcho.add({'text': text, 'mode': 'absorb'});
    try {
      await _svc.rpc(
          {'type': 'prompt', 'message': text, 'streamingBehavior': mode});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(mode == 'steer' ? '已排队（steer，尽快介入）' : '已排队（followUp，等本轮完成）')));
      }
    } catch (e) {
      _pendingUserEcho.removeWhere((r) => r['text'] == text);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('发送失败: $e')));
      }
    }
  }

  Future<void> _stop() async {
    try {
      await _svc.rpc({'type': 'abort'});
    } catch (_) {}
  }

  // ---------- 会话操作（ISSUE-012：聊天页菜单 + 长按分叉） ----------

  void _toast(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  /// 聊天页右上角菜单：重命名 / 克隆 / 导出 HTML / 立即压缩
  Future<void> _onMenu(String action) async {
    if (!_svc.isRunning) {
      _toast('请先启动引擎');
      return;
    }
    switch (action) {
      case 'rename':
        final ctrl = TextEditingController();
        final name = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('重命名当前会话', style: TextStyle(fontSize: 16)),
            content: TextField(controller: ctrl, autofocus: true, maxLength: 40),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('取消')),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                  child: const Text('保存')),
            ],
          ),
        );
        if (name == null || name.isEmpty) return;
        try {
          await _sess.renameCurrent(name);
          _toast('已重命名');
        } catch (e) {
          _toast('失败: $e');
        }
      case 'clone':
        try {
          await _sess.cloneSession();
          _toast('已克隆为新会话');
        } catch (e) {
          _toast('失败: $e');
        }
      case 'export':
        try {
          if (_sessionId.isEmpty) {
            _toast('当前会话还没有内容');
            return;
          }
          final path = await _sess.exportHtml(_sessionId);
          _toast('已导出：$path');
        } catch (e) {
          _toast('失败: $e');
        }
      case 'compact':
        final ctrl = TextEditingController();
        final instructions = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('立即压缩上下文', style: TextStyle(fontSize: 16)),
            content: TextField(
                controller: ctrl,
                maxLines: 3,
                decoration: const InputDecoration(
                    hintText: '自定义摘要指令（可留空），如：重点保留代码改动')),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('取消')),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                  child: const Text('压缩')),
            ],
          ),
        );
        if (instructions == null) return;
        _toast('压缩中…（会消耗一次模型调用）');
        try {
          final cmd = <String, dynamic>{'type': 'compact'};
          if (instructions.isNotEmpty) {
            cmd['customInstructions'] = instructions;
          }
          final r = await _svc.rpc(cmd, timeout: const Duration(seconds: 180));
          final d = r['data'] as Map<String, dynamic>? ?? {};
          final before = d['tokensBefore'];
          final after = d['estimatedTokensAfter'];
          _toast(before != null
              ? '压缩完成：$before → ~$after tokens'
              : '压缩完成');
          await _refreshStats();
        } catch (e) {
          _toast('压缩失败: $e');
        }
    }
  }

  /// 长按用户消息分叉（ISSUE-012 / PRD #10）：
  /// get_fork_messages 按文本匹配 entryId → 确认 → fork 切到新分支。
  Future<void> _forkFromMessage(_Msg m) async {
    if (!_svc.isRunning || _streaming) return;
    final text = m.blocks.isEmpty ? '' : m.blocks.first.text;
    List<Map<String, dynamic>> points;
    try {
      points = await _sess.forkPoints();
    } catch (e) {
      _toast('读取分叉点失败: $e');
      return;
    }
    final matches = points.where((p) => p['text'] == text).toList();
    if (matches.isEmpty) {
      _toast('这条消息不可分叉（可能不在当前分支）');
      return;
    }
    final entryId = matches.last['entryId'] as String;
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('从这里分叉？', style: TextStyle(fontSize: 16)),
        content: Text(
            '将以「${text.length > 40 ? '${text.substring(0, 40)}…' : text}」为起点创建新分支，当前分支保留。',
            style: const TextStyle(fontSize: 13)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('分叉')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _sess.forkFrom(entryId);
      _toast('已分叉到新会话');
    } catch (e) {
      _toast('分叉失败: $e');
    }
  }

  /// 请求平滑滚到底部（ISSUE-025）。
  ///
  /// 不再在这里 `jumpTo` —— 原来的瞬移正是"每行字快速上跳"的成因：
  /// 每批 delta 到达都整屏跳一次。这里只立起 follow 标志并唤醒帧驱动，
  /// 真正的滚动交给 [_followScroll] 每帧推进一小步。
  void _scrollDown() {
    _follow = true;
    _startTicker();
  }

  @override
  Widget build(BuildContext context) {
    final p = PaletteScope.of(context);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
        child: Row(children: [
          ModelChip(
            label: _modelChipLabel,
            selected: !_modelUnknown,
            onTap: _pickModel,
          ),
          const SizedBox(width: 8),
          ModelChip(label: '思考:$_thinking ▾', onTap: _pickThinking),
          const SizedBox(width: 8),
          Text(_stats, style: TextStyle(fontSize: 11.5, color: p.onSurfaceDim)),
          const Spacer(),
          // 会话操作菜单（ISSUE-012）：重命名/克隆/导出/立即压缩
          SizedBox(
            width: 34,
            height: 34,
            child: PopupMenuButton<String>(
              padding: EdgeInsets.zero,
              icon: Icon(Icons.more_vert, size: 19, color: p.onSurfaceDim),
              onSelected: _onMenu,
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'rename', height: 42, child: Text('重命名会话', style: TextStyle(fontSize: 13.5))),
                PopupMenuItem(value: 'clone', height: 42, child: Text('克隆会话', style: TextStyle(fontSize: 13.5))),
                PopupMenuItem(value: 'export', height: 42, child: Text('导出 HTML', style: TextStyle(fontSize: 13.5))),
                PopupMenuItem(value: 'compact', height: 42, child: Text('立即压缩上下文', style: TextStyle(fontSize: 13.5))),
              ],
            ),
          ),
          // 仅 debug 构建提供自动化测试入口（release 不渲染）
          if (kDebugMode)
            IconButton(
              tooltip: '工具链自检（debug）',
              icon: Icon(Icons.science_outlined, size: 20, color: p.onSurfaceDim),
              onPressed: _streaming || !_svc.isRunning ? null : _selfTest,
            ),
          if (!_svc.isRunning) GestureDetector(onTap: _refreshState, child: Text('启动引擎后可用', style: TextStyle(fontSize: 12, color: p.danger))),
        ]),
      ),
      Expanded(
        child: _items.isEmpty
            ? Center(child: Text('引擎已就绪：$_modelId · $_thinking\n输入问题开始对话。', textAlign: TextAlign.center, style: TextStyle(color: p.onSurfaceDim, fontSize: 13, height: 1.8)))
            : NotificationListener<ScrollNotification>(
                // ISSUE-025：用户往上翻就停止自动跟随，别跟用户抢滚动条
                onNotification: _onScrollNotification,
                child: ListView.builder(
                  controller: _listCtrl,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                  itemCount: _items.length,
                  itemBuilder: (context, i) => _render(context, _items[i]),
                ),
              ),
      ),
      SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // ISSUE-029 阶段 2：`/` 命令补全提示。
            // 打字命令的最大弱点是"不提示就没人知道有命令"，这条就是补它的。
            if (_cmdMode) _cmdHint(p),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  enabled: true, // 本地命令（/cd）在引擎没跑时也要能用
                  style: TextStyle(color: p.onSurface, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: _streaming ? '引擎输出中…可直接再发（将询问介入/排队）' : '发送消息…（/ 开头是本地命令，不花钱）',
                    hintStyle: TextStyle(color: p.onSurfaceDim, fontSize: 13),
                    filled: true,
                    fillColor: p.surfaceAlt,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: BorderSide.none),
                  ),
                  onSubmitted: (_) => _send(),
                ),
              ),
              const SizedBox(width: 10),
              // ISSUE-025：手动翻上去后给一个明确的一键回底入口，
              // 否则"自动跟随被关掉"看起来像卡住了。
              if (!_follow && _items.isNotEmpty)
                IconButton(
                  tooltip: '回到底部（恢复自动跟随）',
                  icon: Icon(Icons.arrow_downward, color: p.accent, size: 20),
                  onPressed: () {
                    setState(() => _follow = true);
                    _startTicker();
                  },
                ),
              if (_streaming)
                IconButton.filled(
                  icon: const Icon(Icons.stop),
                  color: p.scaffold,
                  onPressed: _stop,
                ),
              if (_streaming) const SizedBox(width: 6),
              IconButton.filled(
                icon: const Icon(Icons.send),
                color: p.scaffold,
                onPressed: _send,
              ),
            ]),
          ]),
        ),
      ),
    ]);
  }

  /// `/` 命令补全条：横向列出匹配的本地命令，点一下补全。
  Widget _cmdHint(Palette p) {
    final matches = commandsMatching(_cmdQuery);
    if (matches.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: SizedBox(
        height: 34,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final c in matches)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ActionChip(
                  label: Text('/${c.name}${c.args.isEmpty ? '' : ' ${c.args}'}',
                      style: const TextStyle(fontSize: 12)),
                  onPressed: () {
                    _input.text = '/${c.name}${c.args.isEmpty ? '' : ' '}';
                    _input.selection = TextSelection.collapsed(offset: _input.text.length);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _render(BuildContext context, _Msg m) {
    final p = PaletteScope.of(context);
    // ISSUE-029：本地命令回显（App 自己的提示，不是对话内容）
    if (m.role == 'system') {
      return _SystemNote(text: m.blocks.first.text);
    }
    if (m.role == 'user') {
      return Align(
        alignment: Alignment.centerRight,
        child: GestureDetector(
          // 长按分叉（ISSUE-012）：从这条用户消息创建新分支
          onLongPress: () => _forkFromMessage(m),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 520),
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.accentSoft,
              borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(22), topRight: Radius.circular(22),
                  bottomLeft: Radius.circular(22), bottomRight: Radius.circular(4)),
            ),
            child: Text(m.blocks.first.text, style: TextStyle(fontSize: 14.5, color: p.onSurface, height: 1.6)),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final b in m.blocks)
          switch (b.kind) {
            'thinking' => ThinkingCard(text: b.visible.trim()),
            'error' => _ErrorCard(text: b.text),
            'tool' => ToolCallCard(
                toolName: b.toolName.isEmpty ? 'tool' : b.toolName,
                args: b.args.isEmpty ? '…' : b.args.replaceAll('\n', ' '),
                output: b.output.isEmpty ? '（运行中）' : b.output,
                running: b.runningTool,
              ),
            // ISSUE-025：正文用 visible —— 打字机揭示到哪就渲染到哪
            _ => Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: SelectableText(b.visible, style: TextStyle(fontSize: 15, height: 1.75, color: p.onSurface)),
              ),
          },
        const SizedBox(height: 8),
      ],
    );
  }
}
